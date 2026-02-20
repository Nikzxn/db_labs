SELECT COUNT(*) as views_count 
FROM information_schema.views 
WHERE table_schema = 'public';

SELECT routine_name, routine_type
FROM information_schema.routines 
WHERE routine_schema = 'public' 
  AND routine_type = 'FUNCTION';

SELECT routine_name, routine_type
FROM information_schema.routines 
WHERE routine_schema = 'public' 
  AND routine_type = 'PROCEDURE';

SELECT COUNT(*) as triggers_count
FROM information_schema.triggers 
WHERE trigger_schema = 'public';

SELECT * FROM low_stock_warehouse1 WHERE stock_count < 40;
SELECT * FROM top5_goods_by_month(2025, 9);
CALL get_transfer_list();
CALL get_transfer_list_with_capacity(150);
CALL compare_goods_demand('Чай чёрный 100п', 'Сахар 5кг');
DO $$
DECLARE
    v_id INT;
    v_name TEXT;
    v_growth NUMERIC;
BEGIN
    CALL get_max_demand_growth('2025-09-01', '2025-09-05', v_id, v_name, v_growth);
    RAISE NOTICE 'Товар с максимальным ростом: % (ID: %, прирост: %)', v_name, v_id, v_growth;
END $$;
DO $$
DECLARE
    v_id INT;
    v_name TEXT;
    v_sales BIGINT;
BEGIN
    CALL get_min_sales_good('2025-09-01', '2025-09-05', v_id, v_name, v_sales);
    RAISE NOTICE 'Товар с минимальными продажами: % (продано: %)', v_name, v_sales;
END $$;
INSERT INTO sales (good_id, good_count) 
VALUES (1, 500);
INSERT INTO sales (good_id, good_count) 
VALUES ((SELECT id FROM goods WHERE name = 'Чай чёрный 100п'), 0);
BEGIN;

UPDATE warehouse2 
SET good_count = 100 
WHERE good_id = (SELECT id FROM goods WHERE name = 'Кофе арабика 1кг');

ROLLBACK;
BEGIN;

DELETE FROM goods WHERE name = 'Кофе арабика 1кг';

ROLLBACK;
BEGIN;
INSERT INTO sales (good_id, good_count) 
VALUES ((SELECT id FROM goods WHERE name = 'Кофе арабика 1кг'), 5);
ROLLBACK; 
CALL forecast_demand('Чай чёрный 100п', '2025-09-01', '2025-09-05');