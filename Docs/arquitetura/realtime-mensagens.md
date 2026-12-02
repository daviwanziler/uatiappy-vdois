# Atualização de mensagens em tempo real

## Implementação

A aplicação usa Supabase Realtime com eventos postgres_changes de INSERT
na tabela public.messages, limitados à conversa aberta. O cliente recebe
somente mensagens novas; o histórico continua sendo consultado no PostgreSQL.

A migration 20261202000200_enable_messages_realtime.sql adiciona a tabela
public.messages à publicação gerenciada supabase_realtime, quando ela
existe e ainda não contém a tabela.

## Autorização e consistência

- A assinatura é criada apenas para a conversa selecionada e encerrada ao
  trocar de conversa, sair da tela, fazer logout ou descarregar a página.
- O filtro conversation_id reduz eventos recebidos, mas não concede acesso.
  A autorização é aplicada pelas policies RLS de leitura da tabela
  public.messages, que verificam a participação do usuário.
- Eventos repetidos são deduplicados por ID usando mergeMessages.
- Ao receber SUBSCRIBED (inclusive após reconexão), o cliente consulta
  novamente a página mais recente do histórico para recuperar mensagens
  perdidas durante a desconexão.
- Se a conexão falhar, a interface informa que o realtime está indisponível;
  não indica que a mensagem foi entregue. O histórico pode ser atualizado
  manualmente.

## Limites

Este mecanismo não implementa notificações push, contadores de não lidas,
confirmações de entrega/leitura nem conversas em grupo. A persistência
PostgreSQL é a fonte de verdade; o evento realtime é apenas um aviso para
atualizar a interface.
