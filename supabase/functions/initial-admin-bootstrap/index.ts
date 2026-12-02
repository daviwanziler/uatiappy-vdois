import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { corsHeadersFor } from '../_shared/cors.ts'

const json = (body: Record<string, unknown>, headers: Record<string, string>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  })

async function digest(value: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value)))
}

async function constantTimeEqual(left: string, right: string): Promise<boolean> {
  const [a, b] = await Promise.all([digest(left), digest(right)])
  let difference = 0
  for (let index = 0; index < a.length; index++) difference |= a[index] ^ b[index]
  return difference === 0
}

Deno.serve(async (request) => {
  const { headers: cors, allowed } = corsHeadersFor(request)
  const headers = {
    ...cors,
    'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-bootstrap-token',
  }
  if (!allowed) return new Response('Origem não permitida.', { status: 403, headers })
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers })
  if (request.method !== 'POST') return json({ error: 'Método não permitido.' }, headers, 405)

  const bootstrapToken = Deno.env.get('INITIAL_ADMIN_BOOTSTRAP_TOKEN')
  const targetUserId = Deno.env.get('INITIAL_ADMIN_USER_ID')
  const url = Deno.env.get('SUPABASE_URL')
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!bootstrapToken || !targetUserId || !url || !anonKey || !serviceRoleKey) {
    return json({ error: 'Bootstrap não configurado.' }, headers, 503)
  }

  if (!await constantTimeEqual(request.headers.get('x-bootstrap-token') ?? '', bootstrapToken)) {
    return json({ error: 'Não autorizado.' }, headers, 401)
  }

  const authorization = request.headers.get('Authorization')
  if (!authorization?.startsWith('Bearer ')) return json({ error: 'Sessão obrigatória.' }, headers, 401)

  const userClient = createClient(url, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: authResult, error: authError } = await userClient.auth.getUser(authorization.slice(7))
  const user = authResult.user
  if (authError || !user) return json({ error: 'Sessão inválida.' }, headers, 401)

  // The target is fixed in server configuration; the caller must own that exact
  // verified account. No user id or email supplied by the browser is trusted.
  if (user.id !== targetUserId || !user.email || !user.email_confirmed_at) {
    return json({ error: 'Esta conta não está autorizada para o bootstrap inicial.' }, headers, 403)
  }

  const admin = createClient(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const { data: claimData, error: claimError } = await admin.rpc('claim_initial_admin_bootstrap', {
    p_email: user.email,
  })
  const claim = Array.isArray(claimData) ? claimData[0] : claimData
  if (claimError || !claim) {
    console.error('initial_admin_bootstrap_claim_failed', { userId: user.id, code: claimError?.code })
    return json({ error: 'Não foi possível reservar o bootstrap inicial.' }, headers, 503)
  }

  if (!claim.claimed) {
    const status = claim.state === 'EMAIL_MISMATCH' ? 403 : 409
    return json({
      error: claim.state === 'IN_PROGRESS'
        ? 'Já existe uma tentativa de bootstrap em andamento. Aguarde a expiração da reserva antes de tentar novamente.'
        : claim.state === 'EMAIL_MISMATCH'
        ? 'O bootstrap foi reservado para outra conta.'
        : 'O bootstrap inicial já foi concluído ou existe um administrador.',
      state: claim.state,
    }, headers, status)
  }

  const attemptId = claim.attempt_id
  if (typeof attemptId !== 'string') {
    return json({ error: 'Reserva de bootstrap inválida.' }, headers, 500)
  }

  const appMetadata = {
    ...user.app_metadata,
    role: 'ADMINISTRADOR',
    provisioned_by_admin: true,
    initial_admin_bootstrap_attempt_id: attemptId,
  }

  const { error: updateError } = await admin.auth.admin.updateUserById(user.id, {
    app_metadata: appMetadata,
  })

  if (updateError) {
    // The release RPC refuses to reset state if Auth already contains this
    // attempt id, protecting against ambiguous network failures.
    const { error: releaseError } = await admin.rpc('release_initial_admin_bootstrap', {
      p_attempt_id: attemptId,
    })
    if (releaseError) {
      console.error('initial_admin_bootstrap_release_failed', {
        userId: user.id,
        attemptId,
        code: releaseError.code,
      })
    }
    console.error('initial_admin_bootstrap_auth_update_failed', {
      userId: user.id,
      attemptId,
      code: updateError.code,
    })
    return json({
      error: 'Não foi possível confirmar a atualização da conta. Não repita imediatamente; aguarde a reserva expirar e tente novamente.',
      state: 'IN_PROGRESS',
    }, headers, 202)
  }

  const { data: completed, error: completeError } = await admin.rpc('complete_initial_admin_bootstrap', {
    p_attempt_id: attemptId,
    p_user_id: user.id,
  })

  if (completeError || completed !== true) {
    console.error('initial_admin_bootstrap_completion_pending', {
      userId: user.id,
      attemptId,
      code: completeError?.code,
    })
    return json({
      error: 'A conta foi promovida, mas a finalização do bootstrap está pendente. Não tente criar outra conta; aguarde a reserva expirar para reconciliar.',
      state: 'IN_PROGRESS',
    }, headers, 202)
  }

  return json({
    message: 'Administrador inicial criado com sucesso. Remova imediatamente o segredo e desative esta Edge Function.',
    userId: user.id,
    role: 'ADMINISTRADOR',
    accountStatus: 'ACTIVE',
    state: 'COMPLETED',
  }, headers, 200)
})
