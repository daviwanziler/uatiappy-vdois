import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { corsHeadersFor } from '../_shared/cors.ts'
import {
  constantTimeEquals,
  isStrongBootstrapSecret,
  normalizeBootstrapEmail,
} from '../_shared/bootstrap.ts'

const json = (body: Record<string, unknown>, headers: Record<string, string>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  })

Deno.serve(async (request) => {
  const { headers: cors, allowed } = corsHeadersFor(request)
  const headers = {
    ...cors,
    'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-bootstrap-secret',
  }
  if (!allowed) return new Response('Origem não permitida.', { status: 403, headers })
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers })
  if (request.method !== 'POST') return json({ error: 'Método não permitido.' }, headers, 405)

  const configuredSecret = Deno.env.get('INITIAL_ADMIN_BOOTSTRAP_SECRET') ?? ''
  const targetUserId = Deno.env.get('INITIAL_ADMIN_USER_ID') ?? ''
  const url = Deno.env.get('SUPABASE_URL')
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!isStrongBootstrapSecret(configuredSecret) || !targetUserId || !url || !anonKey || !serviceRoleKey) {
    console.error('initial_admin_bootstrap_not_configured')
    return json({ error: 'Bootstrap administrativo não configurado.' }, headers, 503)
  }

  const suppliedSecret = request.headers.get('x-bootstrap-secret') ?? ''
  if (!constantTimeEquals(suppliedSecret, configuredSecret)) {
    return json({ error: 'Credencial de inicialização inválida.' }, headers, 401)
  }

  const authorization = request.headers.get('Authorization')
  if (!authorization?.startsWith('Bearer ')) return json({ error: 'Sessão obrigatória.' }, headers, 401)

  const callerClient = createClient(url, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: caller, error: authError } = await callerClient.auth.getUser(authorization.slice(7))
  if (authError || !caller.user) return json({ error: 'Sessão inválida.' }, headers, 401)

  // The target user is fixed in server configuration. The caller must prove
  // control of that exact, verified account; no identity is accepted from JSON.
  const user = caller.user
  if (user.id !== targetUserId || !user.email || !user.email_confirmed_at) {
    return json({ error: 'Esta conta não está autorizada para o bootstrap inicial.' }, headers, 403)
  }

  const admin = createClient(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const email = normalizeBootstrapEmail(user.email)

  const { data: claim, error: claimError } = await admin.rpc('claim_initial_admin_bootstrap', {
    p_email: email,
  }).single()

  if (claimError || !claim) {
    console.error('initial_admin_bootstrap_claim_failed', { userId: user.id, code: claimError?.code })
    return json({ error: 'Não foi possível reservar a inicialização administrativa.' }, headers, 503)
  }

  if (!claim.claimed) {
    const messages: Record<string, string> = {
      COMPLETED: 'O administrador inicial já foi criado. O bootstrap está encerrado.',
      IN_PROGRESS: 'A inicialização já está em andamento. Aguarde a expiração da reserva antes de tentar novamente.',
      EMAIL_MISMATCH: 'A tentativa inicial já foi reservada para outra conta.',
      ADMIN_ALREADY_EXISTS: 'Já existe um perfil administrativo. Use o fluxo normal de administração.',
    }
    return json({
      error: messages[claim.state] ?? 'A inicialização não está disponível.',
      code: claim.state,
    }, headers, 409)
  }

  const attemptId = String(claim.attempt_id)
  if (!attemptId || attemptId === 'undefined') {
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
    const { data: released, error: releaseError } = await admin.rpc('release_initial_admin_bootstrap', {
      p_attempt_id: attemptId,
    })
    if (releaseError) {
      console.error('initial_admin_bootstrap_release_failed', { attemptId, code: releaseError.code })
    }
    console.error('initial_admin_bootstrap_auth_update_failed', {
      userId: user.id,
      attemptId,
      code: updateError.code,
    })
    if (releaseError || released !== true) {
      return json({
        error: 'Não foi possível confirmar a atualização. Não repita imediatamente; aguarde a reserva expirar e tente novamente com a mesma conta.',
        state: 'PENDING_RECOVERY',
      }, headers, 202)
    }
    return json({ error: 'Não foi possível atualizar os metadados da conta. A reserva foi liberada; tente novamente.' }, headers, 502)
  }

  const { data: completed, error: completeError } = await admin.rpc('complete_initial_admin_bootstrap', {
    p_attempt_id: attemptId,
    p_user_id: user.id,
  })
  if (completeError || completed !== true) {
    console.error('initial_admin_bootstrap_completion_pending', {
      attemptId,
      userId: user.id,
      code: completeError?.code,
    })
    return json({
      userId: user.id,
      role: 'ADMINISTRADOR',
      accountStatus: 'ACTIVE',
      state: 'PENDING_FINALIZATION',
      message: 'A conta foi promovida, mas a finalização está pendente. Não repita imediatamente; aguarde a reserva expirar e tente novamente com a mesma conta.',
    }, headers, 202)
  }

  return json({
    userId: user.id,
    email,
    role: 'ADMINISTRADOR',
    accountStatus: 'ACTIVE',
    bootstrapCompleted: true,
  }, headers, 200)
})
