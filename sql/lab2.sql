-- 1)
-- Вывести товары, упорядочив в алфавитном порядке по наименованию и в
-- обратном порядке по приоритету
SELECT *
FROM goods
ORDER BY name, priority DESC;

-- 2) Посчитать количество товаров в заявках за заданную дату
SELECT COALESCE(SUM(good_count),0) AS sold_on_date
FROM sales
WHERE create_date='2025-09-02';

SELECT COALESCE(SUM(good_count),0) AS sum_last_month
FROM sales
WHERE create_date >= (date_trunc('month', CURRENT_DATE) - INTERVAL '1 month');

-- выборка с подзапросами
-- (3) 1 Вывести все заявки на товары с приоритетом меньше заданного
SELECT s.*
FROM sales AS S
JOIN goods AS g
    ON g.id = s.good_id
WHERE g.priority < 3
ORDER BY s.create_date, s.id;
-- (4) 2 Вывести наименования на товары, отсутствующие на «складе 1»
SELECT g.name, g.id
FROM goods AS g
LEFT JOIN warehouse1 as w1
    ON g.id = w1.good_id
WHERE w1.id IS NULL
ORDER BY g.name;

-- (5) Вывести заявки и наименования товаров, включая товары, на которые не было заявок
SELECT g.name, s.id
FROM goods AS g
LEFT JOIN sales AS s
    ON s.good_id = g.id;
-- (6) Вывести количество товаров, на которые не было заявок за заданную дату
SELECT COUNT(*) AS not_sold_on_date
FROM goods AS g
WHERE NOT EXISTS (
    SELECT 1
    FROM sales AS s
    WHERE s.good_id = g.id
        AND s.create_date >= (CURRENT_DATE - INTERVAL '1 year')
);
-- для реализации проекта
-- (7) Вывести суммарное количество заданного товара на первом и втором складах.
SELECT g.name, 
COALESCE(w1.good_count, 0) AS w1_count,
COALESCE(w2.good_count, 0) AS w1_count,
COALESCE(w1.good_count, 0) + COALESCE(w2.good_count, 0) as total
FROM goods as g
LEFT JOIN warehouse1 AS w1 ON w1.good_id = g.id
LEFT JOIN warehouse2 AS w2 ON w2.good_id = g.id
WHERE g.id = 3;

-- (8) Пять самых популярных товаров за заданный промежуток времени, упорядочив в порядке уменьшения спроса.
SELECT g.name, SUM(s.good_count) AS qty
FROM sales s
JOIN goods g ON g.id = s.good_id
WHERE s.create_date BETWEEN '2025-09-01' AND '2025-09-02'
GROUP BY g.name
ORDER BY qty DESC, g.name DESC
LIMIT 5;

-- (9) 
SELECT g.name, SUM(s.good_count) AS qty
FROM sales s
JOIN goods g ON g.id = s.good_id
WHERE s.create_date BETWEEN '2025-09-01' AND '2025-09-02'
GROUP BY g.name
ORDER BY qty DESC, g.name DESC
LIMIT 5;

-- Вставка
INSERT INTO goods (name, priority) VALUES
  ('Чакчак 10 т.', 1);
INSERT INTO sales (good_id, good_count, create_date) VALUES
  ((SELECT id FROM goods WHERE name = 'Чакчак 10 т.'), 100, DATE '2025-09-05');

-- через транзакцию
BEGIN;
  INSERT INTO warehouse1(good_id, good_count) VALUES ((
    SELECT id FROM goods WHERE name = 'gggg'
  ), 10);
  INSERT INTO warehouse2(good_id, good_count) VALUES ((
    SELECT id FROM goods WHERE name = 'gggg'
  ), 20);
COMMIT;

BEGIN;
DELETE FROM warehouse1 w1
WHERE EXISTS (
  SELECT * 
  FROM goods AS g
  WHERE w1.good_id = g.id
  AND g.priority = '1'
);
COMMIT;

-- 1) Удалить заявки, у которых дата меньше заданной
DELETE FROM sales
WHERE create_date < '2025-09-03'
RETURNING *;

