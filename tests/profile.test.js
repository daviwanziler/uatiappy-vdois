import test from 'node:test'
import assert from 'node:assert/strict'
import {
  fetchOwnProfile,
  loadProfileIntoView,
  normalizeProfile,
  renderProfileDetails,
} from '../public/js/profile.js'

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

test('queries only basic fields and always filters by the authenticated user ID', async () => {
  const calls = []
  const expected = { display_name: 'Ana', email: 'ana@example.com', role: 'FUNCIONARIO' }
  const client = {
    from(table) {
      calls.push(['from', table])
      return {
        select(fields) {
          calls.push(['select', fields])
          return {
            eq(column, value) {
              calls.push(['eq', column, value])
              return {
                async maybeSingle() {
                  calls.push(['maybeSingle'])
                  return { data: expected, error: null }
                },
              }
            },
          }
        },
      }
    },
  }

  assert.deepEqual(await fetchOwnProfile(client, 'user-a'), {
    name: 'Ana',
    email: 'ana@example.com',
    role: 'Funcionário',
  })
  assert.deepEqual(calls, [
    ['from', 'employee_profiles'],
    ['select', 'display_name, email, role'],
    ['eq', 'user_id', 'user-a'],
    ['maybeSingle'],
  ])
})

test('refuses to query profiles without an authenticated user ID', async () => {
  let queried = false
  const client = { from() { queried = true; throw new Error('must not query') } }

  await assert.rejects(fetchOwnProfile(client, null), /Authenticated user ID is required/)
  assert.equal(queried, false)
})

test('returns null when the authenticated user has no profile row', async () => {
  const client = {
    from: () => ({
      select: () => ({
        eq: () => ({ maybeSingle: async () => ({ data: null, error: null }) }),
      }),
    }),
  }

  assert.equal(await fetchOwnProfile(client, 'user-without-profile'), null)
})

test('propagates Supabase query failures to the view controller', async () => {
  const queryError = new Error('database unavailable')
  const client = {
    from: () => ({
      select: () => ({
        eq: () => ({ maybeSingle: async () => ({ data: null, error: queryError }) }),
      }),
    }),
  }

  await assert.rejects(fetchOwnProfile(client, 'user-a'), /database unavailable/)
})

test('renders all basic profile fields and escapes untrusted values', () => {
  const html = renderProfileDetails({
    name: '<img src=x onerror=alert(1)>',
    email: 'ana&test@example.com',
    role: 'Funcionário',
  })

  assert.match(html, /<dt>Nome<\/dt>/)
  assert.match(html, /<dt>E-mail<\/dt>/)
  assert.match(html, /<dt>Perfil de acesso<\/dt>/)
  assert.match(html, /&lt;img src=x onerror=alert\(1\)&gt;/)
  assert.match(html, /ana&amp;test@example\.com/)
  assert.doesNotMatch(html, /<img/)
})

function createView() {
  return {
    feedback: { textContent: '' },
    details: { hidden: false, innerHTML: '' },
    refreshButton: { disabled: false },
  }
}

test('shows the loading state and then renders a successful profile', async () => {
  const view = createView()
  let resolveProfile
  const pending = new Promise(resolve => { resolveProfile = resolve })
  const operation = loadProfileIntoView({
    readProfile: () => pending,
    ...view,
  })

  assert.equal(view.feedback.textContent, 'Carregando perfil…')
  assert.equal(view.details.hidden, true)
  assert.equal(view.refreshButton.disabled, true)

  resolveProfile({ name: 'Ana', email: 'ana@example.com', role: 'Funcionário' })
  assert.equal(await operation, true)
  assert.match(view.details.innerHTML, /Ana/)
  assert.match(view.details.innerHTML, /ana@example\.com/)
  assert.equal(view.details.hidden, false)
  assert.equal(view.feedback.textContent, '')
  assert.equal(view.refreshButton.disabled, false)
})

test('shows the not-found state when the profile does not exist', async () => {
  const view = createView()
  const result = await loadProfileIntoView({ readProfile: async () => null, ...view })

  assert.equal(result, false)
  assert.equal(view.details.hidden, true)
  assert.match(view.feedback.textContent, /Não encontramos informações de perfil/)
  assert.equal(view.refreshButton.disabled, false)
})

test('shows a safe error state when the profile query fails', async () => {
  const view = createView()
  const result = await loadProfileIntoView({
    readProfile: async () => { throw new Error('sensitive database detail') },
    ...view,
  })

  assert.equal(result, false)
  assert.equal(view.details.hidden, true)
  assert.match(view.feedback.textContent, /Não foi possível consultar seu perfil/)
  assert.doesNotMatch(view.feedback.textContent, /sensitive database detail/)
  assert.equal(view.refreshButton.disabled, false)
})

test('supports repeated manual refreshes by invoking the reader on every request', async () => {
  const view = createView()
  let calls = 0
  const readProfile = async () => ({
    name: `Ana ${++calls}`,
    email: 'ana@example.com',
    role: 'Funcionário',
  })

  await loadProfileIntoView({ readProfile, ...view })
  await loadProfileIntoView({ readProfile, ...view })

  assert.equal(calls, 2)
  assert.match(view.details.innerHTML, /Ana 2/)
  assert.equal(view.refreshButton.disabled, false)
})
