import {
  constantTimeEquals,
  isStrongBootstrapSecret,
  normalizeBootstrapEmail,
} from '../_shared/bootstrap.ts'

Deno.test('bootstrap secret comparison accepts only exact matches', () => {
  if (!constantTimeEquals('a'.repeat(64), 'a'.repeat(64))) throw new Error('Matching secrets must be accepted.')
  if (constantTimeEquals('a'.repeat(64), 'a'.repeat(63) + 'b')) throw new Error('Different secrets must be rejected.')
  if (constantTimeEquals('', 'a')) throw new Error('An empty secret must not match.')
})

Deno.test('bootstrap secret must contain at least 32 UTF-8 bytes', () => {
  if (!isStrongBootstrapSecret('a'.repeat(32))) throw new Error('32-byte secret should be accepted.')
  if (isStrongBootstrapSecret('a'.repeat(31))) throw new Error('31-byte secret must be rejected.')
})

Deno.test('bootstrap email is trimmed and lowercased', () => {
  if (normalizeBootstrapEmail('  Admin@Example.COM ') !== 'admin@example.com') {
    throw new Error('Bootstrap email normalization is incorrect.')
  }
})
