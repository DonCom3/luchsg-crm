-- ============================================================
-- Сид: 3 воронки, этапы, переходы, демо-данные
-- ============================================================

INSERT INTO pipelines (kind, name) VALUES
  ('DESIGN',  'Проектирование'),
  ('INSTALL', 'Монтажные работы'),
  ('SERVICE', 'Техническое обслуживание')
ON CONFLICT (kind) DO NOTHING;

-- DESIGN
INSERT INTO stages (pipeline_id, code, name, sort_order, is_final, is_success, sla_hours) VALUES
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'lead',          'Лид',            1, false, false, 24),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'qualification', 'Квалификация',   2, false, false, 72),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'tz',            'ТЗ',             3, false, false, 120),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'estimate',      'Смета проекта',  4, false, false, 120),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'approval',      'Согласование',   5, false, false, 168),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'contract',      'Договор',        6, false, false, 72),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'in_progress',   'Проектирование', 7, false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'expertise',     'Экспертиза',     8, false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='DESIGN'), 'done',          'Завершено',      9, true,  true,  NULL)
ON CONFLICT (pipeline_id, code) DO NOTHING;

-- INSTALL
INSERT INTO stages (pipeline_id, code, name, sort_order, is_final, is_success, sla_hours) VALUES
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'lead',          'Лид',             1,  false, false, 24),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'site_survey',   'Выезд на объект', 2,  false, false, 72),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'estimate',      'Смета',           3,  false, false, 120),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'tender',        'Тендер',          4,  false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'contract',      'Договор',         5,  false, false, 72),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'mobilization',  'Мобилизация',     6,  false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'works',         'Работы',          7,  false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'commissioning', 'Пусконаладка',    8,  false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'signoff',       'Сдача',           9,  false, false, 168),
  ((SELECT id FROM pipelines WHERE kind='INSTALL'), 'closed',        'Закрыто',         10, true,  true,  NULL)
ON CONFLICT (pipeline_id, code) DO NOTHING;

-- SERVICE
INSERT INTO stages (pipeline_id, code, name, sort_order, is_final, is_success, sla_hours) VALUES
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'new',         'Новая',         1, false, false, 2),
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'dispatched',  'Назначена',     2, false, false, 4),
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'on_site',     'На объекте',    3, false, false, 24),
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'diagnostics', 'Диагностика',   4, false, false, 24),
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'approval',    'Согласование',  5, false, false, 24),
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'in_progress', 'Работы',        6, false, false, NULL),
  ((SELECT id FROM pipelines WHERE kind='SERVICE'), 'closed',      'Закрыта',       7, true,  true,  NULL)
ON CONFLICT (pipeline_id, code) DO NOTHING;

-- Разрешённые переходы (линейно: этап → следующий по sort_order)
INSERT INTO stage_transitions (pipeline_id, from_stage_id, to_stage_id)
SELECT s.pipeline_id, s.id, s_next.id
FROM stages s
JOIN stages s_next
  ON s_next.pipeline_id = s.pipeline_id
 AND s_next.sort_order  = s.sort_order + 1
ON CONFLICT DO NOTHING;

-- Демо-данные
INSERT INTO users (email, full_name, role)
VALUES ('admin@luchsg.ru', 'Администратор', 'admin')
ON CONFLICT (email) DO NOTHING;

INSERT INTO organizations (inn, name, short_name, org_type)
VALUES ('7700000000', 'ООО «Демо-Заказчик»', 'Демо-Заказчик', 'owner')
ON CONFLICT (inn) DO NOTHING;

INSERT INTO sites (organization_id, name, address, purpose, fire_category)
SELECT o.id, 'Склад на Ленина', 'г. Москва, ул. Ленина, 1', 'warehouse', 'B'
FROM organizations o
WHERE o.inn = '7700000000'
  AND NOT EXISTS (SELECT 1 FROM sites WHERE name = 'Склад на Ленина');

INSERT INTO deals (site_id, pipeline_id, stage_id, title, amount, owner_id)
SELECT
  (SELECT id FROM sites WHERE name = 'Склад на Ленина' LIMIT 1),
  (SELECT id FROM pipelines WHERE kind = 'DESIGN'),
  (SELECT id FROM stages WHERE code = 'lead'
     AND pipeline_id = (SELECT id FROM pipelines WHERE kind = 'DESIGN')),
  'Проект АПС для склада',
  450000,
  (SELECT id FROM users WHERE email = 'admin@luchsg.ru')
WHERE NOT EXISTS (SELECT 1 FROM deals WHERE title = 'Проект АПС для склада');