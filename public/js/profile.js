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
