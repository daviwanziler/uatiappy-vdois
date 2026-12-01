# Metodologia de desenvolvimento — Scrum

## 1. Framework adotado

A equipe do **UatiAppy utiliza o Scrum**, um framework ágil, iterativo e incremental, para planejar, desenvolver, inspecionar e adaptar o produto ao longo do projeto.

O Scrum será aplicado ao desenvolvimento do MVP. O trabalho será organizado em Sprints com objetivo definido, Product Backlog priorizado e um incremento potencialmente utilizável ao final de cada ciclo.

## 2. Papéis e responsabilidades na equipe

As responsabilidades são distribuídas conforme as funções já definidas no projeto:

- **Product Owner (PO):** maximiza o valor do produto, esclarece necessidades, mantém e prioriza o Product Backlog e valida se os resultados atendem aos requisitos e objetivos do MVP.
- **TechLead:** orienta decisões técnicas, acompanha a execução, revisa arquitetura e código, verifica critérios técnicos e coordena a integração das entregas. A função de TechLead é uma responsabilidade técnica da equipe, não um papel oficial adicional do Scrum.
- **Desenvolvedores:** planejam e implementam os itens selecionados para o Sprint, mantêm a qualidade técnica e integram o trabalho por Pull Requests.
- **SQA:** apoia a estratégia de qualidade, prepara e executa testes, registra defeitos e verifica correções antes da integração.
- **UI/UX:** contribui com pesquisa, fluxos, protótipos e validação de usabilidade conforme as prioridades do Product Backlog.

A equipe trabalha de forma colaborativa e compartilha a responsabilidade pela qualidade do incremento.

## 3. Artefatos e ferramentas

| Elemento Scrum | Aplicação no UatiAppy |
|---|---|
| Product Backlog | GitHub Issues priorizadas pelo PO |
| Sprint Backlog | Issues selecionadas para o Sprint e acompanhadas no GitHub Projects |
| Incremento | Funcionalidades integradas, testadas e compatíveis com a Definition of Done |
| Transparência do trabalho | GitHub Projects, Issues, Pull Requests e documentação |
| Integração contínua | GitHub Actions |
| Revisão e validação | Pull Requests, testes do SQA e revisão técnica |

## 4. Eventos e ciclo de cada Sprint

1. **Sprint Planning:** PO e equipe definem o Sprint Goal, selecionam itens prioritários do Product Backlog e estabelecem um plano de execução realista.
2. **Desenvolvimento e acompanhamento:** desenvolvedores trabalham nas Issues selecionadas; a equipe acompanha o progresso no GitHub Projects e comunica impedimentos.
3. **Daily Scrum (acompanhamento diário):** a equipe pode realizar uma reunião diária curta para inspecionar o progresso em direção ao Sprint Goal e adaptar o plano das próximas 24 horas. Se a frequência ou formato acadêmico precisar ser ajustado, isso deve ser acordado pela equipe.
4. **Sprint Review:** a equipe apresenta o incremento concluído às partes interessadas, coleta feedback e atualiza o Product Backlog conforme necessário.
5. **Sprint Retrospective:** a equipe inspeciona o processo, identifica melhorias e define ações para o próximo Sprint.

O Sprint seguinte começa após a revisão do incremento e o planejamento do próximo objetivo, sem transportar automaticamente itens incompletos como se estivessem concluídos.

## 5. Fluxo de desenvolvimento e integração

Para cada item selecionado para o Sprint:

1. Confirmar que a Issue está priorizada, compreendida e possui critérios de aceite verificáveis.
2. Atribuir responsável e registrar a Issue no Sprint correspondente no GitHub Projects.
3. Desenvolver em branch própria, mantendo o escopo da Issue.
4. Abrir Pull Request vinculada à Issue, descrevendo mudanças e evidências de teste.
5. Executar os checks automatizados do GitHub Actions e corrigir falhas.
6. O SQA realiza os testes pertinentes e registra os resultados.
7. O TechLead revisa a implementação, arquitetura, segurança e integração.
8. **Aprovação e merge:** mesclar a Pull Request em `main` somente após a aprovação do SQA, a revisão técnica do TechLead, a aprovação dos checks obrigatórios e o atendimento dos critérios da Definition of Done.
9. Atualizar o estado da Issue e do cartão no GitHub Projects.
10. Na Sprint Review, demonstrar o incremento integrado e registrar feedback.

Pull Request aberta ou CI verde isoladamente não significa que o item está concluído. O merge depende também da revisão e dos critérios de aceite.

## 6. Definition of Done (DoD) — critérios mínimos de conclusão

Um item só é considerado concluído quando:

- [ ] Critérios de aceite da Issue atendidos.
- [ ] Implementação revisada e alinhada aos requisitos e à arquitetura aprovada.
- [ ] Testes pertinentes executados, com resultados registrados.
- [ ] Checks obrigatórios do GitHub Actions aprovados.
- [ ] Revisão do SQA concluída quando aplicável.
- [ ] Pull Request aprovada e mesclada em `main`.
- [ ] Documentação atualizada quando a mudança exigir.
- [ ] Issue e cartão do GitHub Projects atualizados.

A DoD pode ser refinada pela equipe, mas não deve ser reduzida para declarar uma entrega pronta sem evidências.

## 7. Gestão do MVP e evolução dos Sprints

O escopo do MVP é controlado pelo Product Backlog. O PO prioriza o que gera mais valor e mantém itens futuros separados do escopo atual. Alterações de escopo durante um Sprint devem ser discutidas pela equipe e não podem comprometer o Sprint Goal.

Ao final de cada Sprint, a equipe inspeciona o incremento, os resultados e o processo. As prioridades seguintes são definidas a partir do Product Backlog atualizado. Um Sprint não deve ser considerado concluído apenas porque o prazo terminou: é necessário avaliar o Sprint Goal, o incremento e os itens que efetivamente atendem à DoD.

## 8. Referências oficiais

- [The Scrum Guide](https://scrumguides.org/scrum-guide.html) — guia oficial do Scrum.
- [Manifesto para Desenvolvimento Ágil de Software](https://agilemanifesto.org/iso/ptbr/manifesto.html).
