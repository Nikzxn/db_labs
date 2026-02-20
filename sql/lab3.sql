
DROP VIEW IF EXISTS low_stock_warehouse1 CASCADE;

CREATE VIEW low_stock_warehouse1 AS
SELECT 
    g.id,
    g.name,
    g.priority,
    COALESCE(w1.good_count, 0) AS stock_count
FROM goods g
LEFT JOIN warehouse1 w1 ON g.id = w1.good_id
ORDER BY g.priority, g.name;



DROP VIEW IF EXISTS top5_goods_by_month;

CREATE OR REPLACE VIEW top5_goods_by_month AS
SELECT 
    g.id,
    g.name,
    SUM(s.good_count) AS total_sales,
    s.create_date,
    g.priority
FROM sales s
JOIN goods g ON s.good_id = g.id
GROUP BY g.id, g.name, g.priority, s.create_date
ORDER BY total_sales DESC
LIMIT 5;






DROP PROCEDURE IF EXISTS get_transfer_list() CASCADE;

CREATE OR REPLACE PROCEDURE get_transfer_list()
LANGUAGE plpgsql
AS $$
DECLARE
    rec RECORD;
BEGIN
    RAISE NOTICE 'СПИСОК ТОВАРОВ ДЛЯ ПЕРЕВОЗА:';
    RAISE NOTICE 'Товар                                    | Склад1          | Склад2          | К перевозу';
    
    FOR rec IN (
        SELECT 
            g.name,
            COALESCE(w1.good_count, 0) AS warehouse1_count,
            COALESCE(w2.good_count, 0) AS warehouse2_count,
            CASE 
                WHEN COALESCE(w2.good_count, 0) > 0 THEN LEAST(w2.good_count, 50)
                ELSE 0
            END AS transfer_amount
        FROM goods g
        LEFT JOIN warehouse1 w1 ON g.id = w1.good_id
        LEFT JOIN warehouse2 w2 ON g.id = w2.good_id
        WHERE COALESCE(w1.good_count, 0) < 100
          AND COALESCE(w2.good_count, 0) > 0
        ORDER BY g.priority, g.name
    )
    LOOP
        RAISE NOTICE '% | % | % | %',
            rpad(rec.name, 40),
            lpad(rec.warehouse1_count::TEXT, 15),
            lpad(rec.warehouse2_count::TEXT, 15),
            lpad(rec.transfer_amount::TEXT, 10);
    END LOOP;
END;
$$;




DROP PROCEDURE IF EXISTS get_transfer_list_with_capacity(INT) CASCADE;

