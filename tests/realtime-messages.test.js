import test from 'node:test'
import assert from 'node:assert/strict'
import { subscribeToConversationMessages } from '../public/js/realtime-messages.js'

function createRealtimeMock() {
  const state = { channelName: null, filter: null, handler: null, statusHandler: null, removed: [], fallbackUnsubscribed: 0 }
  const channel = {
    on(type, filter, handler) {
      state.filter = { type, ...filter }
      state.handler = handler
      return this
    },
    subscribe(handler) {
      state.statusHandler = handler
      return this
    },
    unsubscribe() {
      state.fallbackUnsubscribed += 1
    },
  }
  const supabase = {
    channel(name) {
      state.channelName = name
      return channel
    },
    removeChannel(value) {
      state.removed.push(value)
    },
  }
  return { supabase, state, channel }
}

test('subscribes only to INSERT events filtered to the active conversation', () => {
  const { supabase, state } = createRealtimeMock()
  const received = []
  subscribeToConversationMessages({ supabase, conversationId: 'chat-123', onMessage: item => received.push(item) })
  assert.equal(state.channelName, 'messages:chat-123')
  assert.deepEqual(state.filter, {
    type: 'postgres_changes',
    event: 'INSERT',
    schema: 'public',
    table: 'messages',
    filter: 'conversation_id=eq.chat-123',
  })
  const item = { id: 'm1', conversation_id: 'chat-123', body: 'hello' }
  state.handler({ new: item })
  assert.deepEqual(received, [item])
})

test('ignores malformed events and events from a different conversation', () => {
  const { supabase, state } = createRealtimeMock()
  const received = []
  subscribeToConversationMessages({ supabase, conversationId: 'chat-123', onMessage: item => received.push(item) })
  state.handler({ new: { id: 'm2', conversation_id: 'chat-456' } })
  state.handler({ new: { conversation_id: 'chat-123' } })
  assert.deepEqual(received, [])
})

test('unsubscribe removes channel once and suppresses later events/statuses', () => {
  const { supabase, state, channel } = createRealtimeMock()
  const received = []
  const statuses = []
  const stop = subscribeToConversationMessages({
    supabase,
    conversationId: 'chat-123',
    onMessage: item => received.push(item),
    onStatus: status => statuses.push(status),
  })
  state.statusHandler('SUBSCRIBED')
  stop()
  stop()
  state.handler({ new: { id: 'm1', conversation_id: 'chat-123' } })
  state.statusHandler('CLOSED')
  assert.deepEqual(statuses, ['SUBSCRIBED'])
  assert.deepEqual(received, [])
  assert.deepEqual(state.removed, [channel])
})

test('returns a safe no-op when client or conversation is missing', () => {
  assert.doesNotThrow(() => subscribeToConversationMessages({ conversationId: 'x' })())
  assert.doesNotThrow(() => subscribeToConversationMessages({ supabase: {}, conversationId: 'x' })())
})
