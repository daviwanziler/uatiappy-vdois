import test from 'node:test'
import assert from 'node:assert/strict'
import { formatMessageTime, messageStatusLabel, renderMessageHistory, sortMessagesChronologically } from '../public/js/message-history.js'

test('sorts messages by timestamp without mutating input', () => {
  const messages = [
    { id: '2', created_at: '2026-01-02T10:00:00Z' },
    { id: '1', created_at: '2026-01-01T10:00:00Z' },
  ]
  const sorted = sortMessagesChronologically(messages)
  assert.deepEqual(sorted.map(message => message.id), ['1', '2'])
  assert.equal(messages[0].id, '2')
})

test('uses id as deterministic tie-breaker and places invalid timestamps last', () => {
  const sorted = sortMessagesChronologically([
    { id: 'z', created_at: 'bad-date' },
    { id: 'b', created_at: '2026-01-01T00:00:00Z' },
    { id: 'a', created_at: '2026-01-01T00:00:00Z' },
  ])
  assert.deepEqual(sorted.map(message => message.id), ['a', 'b', 'z'])
})

test('only shows a confirmed status label when the status is known', () => {
  assert.equal(messageStatusLabel('sending'), 'Enviando')
  assert.equal(messageStatusLabel('sent'), 'Enviada')
  assert.equal(messageStatusLabel('delivered'), 'Entregue')
  assert.equal(messageStatusLabel('read'), 'Lida')
  assert.equal(messageStatusLabel('failed'), 'Falha no envio')
  assert.equal(messageStatusLabel('unknown'), 'Status não confirmado')
})

test('renders author, timestamp, chronological content and escapes user text', () => {
  const html = renderMessageHistory([
    { id: '2', sender_id: 'me', body: '<script>alert(1)</script>', created_at: '2026-01-02T10:00:00Z' },
    { id: '1', sender_id: 'other', body: 'Olá', created_at: '2026-01-01T10:00:00Z' },
  ], 'me')
  assert.ok(html.indexOf('Olá') < html.indexOf('&lt;script&gt;'))
  assert.match(html, /Participante/)
  assert.match(html, /Você/)
  assert.match(html, /Status: Enviada/)
  assert.doesNotMatch(html, /<script>/)
})

test('renders a clear empty state and handles invalid dates', () => {
  assert.match(renderMessageHistory([]), /ainda não possui mensagens/)
  assert.equal(formatMessageTime('invalid'), 'Horário indisponível')
})
