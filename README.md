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
```

Подождать ~15 секунд, пока postgres пройдёт healthcheck.

## Проверка, что всё поднялось

```bash
docker compose ps
docker exec -it luchsg-postgres psql -U luchsg -d luchsg_crm -c "\dt"
docker exec -it luchsg-postgres psql -U luchsg -d luchsg_crm -c "SELECT kind, name FROM pipelines;"
docker exec -it luchsg-postgres psql -U luchsg -d luchsg_crm -c "SELECT id, title, amount FROM deals;"
docker exec -it luchsg-postgres psql -U luchsg -d luchsg_crm -c "SELECT * FROM mv_pipeline_funnel;"
```

Ожидаемо: 3 воронки (`DESIGN`, `INSTALL`, `SERVICE`), 1 демо-сделка, витрина с 1 строкой.

## Доступы

| Сервис | URL | Что делать |
|---|---|---|
| NocoDB | http://localhost:8080 | Первый вход — создать админа. New Base → PostgreSQL: host `postgres`, port `5432`, db `luchsg_crm`, user/pass из `.env` |
| Metabase | http://localhost:3000 | Мастер настройки → Add Database → PostgreSQL (те же параметры) |
| PostgreSQL | localhost:5432 | `psql -h localhost -U luchsg -d luchsg_crm` |

## Настройка NocoDB

1. Открыть http://localhost:8080 → создать администратора.
2. **New Base** → **PostgreSQL**: host `postgres`, port `5432`, db `luchsg_crm`, user/pass из `.env`.
3. Создать вью:
   - **Deals (Design)** — таблица `deals`, фильтр `pipeline_id = 1`, Kanban, group by `stage_id`.
   - **Deals (Install)** — фильтр `pipeline_id = 2`, Kanban.
   - **Tickets** — таблица `tickets`, Kanban по `status`.
   - **Sites** — таблица `sites`, Grid.

## Настройка Metabase

1. http://localhost:3000 → мастер → Add Database → PostgreSQL (`postgres`, `5432`, `luchsg_crm`, user/pass из `.env`).
2. Вопрос «Воронка»: `SELECT * FROM mv_pipeline_funnel ORDER BY pipeline, sort_order;` → Bar.
3. Вопрос «LTV»: `SELECT * FROM mv_site_ltv ORDER BY project_revenue DESC;` → Table.
4. New Dashboard → добавить оба вопроса.

## Обновление витрин

```bash
docker exec -i luchsg-postgres psql -U luchsg -d luchsg_crm -c \
  "REFRESH MATERIALIZED VIEW CONCURRENTLY mv_pipeline_funnel; \
   REFRESH MATERIALIZED VIEW CONCURRENTLY mv_site_ltv;"
```

## Остановка

```bash
docker compose down          # сохраняет данные
docker compose down -v       # удаляет данные
```
