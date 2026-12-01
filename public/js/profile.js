export function normalizeProfile(profile = {}) {
  const roleLabels = {
    ADMINISTRADOR: 'Administrador',
    FUNCIONARIO: 'Funcionário',
  }
  return {
    name: String(profile.display_name ?? '').trim() || 'Nome não informado',
    email: String(profile.email ?? '').trim() || 'E-mail não disponível',
    role: roleLabels[profile.role] || 'Perfil não informado',
  }
}

function escapeProfileValue(value = '') {
  return String(value).replace(/[&<>"']/g, char => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  })[char])
}

export function renderProfileDetails(profile) {
  return `<div><dt>Nome</dt><dd>${escapeProfileValue(profile.name)}</dd></div>
    <div><dt>E-mail</dt><dd>${escapeProfileValue(profile.email)}</dd></div>
    <div><dt>Perfil de acesso</dt><dd>${escapeProfileValue(profile.role)}</dd></div>`
}

/**
 * Fetches only the authenticated user's basic profile.
 * The user ID must come from the active Supabase session, never from UI input.
 * RLS remains the authoritative authorization boundary.
 */
export async function fetchOwnProfile(client, userId) {
  if (!userId) throw new Error('Authenticated user ID is required.')

  const { data, error } = await client.from('employee_profiles')
    .select('display_name, email, role')
    .eq('user_id', userId)
    .maybeSingle()

  if (error) throw error
  return data ? normalizeProfile(data) : null
}

export async function loadProfileIntoView({ readProfile, feedback, details, refreshButton }) {
  refreshButton.disabled = true
  feedback.textContent = 'Carregando perfil…'
  details.hidden = true

  try {
    const profile = await readProfile()
    if (!profile) {
      feedback.textContent = 'Não encontramos informações de perfil para esta conta.'
      return false
    }

    details.innerHTML = renderProfileDetails(profile)
    details.hidden = false
    feedback.textContent = ''
    return true
  } catch {
    feedback.textContent = 'Não foi possível consultar seu perfil. Verifique a conexão e tente novamente.'
    return false
  } finally {
    refreshButton.disabled = false
  }
}
