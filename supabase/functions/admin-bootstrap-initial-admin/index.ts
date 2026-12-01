import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { corsHeadersFor } from '../_shared/cors.ts'
import { validateEmployeeProvision } from '../_shared/validation.ts'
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

async function findBootstrapUser(admin: ReturnType<typeof createClient>, email: string, attemptId: string) {
  // Recovery path for a request interrupted after Auth created the user but
  // before PostgreSQL marked the one-time bootstrap as completed.
  for (let page = 1; page <= 100; page++) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 1000 })
    if (error) throw new Error('AUTH_USER_LOOKUP_FAILED')
    const match = data.users.find((user) =>
      normalizeBootstrapEmail(user.email ?? '') === email &&
      user.app_metadata?.initial_admin_bootstrap_attempt_id === attemptId &&
      user.app_metadata?.role === 'ADMINISTRADOR' &&
      user.app_metadata?.provisioned_by_admin === true
    )
    if (match) return match
    if (data.users.length < 1000) return null
  }
  throw new Error('AUTH_USER_LOOKUP_LIMIT_REACHED')
}

Deno.serve(async (request) => {
  const { headers, allowed } = corsHeadersFor(request)
  if (!allowed) return new Response('Origem não permitida.', { status: 403, headers: { Vary: 'Origin' } })
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers })
  if (request.method !== 'POST') return json({ error: 'Método não permitido.' }, headers, 405)

  const configuredSecret = Deno.env.get('INITIAL_ADMIN_BOOTSTRAP_SECRET') ?? ''
  if (!isStrongBootstrapSecret(configuredSecret)) {
    console.error('initial_admin_bootstrap_secret_not_configured')
    return json({ error: 'Bootstrap administrativo não configurado.' }, headers, 503)
  }
  const suppliedSecret = request.headers.get('x-bootstrap-secret') ?? ''
  if (!constantTimeEquals(suppliedSecret, configuredSecret)) {
    return json({ error: 'Credencial de inicialização inválida.' }, headers, 401)
  }

  const url = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!url || !serviceRoleKey) {
    console.error('initial_admin_bootstrap_service_not_configured')
    return json({ error: 'Serviço não configurado.' }, headers, 503)
  }

  let payload: { email?: unknown; password?: unknown }
  try {
    const parsed: unknown = await request.json()
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('invalid_json_shape')
    payload = parsed as { email?: unknown; password?: unknown }
  } catch {
    return json({ error: 'Requisição inválida.' }, headers, 400)
  }

  if (typeof payload.email !== 'string' || typeof payload.password !== 'string') {
    return json({ error: 'Informe e-mail e senha inicial.' }, headers, 400)
  }
  const email = normalizeBootstrapEmail(payload.email)
  const password = payload.password
  const validationError = validateEmployeeProvision(email, password)
  if (validationError) return json({ error: validationError }, headers, 400)

  const admin = createClient(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const { data: claim, error: claimError } = await admin.rpc('claim_initial_admin_bootstrap', {
    p_email: email,
  }).single()

  if (claimError || !claim) {
    console.error('initial_admin_bootstrap_claim_failed', { code: claimError?.code })
    return json({ error: 'Não foi possível reservar a inicialização administrativa.' }, headers, 503)
  }
  if (!claim.claimed) {
    const messages: Record<string, string> = {
      COMPLETED: 'O administrador inicial já foi criado. O bootstrap está encerrado.',
      IN_PROGRESS: 'A inicialização já está em andamento. Aguarde a expiração da reserva antes de tentar novamente.',
      EMAIL_MISMATCH: 'A tentativa inicial já foi reservada para outro e-mail.',
      ADMIN_ALREADY_EXISTS: 'Já existe um perfil administrativo. Use o fluxo normal de administração.',
    }
    return json({ error: messages[claim.state] ?? 'A inicialização não está disponível.', code: claim.state }, headers, 409)
  }

  const attemptId = String(claim.attempt_id)
  try {
    let user = await findBootstrapUser(admin, email, attemptId)
    if (!user) {
      const { data, error } = await admin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        app_metadata: {
          role: 'ADMINISTRADOR',
          provisioned_by_admin: true,
          initial_admin_bootstrap_attempt_id: attemptId,
        },
      })
      if (error) {
        const duplicate = ['email_exists', 'user_already_exists'].includes(error.code ?? '')
        if (duplicate) {
          const { error: releaseError } = await admin.rpc('release_initial_admin_bootstrap', {
            p_attempt_id: attemptId,
          })
          if (releaseError) console.error('initial_admin_bootstrap_release_failed', { attemptId, code: releaseError.code })
          return json({
            error: 'Este e-mail já possui uma conta. Escolha um e-mail de administrador inicial ainda não utilizado.',
            code: 'EMAIL_ALREADY_EXISTS',
          }, headers, 409)
        }
        console.error('initial_admin_bootstrap_auth_create_failed', { attemptId, code: error.code })
        return json({ error: 'Não foi possível criar a conta administrativa. Tente novamente após a reserva expirar.' }, headers, 502)
      }
      user = data.user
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
        id: user.id,
        email: user.email,
        status: 'PENDING_FINALIZATION',
        message: 'A conta foi criada, mas a finalização está pendente. Não tente criar outra conta; repita a mesma solicitação após a reserva expirar.',
      }, headers, 202)
    }

    return json({
      id: user.id,
      email: user.email,
      role: 'ADMINISTRADOR',
      status: 'ACTIVE',
      bootstrapCompleted: true,
    }, headers, 201)
  } catch (error) {
    console.error('initial_admin_bootstrap_unexpected_failure', {
      attemptId,
      code: error instanceof Error ? error.message : 'UNKNOWN',
    })
    return json({
      error: 'Não foi possível confirmar a inicialização. Aguarde a reserva expirar e repita com o mesmo e-mail.',
      code: 'BOOTSTRAP_RECOVERY_REQUIRED',
    }, headers, 503)
  }
})
