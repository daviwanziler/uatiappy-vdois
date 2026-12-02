export function constantTimeEquals(actual: string, expected: string): boolean {
  const actualBytes = new TextEncoder().encode(actual)
  const expectedBytes = new TextEncoder().encode(expected)
  let difference = actualBytes.length ^ expectedBytes.length
  const length = Math.max(actualBytes.length, expectedBytes.length)
  for (let index = 0; index < length; index++) {
    difference |= (actualBytes[index] ?? 0) ^ (expectedBytes[index] ?? 0)
  }
  return difference === 0
}

export function isStrongBootstrapSecret(secret: string): boolean {
  return new TextEncoder().encode(secret).length >= 32
}

export function normalizeBootstrapEmail(email: string): string {
  return email.trim().toLowerCase()
}
