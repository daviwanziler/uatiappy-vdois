# Arquitetura do UatiAppy

Esta pasta documenta a arquitetura oficial do UatiAppy: uma **aplicação Web responsiva com abordagem Mobile First**, acessível por um único link no navegador em celulares, tablets e computadores. Não é um aplicativo nativo React Native/Expo nem uma PWA.

## Decisão arquitetural

A decisão vigente está registrada em [ADR-001 — Web Mobile First](./ADR-001-web-mobile-first.md). Ela substitui as referências anteriores a aplicativo nativo React Native + Expo.

## Diagramas

- [Diagrama visual da arquitetura Web (SVG)](./diagrama-arquitetura-web.svg) — representação visual da arquitetura atual.
- [Fonte PlantUML da arquitetura Web](./diagrama-arquitetura-web.puml) — fonte editável do diagrama lógico.
- [PDF anterior](./Diagrama%20de%20Arquitetura%20UatiAppy.pdf) — versão antiga da arquitetura mobile, mantida para preservar o histórico. Está obsoleta e não deve ser utilizada como referência da arquitetura atual.

O SVG e a fonte PlantUML representam a arquitetura Web vigente. O PDF deverá ser regenerado a partir da fonte atual antes da entrega documental final.

## Stack oficial

| Camada / finalidade | Tecnologia |
|---|---|
| Produto | Aplicação Web responsiva — Mobile First |
| Estrutura da interface | HTML5 |
| Estilos e responsividade | CSS3 |
| Linguagem e interações | JavaScript puro (Vanilla JavaScript) |
| Backend | Supabase |
| Autenticação | Supabase Auth |
| Operações administrativas privilegiadas | Supabase Edge Functions |
| Banco de dados | PostgreSQL |
| Autorização de dados | PostgreSQL / Row Level Security (RLS) |
| Hospedagem Web | Vercel |
| Versionamento e gestão | Git e GitHub |
| Integração contínua | GitHub Actions |
| Editor | Visual Studio Code |

A interface deve priorizar telas pequenas e adaptar-se a diferentes larguras, permanecendo utilizável em navegadores modernos. Não fazem parte da decisão atual a instalação PWA, o funcionamento offline ou a distribuição em lojas.

## Responsabilidades e limites de segurança

- **Navegador:** apresenta a interface, mantém somente configurações e dados apropriados para o cliente e chama APIs autorizadas.
- **Supabase Auth:** autentica usuários e fornece o contexto de identidade e sessão.
- **Supabase Edge Functions:** executam operações administrativas privilegiadas em ambiente server-side seguro.
- **PostgreSQL/RLS:** persiste os dados e aplica as regras de autorização no banco.
- **Vercel:** publica os arquivos estáticos da aplicação Web; não substitui o backend.
- **GitHub Actions:** executa testes e verificações automatizadas conforme os workflows configurados.

A chave `service_role` e quaisquer outros segredos privilegiados nunca podem ser incluídos no bundle JavaScript, no HTML, em variáveis públicas ou enviados ao navegador. As permissões devem ser verificadas no servidor e no banco, não apenas ocultando controles na interface.

## Perfis e gerenciamento de contas

- **Administrador:** cadastra e gerencia contas de funcionários, define a senha inicial, redefine senhas e bloqueia ou desativa contas.
- **Funcionário:** recebe as credenciais da administração e utiliza a conta para acessar as funcionalidades autorizadas.

Não há autocadastro nem redefinição autônoma de senha pelo funcionário no escopo definido. Contas bloqueadas ou desativadas não podem acessar funcionalidades protegidas.

## Metodologia de trabalho

O desenvolvimento do UatiAppy é organizado com o **Scrum**, framework ágil adotado pela equipe. O Scrum orienta a gestão do Product Backlog, o planejamento e a execução das Sprints, as revisões e retrospectivas. Ele é independente da stack técnica: a aplicação permanece Web responsiva com HTML, CSS e JavaScript puro.

Consulte o [guia de Metodologia Scrum](../gestao/metodologia-scrum.md).

## Coerência documental e decisões pendentes

Esta documentação deve permanecer alinhada ao [Requisitos e escopo do MVP](../requisitos/escopo-mvp.md), ao [README principal](../../README.md), às [Decisões Tecnológicas](./decisoes-tecnologicas.md) e à [ADR-001 — Web Mobile First](./ADR-001-web-mobile-first.md).

A presença de um serviço nesta arquitetura não comprova, por si só, que ele esteja configurado, implantado ou validado. Cada integração deve possuir configuração segura, testes e evidências de homologação.

Permanecem para detalhamento e validação:

- Matriz de navegadores, dispositivos e tamanhos de tela.
- Testes de acessibilidade e usabilidade.
- Configuração dos ambientes de desenvolvimento, teste e produção.
- Validação de CORS e variáveis de ambiente.
- Homologação dos fluxos funcionais e de segurança.

A direção tecnológica confirmada não deve ser alterada informalmente. Qualquer mudança deve ser discutida com o PO e a equipe, avaliada tecnicamente e registrada.
