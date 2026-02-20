TRUNCATE TABLE warehouse1, warehouse2, sales, goods RESTART IDENTITY CASCADE;

BEGIN;

INSERT INTO goods (name, priority) VALUES
  ('Кофе арабика 1кг', 1),
  ('Чай чёрный 100п', 2),
  ('Сахар 5кг', 3),
  ('Кружка 300мл', 5),
  ('dog', 4),
  ('Сушенные уши кроля', 4),
  ('cat', 4);

INSERT INTO warehouse2 (good_id, good_count)
VALUES
  ((SELECT id FROM goods WHERE name = 'Кофе арабика 1кг'), 200),
  ((SELECT id FROM goods WHERE name = 'Чай чёрный 100п'), 400),
  ((SELECT id FROM goods WHERE name = 'Сахар 5кг'), 350),
  ((SELECT id FROM goods WHERE name = 'Кружка 300мл'), 120),
  ((SELECT id FROM goods WHERE name = 'Мёд 1кг'), 180);

INSERT INTO warehouse1 (good_id, good_count)
VALUES
  ((SELECT id FROM goods WHERE name = 'Кофе арабика 1кг'), 30),
  ((SELECT id FROM goods WHERE name = 'Чай чёрный 100п'), 50),
  ((SELECT id FROM goods WHERE name = 'Сахар 5кг'), 40),
  ((SELECT id FROM goods WHERE name = 'Мёд 1кг'), 25);

INSERT INTO sales (good_id, good_count, create_date) VALUES
  ((SELECT id FROM goods WHERE name = 'Чай чёрный 100п'), 12, DATE '2025-09-01'),
  ((SELECT id FROM goods WHERE name = 'Сахар 5кг'), 7,  DATE '2025-09-01'),
  ((SELECT id FROM goods WHERE name = 'cat'), 7,  DATE '2025-09-01'),
  ((SELECT id FROM goods WHERE name = 'dog'), 70,  DATE '2025-09-01'),
  ((SELECT id FROM goods WHERE name = 'Кружка 300мл'), 10, DATE '2025-09-02'),
  ((SELECT id FROM goods WHERE name = 'Чай чёрный 100п'), 9,  DATE '2025-09-03'),
  ((SELECT id FROM goods WHERE name = 'Мёд 1кг'), 4,  DATE '2025-09-03'),
  ((SELECT id FROM goods WHERE name = 'Сахар 5кг'), 8,  DATE '2025-09-04'),
  ((SELECT id FROM goods WHERE name = 'Чай чёрный 100п'), 7,  DATE '2025-09-05');

COMMIT;
