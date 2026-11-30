# Arquitetura do UatiAppy

Esta pasta reúne a documentação da arquitetura do UatiAppy, uma aplicação Web responsiva de comunicação institucional, acessível por um único link no navegador em celulares e computadores.

## Diagrama de arquitetura

- [Diagrama visual da arquitetura Web (SVG)](./diagrama-arquitetura-web.svg) — representação visual atual, alinhada às decisões registradas.
- [Fonte PlantUML da arquitetura Web](./diagrama-arquitetura-web.puml) — fonte editável do diagrama lógico.
- [PDF anterior](./Diagrama%20de%20Arquitetura%20UatiAppy.pdf) — versão antiga da arquitetura mobile; está obsoleta e não deve ser usada como referência da arquitetura atual.

O SVG e a fonte PlantUML representam a arquitetura Web atual. O PDF anterior foi mantido no repositório para preservar o histórico do artefato, mas está explicitamente identificado como desatualizado; deve ser substituído por um PDF regenerado quando o fluxo de geração e revisão do documento for concluído.

## Stack tecnológica confirmada

| Camada / finalidade | Tecnologia / decisão |
|---|---|
| Tipo de aplicação | Web responsiva |
| Acesso | Um único link no navegador |
| Estrutura das páginas | HTML |
| Estilos e responsividade | CSS |
| Linguagem e interações | JavaScript puro (Vanilla JavaScript) |
| Editor | Visual Studio Code |
| Backend e banco de dados | Supabase / PostgreSQL |
| Hospedagem Web | Vercel |
| Versionamento e gestão | Git e GitHub |
| Automação e CI/CD | GitHub Actions |

A aplicação funcionará em navegadores de celulares e computadores, adaptando a interface ao tamanho da tela. Não será aplicativo nativo, PWA nem exigirá instalação.

A direção definida para o frontend do MVP é HTML, CSS e JavaScript puro, sem React, Vite ou outro framework neste momento. O VS Code é o editor, não uma tecnologia de execução.

## Integração, autenticação e segurança

O Supabase será utilizado como backend e banco de dados PostgreSQL. A aplicação Web consumirá os serviços necessários por SDK/API e HTTPS. O login e o controle de acesso são requisitos do MVP; a escolha de utilizar Supabase Auth especificamente, bem como sua configuração, ainda deve ser confirmada pela equipe.

O acesso a dados e operações deve ser autorizado no backend/banco de dados. Políticas de Row Level Security (RLS), Realtime, funções, tabelas, relacionamentos e demais recursos Supabase serão selecionados e configurados conforme os requisitos aprovados; não se deve presumir que todos serão necessários ou já estejam implementados.

O cadastro e gerenciamento administrativo de contas, a definição da senha inicial, a redefinição de senha e o bloqueio/desativação de contas são responsabilidades previstas para o perfil Administrador. Operações privilegiadas devem ser executadas em ambiente server-side seguro. A tecnologia e a hospedagem específicas dessa camada ainda não foram escolhidas. Chaves privilegiadas, como `service_role`, nunca podem ser incluídas no bundle Web, em variáveis públicas ou expostas ao navegador.

A Vercel hospedará a aplicação Web. GitHub Actions executará testes, verificações e etapas de CI/CD conforme os workflows configurados no repositório. Ambientes e variáveis de ambiente devem ser definidos sem expor valores secretos.

## Modelo de acesso e gerenciamento de contas

O sistema possui dois perfis documentados:

- **Administrador:** responsável por cadastrar e gerenciar contas de funcionários, definir a senha inicial, redefinir senhas e bloquear ou desativar contas.
- **Funcionário:** recebe as credenciais da administração e utiliza a conta para entrar na aplicação Web.

Não há autocadastro nem alteração ou redefinição autônoma de senha pelo funcionário. Contas bloqueadas ou desativadas não devem acessar o sistema. A autorização deve ser aplicada no backend/serviço de dados, e não apenas pela ocultação de opções na interface.

Os procedimentos de provisionamento inicial do Administrador, entrega segura de credenciais, reativação e revogação de sessões permanecem como pontos de validação.

## Metodologia de trabalho

O desenvolvimento do UatiAppy é organizado com o **Scrum**, framework ágil adotado pela equipe. O Scrum orienta a gestão do Product Backlog, o planejamento e a execução das Sprints, as revisões e retrospectivas. Ele é independente da stack técnica: a aplicação permanece Web responsiva com HTML, CSS e JavaScript puro. Consulte o [guia de Metodologia Scrum](../gestao/metodologia-scrum.md).

## Coerência documental e decisões pendentes

Esta documentação deve permanecer alinhada ao [Requisitos e escopo do MVP](../requisitos/escopo-mvp.md), ao [README](../../README.md) e às [Decisões Tecnológicas](./decisoes-tecnologicas.md).

Permanecem para detalhamento: mecanismo de autenticação, serviços Supabase efetivamente necessários, estrutura de pastas e módulos, implementação server-side das operações administrativas, ambientes e variáveis de deploy, matriz de navegadores e tamanhos de tela. Essas definições devem ser registradas em Issues ou decisões técnicas antes de serem tratadas como implementadas.

A direção tecnológica confirmada não deve ser alterada informalmente. Qualquer mudança deve ser discutida com o PO e a equipe, avaliada tecnicamente e registrada.