-- 2) Удалить товары, не имеющие заявок (вообще)
--    Связанные строки на складах удалятся по ON DELETE CASCADE.
DELETE FROM goods g
WHERE NOT EXISTS (
  SELECT 1 FROM sales s WHERE s.good_id = g.id
)
RETURNING *;

-- 3) Удалить конкретный товар и все заявки на него
--    (и остатки на складах тоже удалятся из-за CASCADE).
DELETE FROM goods
WHERE name = 'Кофе арабика 1кг'
RETURNING *;

BEGIN;

WITH tgt AS (
  SELECT w1.id
  FROM warehouse1 w1
  JOIN goods g ON g.id = w1.good_id
  ORDER BY g.priority ASC, g.name ASC, w1.id ASC
  LIMIT 1
)
DELETE FROM warehouse1 w1
WHERE w1.id IN (SELECT id FROM tgt)
RETURNING *;

ROLLBACK; -- COMMIT

-- модификация по фильтру
-- 1 Изменить количество товаров с заданным наименованием
UPDATE warehouse1
SET good_count = 123
WHERE good_id = (SELECT id FROM goods WHERE name = 'Мёд 1кг');

-- 2 Списать 5 единиц заданного товара со «склада 1»
UPDATE warehouse1
SET good_count = GREATEST(good_count - 5, 0)
WHERE good_id = (SELECT id FROM goods WHERE name = 'Мёд 1кг');

-- 3 Списать 5 единиц заданного товара со «склада 1». Если количество товара
-- на этом складе меньше 5, недостающее число списать со второго склада.
-- BEGIN;
-- WITH c AS (
--   SELECT w1.good_id AS gid, w1.good_count AS c1
--   FROM warehouse1 w1
--   WHERE w1.good_id = (SELECT id FROM goods WHERE name = 'Сахар 5кг')
--   FOR UPDATE
-- ),
-- u1 AS (
--   UPDATE warehouse1 w1
--   SET good_count = w1.good_count - LEAST(5, (SELECT c1 FROM c))
--   WHERE w1.good_id = (SELECT gid FROM c)
--   RETURNING 1
-- )
-- UPDATE warehouse2 w2
-- SET good_count = w2.good_count - GREATEST(0, 5 - (SELECT c1 FROM c))
-- WHERE w2.good_id = (SELECT gid FROM c);
-- COMMIT;
BEGIN;

WITH s AS (
  SELECT w1.good_id AS gid, w1.good_count AS c1
  FROM warehouse1 w1
  WHERE w1.good_id = 2
  FOR UPDATE
), u1 AS (
  UPDATE warehouse1 w1
  SET good_count = w1.good_count - LEAST(60, s.c1)
  FROM s
  WHERE w1.good_id = s.gid
  RETURNING 1
)
UPDATE warehouse2 w2
SET good_count = w2.good_count - GREATEST(0, 60 - s.c1)
FROM s
WHERE w2.good_id = s.gid;

COMMIT;

BEGIN;

SELECT w1.good_id AS gid, w1.good_count AS c1
FROM warehouse1 w1
JOIN goods g ON g.id = w1.good_id
WHERE g.id = '2'
FOR UPDATE;
\gset

UPDATE warehouse1
SET good_count = good_count - LEAST(60, :c1)
WHERE good_id = :gid;

UPDATE warehouse2
SET good_count = good_count - GREATEST(0, 60 - :c1)
WHERE good_id = :gid;

COMMIT;


-- модификация в рамках транзакции
-- 1 В рамках транзакции поменять заданный товар во всех заявках на другой и удалить его.
BEGIN;
UPDATE sales
SET good_id = (SELECT id FROM goods WHERE name = 'cat')
WHERE good_id = (SELECT id FROM goods WHERE name = 'dog');

DELETE FROM goods
WHERE name = 'dog';
ROLLBACK;

-- 2 то же, что и п1, но транзакцию откатить
BEGIN;
UPDATE sales
SET good_id = (SELECT id FROM goods WHERE name = 'cat')
WHERE good_id = (SELECT id FROM goods WHERE name = 'dog');

DELETE FROM goods
WHERE name = 'dog';
COMMIT;