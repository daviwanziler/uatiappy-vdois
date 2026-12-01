# Bootstrap do primeiro administrador

## Objetivo e limites

O primeiro administrador é criado por uma Supabase Edge Function server-side chamada
`admin-bootstrap-initial-admin`. Não existe formulário público de bootstrap e o
frontend não recebe a chave `service_role`.

O mecanismo usa um segredo de uso único, configurado no ambiente da Edge Function,
e uma máquina de estados PostgreSQL com bloqueio transacional. Depois que o primeiro
administrador é confirmado como `ADMINISTRADOR` e `ACTIVE`, o bootstrap fica
permanentemente encerrado. A criação normal de funcionários continua dependendo
de um administrador autenticado.

## Requisitos de segurança

- `INITIAL_ADMIN_BOOTSTRAP_SECRET`: segredo aleatório de pelo menos 32 bytes,
  configurado somente como segredo da Edge Function.
- `SUPABASE_SERVICE_ROLE_KEY`: fornecida ao runtime server-side da Edge Function;
  nunca colocar no navegador, no frontend ou em arquivos versionados.
- A função não aceita sessão de funcionário nem permite escolher o papel: cria
  exclusivamente `ADMINISTRADOR`.
- O segredo não é persistido no banco nem escrito nos logs.
- A reserva tem lease de 10 minutos e usa o mesmo identificador na recuperação.
  Se o Auth criar a conta e a resposta for interrompida, uma repetição com o mesmo
  e-mail recupera a conta correlacionada em vez de criar outra.
- Uma conta existente com o mesmo e-mail, mas sem a correlação de bootstrap, não
  é promovida. A reserva é liberada para permitir outro e-mail.
- Não habilitar autocadastro. A função fica fora do fluxo normal de login e cadastro.

## Ambiente local

1. Inicie somente a stack Supabase local descartável, nunca use `supabase link`,
   `--linked` ou `--remote` para este procedimento.
2. Gere um segredo aleatório no PowerShell:

   ```powershell
   $bootstrapSecret = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
   ```

3. Crie o arquivo local ignorado pelo Git `supabase/functions/.env` com:

   ```env
   INITIAL_ADMIN_BOOTSTRAP_SECRET=COLE_O_SEGREDO_GERADO_AQUI
   ```

   Não compartilhe esse arquivo nem o adicione ao Git.

4. Sirva a função localmente:

   ```powershell
   supabase functions serve admin-bootstrap-initial-admin --env-file supabase/functions/.env
   ```

5. Em outro PowerShell, chame o endpoint local. Use a URL e a chave pública anon
   da stack local; não use a chave service_role no cliente:

   ```powershell
   $body = @{
     email = "admin.teste@uatiappy.test"
     password = "Defina-Uma-Senha-Forte-2026!"
   } | ConvertTo-Json

   Invoke-RestMethod -Method Post `
     -Uri "http://127.0.0.1:54321/functions/v1/admin-bootstrap-initial-admin" `
     -Headers @{
       "Content-Type" = "application/json"
       "x-bootstrap-secret" = $bootstrapSecret
     } `
     -Body $body
   ```

   A senha acima é apenas um exemplo de formato; substitua por uma senha exclusiva
   de teste e não a reutilize em produção.

6. Confirme que a resposta indica `bootstrapCompleted: true`, papel
   `ADMINISTRADOR` e status `ACTIVE`. Em seguida, faça login pela interface
   normal com as credenciais definidas. Nunca repita o bootstrap depois de concluído.

Se a resposta for HTTP 202 com `PENDING_FINALIZATION`, não crie outra conta.
Aguarde a lease de 10 minutos e repita a solicitação com o mesmo e-mail e a mesma
senha para permitir a recuperação correlacionada.

## Ambiente hospedado

A implantação em produção exige uma mudança operacional explícita e aprovação do
TechLead. Antes de executar:

1. Faça deploy da migration e da Edge Function revisadas.
2. Configure `INITIAL_ADMIN_BOOTSTRAP_SECRET` em Supabase Dashboard → Edge Functions
   → Secrets. Gere um segredo novo, forte e exclusivo.
3. Confirme que `SUPABASE_SERVICE_ROLE_KEY` está disponível apenas no runtime
   server-side da função.
4. Execute o bootstrap uma única vez por um cliente administrativo controlado,
   sem colocar o segredo em código frontend, URL, query string ou logs.
5. Confirme o papel e o status do perfil. Após o sucesso, o banco rejeita novas
   inicializações, mesmo que o segredo ainda exista.
6. Remova o segredo `INITIAL_ADMIN_BOOTSTRAP_SECRET` do ambiente da função após
   a criação inicial. Não remova a `service_role` necessária às demais funções.

Não execute o procedimento em produção como parte dos testes locais ou do CI.

## Respostas esperadas

- `201`: administrador criado e bootstrap concluído.
- `202`: conta criada, mas finalização pendente; repetir a mesma solicitação após
  a lease expirar para recuperação.
- `400`: payload, e-mail ou senha inválidos.
- `401`: segredo ausente ou incorreto.
- `409`: bootstrap já concluído, em andamento, reservado para outro e-mail ou
  já existe uma conta com o e-mail escolhido.
- `503`: configuração ou recuperação indisponível; não tente criar outra conta
  com outro e-mail antes de verificar o estado.

## Testes

- Deno: `deno test --allow-all supabase/functions/tests/bootstrap_test.ts`
- Banco local: `npx supabase test db`

O teste SQL verifica reserva única, concorrência, correlação exata com o usuário Auth,
criação do perfil ativo e bloqueio permanente após conclusão.
