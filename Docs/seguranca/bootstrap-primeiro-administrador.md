# Bootstrap do primeiro administrador

## Objetivo e limites

O primeiro administrador é uma conta Auth já existente, confirmada e previamente
definida pelo TechLead. A Edge Function `admin-bootstrap-initial-admin` promove
exclusivamente essa conta. Ela não cria uma nova conta, não altera senha e não
aceita e-mail ou ID enviados no corpo da requisição.

O procedimento exige duas provas independentes:
- sessão Supabase Auth válida da própria conta que será promovida;
- segredo temporário de alta entropia enviado no cabeçalho `x-bootstrap-secret`.

O ID permitido é fixado no segredo server-side `INITIAL_ADMIN_USER_ID`. Depois
que o bootstrap é concluído, a máquina de estados PostgreSQL impede novas
execuções. O segredo deve ser removido do ambiente após a confirmação.

## Requisitos de segurança

- `INITIAL_ADMIN_BOOTSTRAP_SECRET`: segredo aleatório de pelo menos 32 bytes,
  configurado somente como segredo da Edge Function.
- `INITIAL_ADMIN_USER_ID`: UUID da conta Auth previamente escolhida e confirmada.
- `SUPABASE_ANON_KEY` e `SUPABASE_SERVICE_ROLE_KEY`: disponíveis somente no
  runtime server-side; a service role nunca pode ser exposta ao navegador.
- A função exige JWT válido (`verify_jwt = true`) e valida novamente a sessão
  com `auth.getUser`.
- A conta autenticada precisa corresponder exatamente ao ID configurado e ter
  e-mail confirmado.
- O banco reserva uma tentativa com lock transacional e lease de 10 minutos.
  A recuperação reutiliza o mesmo UUID de tentativa.
- O metadado `app_metadata` é atualizado por operação privilegiada. O gatilho
  existente cria o perfil como `ADMINISTRADOR` e `ACTIVE`.
- `user_metadata` não é utilizado para conceder privilégios.
- O segredo não é persistido no banco, enviado na URL ou escrito nos logs.

## Preparação do segredo

No PowerShell, gere um segredo aleatório de 32 bytes:

```powershell
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
$bytes = New-Object byte[] 32
$rng.GetBytes($bytes)
$bootstrapSecret = [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
$rng.Dispose()
```

Configure no Supabase Dashboard → Edge Functions → Secrets:

- `INITIAL_ADMIN_BOOTSTRAP_SECRET`: valor gerado acima.
- `INITIAL_ADMIN_USER_ID`: UUID da conta Auth escolhida.

Não coloque esses valores em código frontend, arquivos versionados, mensagens,
URLs ou logs. Não compartilhe o segredo.

## Execução controlada

1. Faça merge da PR após CI, testes pgTAP e revisão do SQA/TechLead.
2. Aplique a migration e faça deploy da Edge Function
   `admin-bootstrap-initial-admin`.
3. Confirme que o ID configurado corresponde à conta Auth pretendida e que o
   e-mail dessa conta está confirmado.
4. Entre no UatiAppy com a própria conta que será promovida e obtenha uma sessão
   válida. A operação não aceita uma sessão de outra pessoa.
5. Faça uma chamada POST para
   `/functions/v1/admin-bootstrap-initial-admin`, enviando:
   - `Authorization: Bearer <access_token_da_propria_conta>`
   - `x-bootstrap-secret: <segredo_temporario>`
   - `Content-Type: application/json`

   O corpo da requisição é vazio. Não envie e-mail, ID ou senha.
6. Confirme resposta de sucesso e verifique no banco que o perfil está como
   `ADMINISTRADOR` e `ACTIVE`.
7. Remova imediatamente `INITIAL_ADMIN_BOOTSTRAP_SECRET` dos segredos da função.
   Mantenha `INITIAL_ADMIN_USER_ID` somente enquanto for necessário para auditoria
   operacional; a máquina de estados já impede uma segunda promoção.

**Não execute o bootstrap em produção antes da aprovação explícita do TechLead.**
Nenhuma alteração remota deve ser feita durante testes locais ou CI.

## Recuperação e respostas

A reserva expira em 10 minutos. Se a atualização de metadados for concluída, mas
a finalização SQL falhar, não crie outra conta nem altere manualmente o perfil.
Aguarde a expiração e repita a mesma chamada autenticada pela mesma conta e com
o mesmo segredo temporário. A função reutilizará o identificador da tentativa e
tentará concluir a operação.

- `200`: administrador criado e bootstrap concluído.
- `202`: atualização/finalização pendente; aguarde a lease e repita a mesma chamada.
- `400`: método ou requisição inválida.
- `401`: JWT ou segredo ausente/incorreto.
- `403`: sessão não corresponde à conta configurada.
- `409`: bootstrap já concluído, em andamento, reservado para outro e-mail ou
  já existe administrador.
- `503`: configuração ou reserva indisponível; não tente promover outra conta
  antes de verificar o estado.

## Testes

- Deno: `deno test --allow-all supabase/functions/tests/bootstrap_test.ts`
- Banco local descartável: `npx supabase test db`

O teste SQL verifica reserva única, concorrência, correlação exata entre a
tentativa e o usuário Auth, criação do perfil ativo e bloqueio permanente após
a conclusão.
