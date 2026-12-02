/**
 * Subscribes to INSERT events for one conversation.
 * PostgreSQL RLS remains the authorization boundary; the conversation filter
 * limits the channel to the active chat but is not an authorization check.
 */
export function subscribeToConversationMessages({
  supabase,
  conversationId,
  onMessage = () => {},
  onStatus = () => {},
}) {
  if (!supabase?.channel || !conversationId) return () => {}

  let closed = false
  const channel = supabase
    .channel('messages:' + conversationId)
    .on('postgres_changes', {
      event: 'INSERT',
      schema: 'public',
      table: 'messages',
      filter: 'conversation_id=eq.' + conversationId,
    }, payload => {
      if (closed) return
      const message = payload?.new
      if (!message?.id || message.conversation_id !== conversationId) return
      onMessage(message)
    })
    .subscribe(status => {
      if (!closed) onStatus(status)
    })

  return () => {
    if (closed) return
    closed = true
    if (typeof supabase.removeChannel === 'function') {
      void supabase.removeChannel(channel)
    } else {
      void channel.unsubscribe?.()
    }
  }
}
