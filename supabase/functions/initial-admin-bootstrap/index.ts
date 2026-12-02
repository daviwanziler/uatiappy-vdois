import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { corsHeadersFor } from '../_shared/cors.ts'

const json = (body: Record<string, unknown>, headers: Record<string, string>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  })

async function sha256(value: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value)))
}

async function constantTimeEqual(left: string, right: string): Promise<boolean> {
  const [a, b] = await Promise.all([sha256(left), sha256(right)])
  let difference = 0
  for (let index = 0; index < a.length; index++) difference |= a[index] ^ b[index]
  return difference === 0
}

Deno.serve(async (request) => {
  const { headers: corsHeaders, allowed } = corsHeadersFor(request)
  const headers = {
    ...corsHeaders,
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

  const suppliedToken = request.headers.get('x-bootstrap-token') ?? ''
  if (!await constantTimeEqual(suppliedToken, bootstrapToken)) {
    return json({ error: 'Não autorizado.' }, headers, 401)
  }

  const authorization = request.headers.get('Authorization')
  if (!authorization?.startsWith('Bearer ')) return json({ error: 'Sessão obrigatória.' }, headers, 401)

  const callerClient = createClient(url, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: caller, error: authError } = await callerClient.auth.getUser(authorization.slice(7))
  if (authError || !caller.user) return json({ error: 'Sessão inválida.' }, headers, 401)

  // The only account eligible for this one-time operation is fixed server-side.
  // The caller must prove control of that exact, already-verified Auth account.
  if (caller.user.id !== targetUserId || !caller.user.email_confirmed_at) {
    return json({ error: 'Esta conta não está autorizada para o bootstrap inicial.' }, headers, 403)
  }

  const adminClient = createClient(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data, error } = await adminClient.rpc('bootstrap_initial_administrator', {
    p_user_id: caller.user.id,
  })

  if (error) {
    console.error('initial_admin_bootstrap_failed', {
      userId: caller.user.id,
      code: error.code,
      message: error.message,
    })
    return json({ error: 'Não foi possível concluir o bootstrap. Verifique se já existe um administrador ou perfil ativo.' }, headers, 409)
  }

  return json({
    message: 'Administrador inicial criado. Remova imediatamente o segredo e desative esta função.',
    profile: data,
  }, headers, 200)
})
