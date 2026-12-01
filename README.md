# UatiAppy 💬

## Sobre o projeto

O *UatiAppy* é um projeto acadêmico de aplicação Web responsiva para comunicação institucional e troca de mensagens, inspirado em plataformas como o WhatsApp.

A aplicação será acessada por um único link no navegador, tanto em celulares quanto em computadores. A interface será Mobile First e deverá adaptar-se aos diferentes tamanhos de tela.

## Arquitetura atual

- *Frontend:* HTML5, CSS3 e JavaScript puro (módulos ES nativos).
- *Backend e banco:* Supabase Auth, Edge Functions e PostgreSQL.
- *Segurança:* Row Level Security (RLS), validações server-side e auditoria.
- *Hospedagem:* Vercel como site estático.
- *CI:* GitHub Actions.
- *Desenvolvimento:* Node.js para scripts e testes; Visual Studio Code como editor.

React, React Native, Expo, Vite e bundlers não são utilizados nesta etapa. O SDK Supabase é carregado via CDN com versão fixada. O script de build gera a configuração pública do cliente a partir de variáveis de ambiente.

Consulte README-DEV.md para executar localmente e README-AUTH-WEB.md para os fluxos de autenticação e segurança.

## Documentação do projeto

- *Metodologia Scrum e fluxo de trabalho* — framework ágil adotado pela equipe, com papéis e responsabilidades, eventos, artefatos, Sprints e critérios de conclusão.
- *Requisitos e escopo do MVP* — RFs, RNFs, regras de negócio, funcionalidades dentro e fora do MVP, critérios gerais de aceite, rastreabilidade e pendências de validação.
- *Arquitetura do UatiAppy* — stack tecnológica, decisões arquiteturais, diagrama e responsabilidades dos componentes.

Consulte esses documentos antes de implementar funcionalidades ou criar/alterar Issues. Em caso de divergência, registre a dúvida e alinhe com o PO, o TechLead e o orientador; não assuma que uma funcionalidade futura faz parte do MVP.

## 🛠️ Stack tecnológica e plataforma

| Item                        | Tecnologia / definição                                |
| --------------------------- | ----------------------------------------------------- |
| Tipo de aplicação           | Web responsiva                                        |
| Acesso                      | Um único link pelo navegador em celular ou computador |
| Linguagem                   | JavaScript                                            |
| Tecnologias de interface    | HTML, CSS e JavaScript puro (sem framework)           |
| Editor                      | Visual Studio Code                                    |
| Backend e banco de dados    | Supabase / PostgreSQL                                 |
| Hospedagem da aplicação Web | Vercel                                                |
| Versionamento e gestão      | GitHub                                                |
| CI/CD                       | GitHub Actions                                        |

O UatiAppy *não será um aplicativo mobile nativo nem uma PWA*. Não exigirá instalação: o usuário abrirá o endereço da aplicação no navegador. A interface será responsiva para celulares e computadores.

O Supabase será consumido pela aplicação por SDK/API, conforme os serviços necessários ao MVP. Credenciais privilegiadas não podem ser incluídas no código executado no navegador; autorização e políticas de acesso devem ser aplicadas no backend/banco de dados.

## Funcionalidades previstas para o MVP

- Cadastro e provisionamento administrativo de contas.
- Login e logout.
- Identificação básica dos usuários.
- Conversas individuais entre dois participantes.
- Envio e recebimento de mensagens de texto.
- Armazenamento e histórico de mensagens.
- Exibição cronológica e estado das mensagens.
- Tratamento de falhas de envio e controle de acesso.

A interface atual desta PR cobre autenticação e administração de contas. A experiência de conversas/mensagens ainda depende de implementação posterior.

Conversas em grupo ficam fora do MVP, com prioridade mínima. Anexos e edição/exclusão de mensagens também estão fora do MVP inicial e dependem de priorização futura. O produto não terá notificações de mensagens.

## Etapas de desenvolvimento

1. *Planejamento e requisitos:* levantamento, priorização e validação do escopo.
2. *Modelagem:* elaboração dos diagramas UML necessários.
3. *UX/UI:* desenho dos fluxos e interfaces dos casos de uso prioritários, considerando celular e computador.
4. *Arquitetura e desenvolvimento:* implementação da aplicação Web responsiva com HTML, CSS e JavaScript puro, sem React, Vite ou outro framework neste momento.
5. *Persistência:* estruturação do armazenamento e integração com Supabase.
6. *Hospedagem e automação:* publicação Web na Vercel e verificações de CI/CD pelo GitHub Actions.
7. *Testes e validação:* verificação dos requisitos funcionais e não funcionais em navegadores e tamanhos de tela acordados.
8. *Documentação e entrega:* consolidação dos artefatos e preparação da demonstração acadêmica.

## 👥 Organização da equipe e metodologia

A equipe utiliza o *Scrum*, framework ágil e iterativo/incremental, para organizar o desenvolvimento do UatiAppy em Sprints. O Product Owner prioriza o Product Backlog; a equipe seleciona e executa o trabalho do Sprint; e o incremento é acompanhado por meio de GitHub Issues, Pull Requests, revisão do SQA e validação do TechLead.

O ciclo de trabalho contempla *Product Backlog → Sprint Planning → desenvolvimento e acompanhamento → revisão/testes → Sprint Review → Sprint Retrospective → próximo Sprint*. O incremento só é considerado integrado após atender aos critérios de aceite e verificações obrigatórias, ser aprovado e mesclado em main. Consulte Metodologia Scrum e fluxo de trabalho para as práticas e responsabilidades da equipe.

As atividades são acompanhadas por meio das *GitHub Issues*, GitHub Projects e Pull Requests. Antes de abrir uma nova Issue, verifique se já existe uma tarefa equivalente e consulte a documentação de requisitos e arquitetura para manter o trabalho alinhado ao MVP e à stack definida.

## 📌 Resultados esperados

Entregar uma aplicação Web responsiva funcional, acessível por um único link em celulares e computadores, que demonstre a comunicação textual individual entre usuários, além de evidenciar a aplicação prática de engenharia de software, modelagem UML, testes e colaboração em equipe.

---

*UatiAppy — Conectando pessoas através da comunicação!* 🚀