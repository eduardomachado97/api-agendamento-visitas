# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Serviço de agendamento de visitas do GesImo (porta 3004, banco `db_agendamentos`). Visão geral, autenticação, Docker e comandos padrão estão em [`../CLAUDE.md`](../CLAUDE.md). O [`README.md`](README.md) daqui está desatualizado (porta 3000, seed de usuário admin, `migrate dev`): em caso de conflito, vale este arquivo e o código.

## Comandos (só o que difere do padrão da raiz)

- Scripts existentes: `build`, `start`, `start:dev`, `start:prod` (`node dist/src/main`), `test`, `prisma:generate|migrate|studio|seed`. **Não há** `lint`, `test:watch`, `test:cov` nem `test:e2e`.
- O único teste (`src/common/validators/business-hour.validator.spec.ts`) cobre um validador que não está ligado a nenhum DTO; `AppointmentsService` não tem testes.
- Prisma client fica em `node_modules` (`@prisma/client`, sem `src/generated`). Não existe `prisma/migrations`: o schema é aplicado com `npx prisma db push`.
- Duas configurações de banco: o CLI do Prisma lê `DATABASE_URL` (`prisma.config.ts`); a aplicação e o seed leem `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME` (ausentes do `.env.example`). `GATEWAY_URL` também é lida e não está no `.env.example`.
- `npm run prisma:seed` insere 4 agendamentos de exemplo (não cria usuário).

## Arquitetura

- Nomes em inglês aqui (`appointments`, model `Appointment`), mas tabela e colunas em português (`agendamento`, `id_agendamento`, `id_imovel`...). Prefixo global `/api`: rotas reais são `/api/appointments`, `/api/health`, Swagger em `/api/docs`.
- A rota pública é `/agendamentos` no gateway (`../gesimo-gateway/src/agendamentos/`), que repassa para `/api/appointments`. O front nunca chama `/appointments`.
- **Não há validação de JWT neste serviço.** `src/auth/roles.guard.ts` confia no header `x-user-role` enviado pelo gateway (ausente = 403); não existe `JwtAuthGuard` nem `src/common/guards`. A segurança depende de o serviço só ser alcançável pelo gateway: `main.ts` escuta em `127.0.0.1`.
- `ValidationPipe` global com `whitelist` + `forbidNonWhitelisted`: qualquer campo fora do DTO devolve 400.
- Dependência circular com o gateway: o `POST` chama o gateway de volta (`GATEWAY_URL`, padrão `http://localhost:4000`) repassando o header `Authorization` para conferir imóvel, locador e locatário.

## Regras de negócio (conferidas no código, `src/appointments/appointments.service.ts`)

- **Horário comercial:** segunda a sexta, início em hora cheia das 09h às 17h (slot de 1h, expediente até 18h). Validado só no service (`assertBusinessHour`), que não checa segundos. Sem feriados.
- **Fuso:** nenhum fuso explícito; usa o horário local do processo (`getDay`/`getHours`). O front envia ISO em UTC. Em container sem `TZ` o expediente é avaliado em UTC (09h–18h UTC = 06h–15h de Brasília).
- **Passado e antecedência:** `data < agora` devolve 400. Não há antecedência mínima nem limite futuro.
- **Conflito de horários: não existe.** O `@unique` em `data` foi removido "conforme alinhamento com o P.O." e `create` não consulta agendamentos existentes; dois agendamentos no mesmo horário (mesmo imóvel ou não) são aceitos.
- **Slots disponíveis:** `availableSlots()` existe no service (ocupação global por hora, ignora `CANCELED`, slot passado = indisponível), mas **não tem rota no controller**. `GET /agendamentos/available-slots` cai em `GET :id` e devolve 400.
- **Status:** `SCHEDULED` (padrão do banco), `CANCELED`, `COMPLETED`. O DTO exige `status` no `POST` e aceita qualquer um dos três. Não há rota de edição/reagendamento nem de marcar `COMPLETED`.
- **Cancelar** (`DELETE :id`): soft delete, só muda o status para `CANCELED`; qualquer USER cancela qualquer agendamento; id inexistente gera 500 (sem checagem prévia). **Excluir** (`DELETE :id/hard`): só ADMIN (checado no gateway e aqui), 404 se não existir.
- **Escopo:** a tabela não guarda o usuário criador. `GET` devolve todos os agendamentos para USER e ADMIN, apesar do comentário "LISTAR TODOS DO USUÁRIO" no gateway.
- **Retorno do `GET`:** array puro ordenado por `data` crescente, sem paginação (o front aceita também `{ data: [...] }`). `GET :id` existe aqui mas não é exposto pelo gateway.
- **Referências externas:** `id_imovel`, `id_locador`, `id_locatario` são inteiros sem FK, opcionais no DTO e no schema ("folgas e reuniões genéricas"). Porém `validarEntidades` sempre consulta os três no gateway, então na prática os três são obrigatórios; qualquer falha (inclusive gateway fora do ar) vira 400 genérico.
- **Locador e escopo do corretor:** como a consulta usa o token do usuário e `api-locador` filtra por `usuario_id`, um USER só agenda com locadores dele.

## Problemas conhecidos (lidos no código em 2026-11-12, não executados)

- `validarEntidades` chama `/locador/:id`, mas a rota do gateway é `/locadores/:id`: o `POST` tende a falhar sempre com 400.
- O front (`../gesimo-front/src/components/Formularios/FormularioAgendamento.jsx`) envia `titulo` (campo fora do DTO), `status: 'AGENDADO'` (fora do enum) e IDs `null`: 400 na validação.
- Em Docker, `listen` em `127.0.0.1` impede o gateway de alcançar o container, e o `HEALTHCHECK` do `Dockerfile` consulta `/health` em vez de `/api/health`.
- Fallback do gateway para este serviço é `http://localhost:3003` (porta do imóveis); sem `AGENDAMENTOS_MICROSERVICE_URL` o gateway bate no serviço errado.