CREATE OR REPLACE PROCEDURE get_transfer_list_with_capacity(
    p_capacity INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_remaining_capacity INT := p_capacity;
    v_transfer_amount INT;
    rec RECORD;
BEGIN
    RAISE NOTICE 'ПЛАН ПЕРЕВОЗА (вместимость рейса: % единиц)', p_capacity;
    RAISE NOTICE 'Товар                                    | Приоритет  | На складе2 | К перевозу';
    
    FOR rec IN (
        SELECT 
            g.id,
            g.name,
            g.priority,
            COALESCE(w1.good_count, 0) AS warehouse1_count,
            COALESCE(w2.good_count, 0) AS warehouse2_count
        FROM goods g
        LEFT JOIN warehouse1 w1 ON g.id = w1.good_id
        LEFT JOIN warehouse2 w2 ON g.id = w2.good_id
        WHERE COALESCE(w2.good_count, 0) > 0
        ORDER BY g.priority, g.name
    )
    LOOP
        EXIT WHEN v_remaining_capacity <= 0;
        
        v_transfer_amount := LEAST(rec.warehouse2_count, v_remaining_capacity);
        
        IF v_transfer_amount > 0 THEN
            RAISE NOTICE '% | % | % | %',
                rpad(rec.name, 40),
                lpad(rec.priority::TEXT, 10),
                lpad(rec.warehouse2_count::TEXT, 10),
                lpad(v_transfer_amount::TEXT, 10);
            
            v_remaining_capacity := v_remaining_capacity - v_transfer_amount;
        END IF;
    END LOOP;
    
    RAISE NOTICE 'Использовано: % из % единиц', p_capacity - v_remaining_capacity, p_capacity;
END;
$$;



DROP PROCEDURE IF EXISTS compare_goods_demand(TEXT, TEXT) CASCADE;

CREATE OR REPLACE PROCEDURE compare_goods_demand(
    p_good1_name TEXT,
    p_good2_name TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_good1_id INT;
    v_good2_id INT;
    rec RECORD;
BEGIN
    SELECT id INTO v_good1_id FROM goods WHERE name = p_good1_name;
    SELECT id INTO v_good2_id FROM goods WHERE name = p_good2_name;
    
    IF v_good1_id IS NULL THEN
        RAISE EXCEPTION 'Товар "%" не найден', p_good1_name;
    END IF;
    
    IF v_good2_id IS NULL THEN
        RAISE EXCEPTION 'Товар "%" не найден', p_good2_name;
    END IF;
    
    RAISE NOTICE 'СРАВНЕНИЕ СПРОСА: "%" vs "%"', p_good1_name, p_good2_name;
    RAISE NOTICE 'Дата            | %                    | %', 
        rpad(p_good1_name, 20), rpad(p_good2_name, 20);
    
    FOR rec IN (
        SELECT 
            s1.create_date,
            s1.good_count AS good1_count,
            s2.good_count AS good2_count
        FROM sales s1
        JOIN sales s2 ON s1.create_date = s2.create_date
        WHERE s1.good_id = v_good1_id
          AND s2.good_id = v_good2_id
          AND s1.good_count > s2.good_count
        ORDER BY s1.create_date
    )
    LOOP
        RAISE NOTICE '% | % | %',
            rpad(rec.create_date::TEXT, 15),
            lpad(rec.good1_count::TEXT, 20),
            lpad(rec.good2_count::TEXT, 20);
    END LOOP;
END;
$$;




DROP PROCEDURE IF EXISTS get_max_demand_growth(DATE, DATE, OUT INT, OUT TEXT, OUT NUMERIC) CASCADE;

CREATE OR REPLACE PROCEDURE get_max_demand_growth(
    p_start_date DATE,
    p_end_date DATE,
    OUT p_good_id INT,
    OUT p_good_name TEXT,
    OUT p_growth_rate NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    WITH period_split AS (
        SELECT 
            good_id,
            create_date,
            good_count,
            CASE 
                WHEN create_date < p_start_date + (p_end_date - p_start_date) / 2 
                THEN 'first_half'
                ELSE 'second_half'
            END AS period_half
        FROM sales
        WHERE create_date BETWEEN p_start_date AND p_end_date
    ),
    demand_by_period AS (
        SELECT 
            good_id,
            SUM(CASE WHEN period_half = 'first_half' THEN good_count ELSE 0 END) AS first_half_demand,
            SUM(CASE WHEN period_half = 'second_half' THEN good_count ELSE 0 END) AS second_half_demand
        FROM period_split
        GROUP BY good_id
        HAVING SUM(CASE WHEN period_half = 'first_half' THEN good_count ELSE 0 END) > 0
    ),
    growth_calc AS (
        SELECT 
            good_id,
            ((second_half_demand::NUMERIC - first_half_demand) / first_half_demand * 100) AS growth_rate
        FROM demand_by_period
        ORDER BY growth_rate DESC
        LIMIT 1
    )
    SELECT 
        gc.good_id,
        g.name,
        gc.growth_rate
    INTO p_good_id, p_good_name, p_growth_rate
    FROM growth_calc gc
    JOIN goods g ON gc.good_id = g.id;
    
    IF p_good_id IS NULL THEN
        RAISE NOTICE 'Недостаточно данных для расчета прироста спроса за период % - %', 
            p_start_date, p_end_date;
    END IF;
END;
$$;



DROP PROCEDURE IF EXISTS get_min_sales_good(DATE, DATE, OUT INT, OUT TEXT, OUT BIGINT) CASCADE;

CREATE OR REPLACE PROCEDURE get_min_sales_good(
    p_start_date DATE,
    p_end_date DATE,
    OUT p_good_id INT,
    OUT p_good_name TEXT,
    OUT p_total_sales BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    SELECT 
        s.good_id,
        g.name,
        SUM(s.good_count)
    INTO p_good_id, p_good_name, p_total_sales
    FROM sales s
    JOIN goods g ON s.good_id = g.id
    WHERE s.create_date BETWEEN p_start_date AND p_end_date
    GROUP BY s.good_id, g.name
    ORDER BY SUM(s.good_count) ASC
    LIMIT 1;
    
    IF p_good_id IS NULL THEN
        RAISE NOTICE 'Нет продаж за период % - %', p_start_date, p_end_date;
    END IF;
END;
$$;





DROP TRIGGER IF EXISTS check_stock_before_sale ON sales CASCADE;
DROP FUNCTION IF EXISTS fn_check_stock_before_sale() CASCADE;

CREATE OR REPLACE FUNCTION fn_check_stock_before_sale()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_total_stock INT;
BEGIN
    SELECT 
        COALESCE(w1.good_count, 0) + COALESCE(w2.good_count, 0)
    INTO v_total_stock
    FROM goods g
    LEFT JOIN warehouse1 w1 ON g.id = w1.good_id
    LEFT JOIN warehouse2 w2 ON g.id = w2.good_id
    WHERE g.id = NEW.good_id;
    
    IF v_total_stock < NEW.good_count THEN
        RAISE EXCEPTION 'Недостаточно товара на складах. Требуется: %, Доступно: %', 
            NEW.good_count, v_total_stock;
    END IF;
    
    RETURN NEW;
END;
$$;

CREATE TRIGGER check_stock_before_sale
    BEFORE INSERT ON sales
    FOR EACH ROW
    EXECUTE FUNCTION fn_check_stock_before_sale();



DROP TRIGGER IF EXISTS check_sale_count_positive ON sales CASCADE;
DROP FUNCTION IF EXISTS fn_check_sale_count_positive() CASCADE;

CREATE OR REPLACE FUNCTION fn_check_sale_count_positive()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.good_count < 1 THEN
        RAISE EXCEPTION 'Количество товара в заявке должно быть не менее 1. Указано: %', 
            NEW.good_count;
    END IF;
    
    RETURN NEW;
END;
$$;

CREATE TRIGGER check_sale_count_positive
    BEFORE INSERT ON sales
    FOR EACH ROW
    EXECUTE FUNCTION fn_check_sale_count_positive();




DROP TRIGGER IF EXISTS prevent_warehouse2_decrease ON warehouse2 CASCADE;
DROP FUNCTION IF EXISTS fn_prevent_warehouse2_decrease() CASCADE;

CREATE OR REPLACE FUNCTION fn_prevent_warehouse2_decrease()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_warehouse1_count INT;
BEGIN
    IF NEW.good_count < OLD.good_count THEN
        SELECT good_count INTO v_warehouse1_count
        FROM warehouse1
        WHERE good_id = NEW.good_id;
        
        IF v_warehouse1_count > 0 THEN
            RAISE EXCEPTION 'Нельзя уменьшить количество товара "%" на складе2 (с % до %), пока он есть на складе1 (количество: %)',
                (SELECT name FROM goods WHERE id = NEW.good_id),
                OLD.good_count,
                NEW.good_count,
                v_warehouse1_count;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$;

CREATE TRIGGER prevent_warehouse2_decrease
    BEFORE UPDATE ON warehouse2
    FOR EACH ROW
    EXECUTE FUNCTION fn_prevent_warehouse2_decrease();




DROP TRIGGER IF EXISTS prevent_goods_delete_with_refs ON goods CASCADE;
DROP FUNCTION IF EXISTS fn_prevent_goods_delete_with_refs() CASCADE;

CREATE OR REPLACE FUNCTION fn_prevent_goods_delete_with_refs()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_warehouse1_exists BOOLEAN;
    v_warehouse2_exists BOOLEAN;
    v_sales_exists BOOLEAN;
BEGIN
    SELECT EXISTS(SELECT 1 FROM warehouse1 WHERE good_id = OLD.id) INTO v_warehouse1_exists;
    SELECT EXISTS(SELECT 1 FROM warehouse2 WHERE good_id = OLD.id) INTO v_warehouse2_exists;
    SELECT EXISTS(SELECT 1 FROM sales WHERE good_id = OLD.id) INTO v_sales_exists;
    
    IF v_warehouse1_exists OR v_warehouse2_exists OR v_sales_exists THEN
        RAISE EXCEPTION 'Нельзя удалить товар "%": существуют ссылки (Склад1: %, Склад2: %, Продажи: %)',
            OLD.name,
            v_warehouse1_exists,
            v_warehouse2_exists,
            v_sales_exists;
    END IF;
    
    RETURN OLD;
END;
$$;

CREATE TRIGGER prevent_goods_delete_with_refs
    BEFORE DELETE ON goods
    FOR EACH ROW
    EXECUTE FUNCTION fn_prevent_goods_delete_with_refs();



DROP PROCEDURE IF EXISTS forecast_demand(TEXT, DATE, DATE) CASCADE;

CREATE OR REPLACE PROCEDURE forecast_demand(
    p_good_name TEXT,
    p_start_date DATE,
    p_end_date DATE
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_good_id INT;
    v_max_point INT;
    v_point_count INT;
    v_forecast_value NUMERIC;
    v_last_day_demand NUMERIC;
    v_first_point_value NUMERIC;
    v_last_point_value NUMERIC;
    
    cur_average CURSOR FOR
        SELECT point_num, demand_value
        FROM temp_demand_points
        ORDER BY point_num;
    
    rec RECORD;
    prev_rec RECORD;
    is_first BOOLEAN;
    v_daily_growth NUMERIC;
    v_day_num INT;
    v_current_forecast NUMERIC;
BEGIN
    SELECT id INTO v_good_id FROM goods WHERE name = p_good_name;
    
    IF v_good_id IS NULL THEN
        RAISE EXCEPTION 'Товар "%" не найден', p_good_name;
    END IF;
    
    DROP TABLE IF EXISTS temp_demand_points;
    CREATE TEMP TABLE temp_demand_points (
        point_num INT PRIMARY KEY,
        demand_value NUMERIC
    );
    
    INSERT INTO temp_demand_points (point_num, demand_value)
    SELECT 
        ROW_NUMBER() OVER (ORDER BY create_date) AS point_num,
        SUM(good_count)::NUMERIC AS demand_value
    FROM sales
    WHERE good_id = v_good_id
      AND create_date BETWEEN p_start_date AND p_end_date
    GROUP BY create_date
    ORDER BY create_date;
    
    SELECT MAX(point_num), COUNT(*) INTO v_max_point, v_point_count 
    FROM temp_demand_points;
    
    IF v_point_count < 2 THEN
        RAISE NOTICE 'Недостаточно данных для прогноза (требуется минимум 2 точки, найдено: %)', 
            v_point_count;
        DROP TABLE temp_demand_points;
        RETURN;
    END IF;
    
    RAISE NOTICE 'ПРОГНОЗ СПРОСА НА 7 ДНЕЙ для товара "%"', p_good_name;
    RAISE NOTICE 'Период анализа: % - %', p_start_date, p_end_date;
    RAISE NOTICE 'Найдено точек данных: %', v_point_count;
    RAISE NOTICE '';
    
    WHILE v_point_count > 2 LOOP
        DROP TABLE IF EXISTS temp_averaged_points;
        CREATE TEMP TABLE temp_averaged_points (
            point_num INT,
            demand_value NUMERIC
        );
        
        is_first := TRUE;
        prev_rec := NULL;
        
        FOR rec IN cur_average LOOP
            IF is_first THEN
                prev_rec := rec;
                is_first := FALSE;
            ELSE
                INSERT INTO temp_averaged_points (point_num, demand_value)
                VALUES (prev_rec.point_num, (prev_rec.demand_value + rec.demand_value) / 2.0);
                
                prev_rec := rec;
            END IF;
        END LOOP;
        
        DROP TABLE temp_demand_points;
        ALTER TABLE temp_averaged_points RENAME TO temp_demand_points;
        
        SELECT COUNT(*) INTO v_point_count FROM temp_demand_points;
    END LOOP;
    
    SELECT demand_value INTO v_first_point_value 
    FROM temp_demand_points 
    ORDER BY point_num LIMIT 1;
    
    SELECT demand_value INTO v_last_point_value 
    FROM temp_demand_points 
    ORDER BY point_num DESC LIMIT 1;
    
    SELECT SUM(good_count)::NUMERIC INTO v_last_day_demand
    FROM sales
    WHERE good_id = v_good_id
      AND create_date = p_end_date
    GROUP BY create_date;
    
    IF v_last_day_demand IS NULL THEN
        v_last_day_demand := 0;
    END IF;
    
    v_daily_growth := v_last_point_value - v_first_point_value;
    v_current_forecast := v_last_day_demand;
    
    RAISE NOTICE 'Тренд изменения спроса: %', 
        CASE 
            WHEN v_daily_growth > 0 THEN 'Рост (+' || ROUND(v_daily_growth, 2) || ' ед/день)'
            WHEN v_daily_growth < 0 THEN 'Снижение (' || ROUND(v_daily_growth, 2) || ' ед/день)'
            ELSE 'Стабильный'
        END;
    RAISE NOTICE '';
    RAISE NOTICE 'ПРОГНОЗ НА 7 ДНЕЙ:';
    RAISE NOTICE 'День       | Прогноз';
    
    FOR v_day_num IN 1..7 LOOP
        v_current_forecast := v_current_forecast + v_daily_growth;
        
        IF v_current_forecast < 0 THEN
            v_current_forecast := 0;
        END IF;
        
        RAISE NOTICE 'День +%    | % единиц', 
            lpad(v_day_num::TEXT, 1), 
            ROUND(v_current_forecast, 1);
    END LOOP;
    
    DROP TABLE IF EXISTS temp_demand_points;
END;
$$;
