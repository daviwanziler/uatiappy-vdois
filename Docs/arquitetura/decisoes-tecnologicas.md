# Decisões Tecnológicas — UatiAppy

## 1. Objetivo e status

Registrar as decisões tecnológicas adotadas para o UatiAppy e separar o que já foi definido pela equipe das decisões de implementação que ainda precisam ser detalhadas.

**Decisão de plataforma:** aplicação Web responsiva, acessível por um único link no navegador em celulares e computadores.

**Tecnologias e ferramentas confirmadas:** JavaScript, HTML, CSS, Visual Studio Code, Supabase/PostgreSQL, Vercel, GitHub e GitHub Actions.

**Direção técnica definida para o frontend do MVP:** HTML para estrutura, CSS para apresentação e JavaScript puro (Vanilla JavaScript) para lógica e interações, sem React, Vite ou outro framework neste momento.

As decisões anteriores de aplicativo nativo com React Native e Expo ficam **superadas** pela definição Web. A aplicação não será PWA e não exigirá instalação ou distribuição em lojas.

## 2. Plataforma e desenvolvimento

| Elemento | Tecnologia / decisão | Responsabilidade |
|---|---|---|
| Plataforma principal | Aplicação Web responsiva | Um único sistema para celular e computador |
| Acesso | Navegador por URL | Acesso sem instalação |
| Linguagem | JavaScript puro (Vanilla JavaScript) | Lógica e interações da aplicação |
| Estrutura das páginas | HTML | Estrutura semântica das páginas Web |
| Estilos e responsividade | CSS | Apresentação e adaptação a telas |
| Editor | Visual Studio Code (VS Code) | Edição e organização do código-fonte |

A interface deve adaptar-se a diferentes larguras de tela e permanecer utilizável em navegadores de celulares e computadores. Não incluir recursos de instalação PWA, service worker ou distribuição em lojas como requisito do MVP.

## 3. Backend, autenticação e dados

| Elemento | Tecnologia / decisão | Responsabilidade / status |
|---|---|---|
| Backend como serviço | Supabase | Plataforma de backend definida |
| Banco de dados | PostgreSQL gerenciado pelo Supabase | Persistência dos dados |
| Integração | SDK/API do Supabase | Comunicação da aplicação com os serviços |
| Autenticação | Necessária para o MVP; mecanismo a confirmar | Login, sessão e controle de acesso |

O VS Code será utilizado como editor e **não será conectado diretamente ao painel do Supabase**. A aplicação Web em execução comunicará-se com o Supabase por SDK/API, usando HTTPS e configuração apropriada de variáveis de ambiente.

Login, controle de sessão e autorização são necessidades funcionais do MVP. A equipe ainda deve confirmar se utilizará Supabase Auth ou outro mecanismo compatível; não considerar essa escolha técnica concluída apenas porque o Supabase foi definido como backend.

A seleção e configuração dos recursos específicos do Supabase ainda devem ser detalhadas conforme os requisitos aprovados. Isso inclui decidir o uso de Supabase Auth, Realtime, políticas de Row Level Security (RLS), funções, tabelas e relacionamentos. Não se deve presumir que todos serão necessários.

**Segurança no navegador:** somente configurações/chaves apropriadas para cliente podem ser disponibilizadas à aplicação Web. Chaves privilegiadas, como `service_role`, nunca podem ser incluídas no bundle, no navegador ou em variáveis públicas. Operações administrativas privilegiadas devem ocorrer em ambiente seguro no servidor, com mecanismo e hospedagem a definir. A autorização e as políticas de acesso devem ser aplicadas no backend/banco de dados, e não apenas na interface.

## 4. Repositório, automação e hospedagem

| Elemento | Tecnologia | Responsabilidade |
|---|---|---|
| Versionamento e gestão | Git e GitHub | Código-fonte, branches, Issues e Pull Requests |
| Automação | GitHub Actions | Testes, verificações e etapas de CI/CD conforme workflows configurados |
| Hospedagem Web | Vercel | Publicação da aplicação Web e gestão dos ambientes de deploy |

A Vercel será utilizada para hospedar a aplicação Web. O fluxo de deploy deverá ser integrado ao repositório e aos workflows definidos pela equipe. Ambientes e variáveis de ambiente devem ser configurados sem registrar valores secretos na documentação ou no GitHub.

## 5. Visão simplificada da arquitetura

1. Administradores e Funcionários acessam a mesma aplicação Web responsiva por um navegador em celular ou computador.
2. A aplicação Web é publicada pela Vercel e disponibilizada por um único endereço.
3. A aplicação comunica-se com os serviços selecionados do Supabase por SDK/API, usando HTTPS.
4. O Supabase fornece os serviços de backend e acesso ao PostgreSQL. O uso de Auth, Realtime, RLS e funções deve ser definido conforme os requisitos.
5. Operações administrativas privilegiadas, como provisionar usuários ou redefinir credenciais, devem ocorrer em ambiente seguro no servidor. O mecanismo e a hospedagem dessa camada ainda serão definidos; segredos não podem ser enviados ao navegador.
6. GitHub mantém o código e o fluxo de revisão; GitHub Actions automatiza testes e verificações configuradas.

## 6. Pontos ainda pendentes

- [ ] Validar com PO e equipe a abordagem HTML, CSS e JavaScript puro e registrar eventual necessidade de reavaliação.
- [ ] Definir a estrutura de pastas, organização dos módulos JavaScript, navegação entre páginas e convenções de código para a aplicação Web.
- [ ] Confirmar o mecanismo de autenticação do MVP (incluindo a decisão sobre Supabase Auth) e documentar sua configuração.
- [ ] Definir quais outros recursos do Supabase serão utilizados no MVP (por exemplo, Realtime e RLS) e documentar suas configurações.
- [ ] Definir a implementação e hospedagem seguras das operações administrativas de contas, sem expor credenciais privilegiadas no navegador.
- [ ] Definir ambientes de desenvolvimento, teste e produção e suas variáveis de ambiente, sem registrar valores secretos.
- [ ] Definir a matriz inicial de navegadores e tamanhos de tela suportados.
- [ ] Registrar eventual validação formal do orientador, se exigida pelo processo acadêmico.

## 7. Restrições e cuidados

- Não desenvolver aplicativo mobile nativo com React Native/Expo para o escopo atual.
- Não tratar a aplicação como PWA nem adicionar instalação na tela inicial como requisito.
- Não incluir chaves privadas, tokens administrativos ou segredos no repositório ou no código executado no navegador.
- Não expor credenciais privilegiadas do Supabase (como `service_role`) no bundle Web ou em variáveis públicas.
- Aplicar autorização e políticas de acesso no backend/banco de dados; não confiar apenas em validações da interface.
- Não considerar serviços Supabase, workflows, ambientes ou funcionalidades como implementados apenas por constarem nesta arquitetura.
- Não introduzir React, Vite ou outro framework sem uma decisão posterior registrada e justificada pela equipe.

## 8. Relação com o planejamento

Este registro complementa a Issue #55 — [Definir arquitetura e padrões técnicos do UatiAppy](https://github.com/daviwanziler/uatiappy-vdois/issues/55) — e deve ser lido em conjunto com o escopo do MVP, o README e o diagrama de arquitetura.

A plataforma Web responsiva e a abordagem HTML, CSS e JavaScript puro estão registradas como direção inicial para o MVP. VS Code é o editor; Supabase/PostgreSQL, Vercel, GitHub e GitHub Actions compõem a infraestrutura. Os detalhes de implementação e os serviços Supabase necessários devem ser refinados antes das tarefas dependentes.
