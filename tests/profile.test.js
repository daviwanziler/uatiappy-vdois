import test from 'node:test'
import assert from 'node:assert/strict'
import { normalizeProfile } from '../public/js/profile.js'

test('normalizes only basic profile fields and maps the access role', () => {
  assert.deepEqual(normalizeProfile({
    display_name: '  Ana Silva ',
    email: 'ana@example.com',
    role: 'FUNCIONARIO',
    account_status: 'ACTIVE',
    user_id: 'private-id',
  }), {
    name: 'Ana Silva',
    email: 'ana@example.com',
    role: 'Funcionário',
  })
})

test('uses explicit fallback labels when profile values are missing', () => {
  assert.deepEqual(normalizeProfile({}), {
    name: 'Nome não informado',
    email: 'E-mail não disponível',
    role: 'Perfil não informado',
  })
})
