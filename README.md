# LuchStroy Group CRM — прототип на NocoDB + Metabase

Запуск одной командой. Включает:

- PostgreSQL с полной схемой (объекты, сделки, 3 воронки, заявки ТО, склад, аудит)
- NocoDB — таблицы, формы, kanban-вью, права
- Metabase — дашборды (воронка, LTV)

## Запуск

```bash
docker compose down -v
cp .env.example .env
docker compose up -d