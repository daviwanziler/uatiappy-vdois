const escapeHtml = (value = '') => String(value).replace(/[&<>"']/g, char => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
}[char]))

export function sortMessagesChronologically(messages = []) {
  return [...messages].sort((left, right) => {
    const leftTime = Date.parse(left?.created_at)
    const rightTime = Date.parse(right?.created_at)
    const safeLeft = Number.isFinite(leftTime) ? leftTime : Number.MAX_SAFE_INTEGER
    const safeRight = Number.isFinite(rightTime) ? rightTime : Number.MAX_SAFE_INTEGER
    return safeLeft - safeRight || String(left?.id ?? '').localeCompare(String(right?.id ?? ''))
  })
}

export function messageStatusLabel(status) {
  const labels = {
    sending: 'Enviando',
    sent: 'Enviada',
    delivered: 'Entregue',
    read: 'Lida',
    failed: 'Falha no envio',
  }
  return labels[status] ?? 'Status não confirmado'
}

export function formatMessageTime(value) {
  const date = new Date(value)
  if (!Number.isFinite(date.getTime())) return 'Horário indisponível'
  return new Intl.DateTimeFormat('pt-BR', {
    day: '2-digit', month: '2-digit', year: 'numeric',
    hour: '2-digit', minute: '2-digit',
  }).format(date)
}

export function renderMessageHistory(messages = [], currentUserId = '') {
  if (!messages.length) {
    return '<div class="conversation-empty"><p>Esta conversa ainda não possui mensagens.</p></div>'
  }

  return sortMessagesChronologically(messages).map(message => {
    const outgoing = message.sender_id === currentUserId
    const status = messageStatusLabel(message.status ?? 'sent')
    const statusMarkup = outgoing
      ? `<span class="message-status" aria-label="Status: ${escapeHtml(status)}">${escapeHtml(status)}</span>`
      : ''
    return `<article class="chat-message ${outgoing ? 'chat-message-outgoing' : 'chat-message-incoming'}">
      <div class="chat-message-meta"><strong>${outgoing ? 'Você' : 'Participante'}</strong><time datetime="${escapeHtml(message.created_at ?? '')}">${escapeHtml(formatMessageTime(message.created_at))}</time></div>
      <p class="chat-message-body">${escapeHtml(message.body ?? '')}</p>
      ${statusMarkup}
    </article>`
  }).join('')
}
