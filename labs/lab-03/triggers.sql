CREATE OR REPLACE FUNCTION public.check_performer_instruments()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM 1
    FROM public."Музыкант"
    WHERE id = NEW."id_Музыкант"
    FOR UPDATE;

    IF NOT EXISTS (
        SELECT 1
        FROM public."Музыкант_Инструмент"
        WHERE "id_Музыкант" = NEW."id_Музыкант"
    ) THEN
        RAISE EXCEPTION
            'Нельзя назначить музыканта %: у него нет инструмента',
            NEW."id_Музыкант";
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER check_performer_instruments
BEFORE INSERT OR UPDATE
ON public."Выступление_Музыкант"
FOR EACH ROW
EXECUTE PROCEDURE public.check_performer_instruments();

-- 2. Проверка удаления или переназначения инструмента
-- Функция запрещает удалять или переназначать последний инструмент музыканта, участвующего в выступлении. Если при обновлении инструмент остаётся закреплённым за тем же музыкантом, операция разрешается.
CREATE OR REPLACE FUNCTION public.check_instrument_removal()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW."id_Музыкант" = OLD."id_Музыкант" THEN
            RETURN NEW;
        END IF;
    END IF;

    PERFORM 1
    FROM public."Музыкант"
    WHERE id = OLD."id_Музыкант"
    FOR UPDATE;

    IF EXISTS (
        SELECT 1
        FROM public."Выступление_Музыкант"
        WHERE "id_Музыкант" = OLD."id_Музыкант"
    )
    AND NOT EXISTS (
        SELECT 1
        FROM public."Музыкант_Инструмент"
        WHERE "id_Музыкант" = OLD."id_Музыкант"
          AND "id_Инструмент" <> OLD."id_Инструмент"
    ) THEN
        RAISE EXCEPTION
            'Нельзя забрать последний инструмент у музыканта %: он участвует в выступлении',
            OLD."id_Музыкант";
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER check_instrument_removal
BEFORE DELETE OR UPDATE
ON public."Музыкант_Инструмент"
FOR EACH ROW
EXECUTE PROCEDURE public.check_instrument_removal();
-- 3. Пересчёт совместимых типов танцев
-- Функция принимает идентификатор выступления, удаляет прежний результат подбора и формирует новый. Рекурсивный запрос получает жанр выступления и его родительские жанры. По найденным жанрам выбираются совместимые типы танцев.
CREATE OR REPLACE FUNCTION public.refresh_compatible_dances(
    performance_id INTEGER
)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM 1
    FROM public."Выступление"
    WHERE id = performance_id
    FOR UPDATE;

    DELETE FROM public."Совместимый_Танец"
    WHERE "id_Выступления" = performance_id;

    WITH RECURSIVE ancestors AS (
        SELECT ж.id, ж."id_Родителя"
        FROM public."Жанр" ж
        JOIN public."Выступление" в
            ON в."id_Жанра" = ж.id
        WHERE в.id = performance_id

        UNION

        SELECT ж.id, ж."id_Родителя"
        FROM public."Жанр" ж
        JOIN ancestors п
            ON ж.id = п."id_Родителя"
    )
    INSERT INTO public."Совместимый_Танец" (
        "id_Выступления",
        "id_Типа_Танца"
    )
    SELECT DISTINCT
        performance_id,
        с."id_Типа_Танца"
    FROM public."Совместимость_Типа_Жанра" с
    JOIN ancestors п
        ON п.id = с."id_Жанра";
END;
$$;
-- 4. Автоматический вызов пересчёта
-- Триггерная функция передаёт идентификатор новой строки выступления функции пересчёта. Триггер срабатывает после добавления выступления или изменения его жанра.
CREATE OR REPLACE FUNCTION public.update_compatible_dances()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM public.refresh_compatible_dances(NEW.id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER update_compatible_dances
AFTER INSERT OR UPDATE OF "id_Жанра"
ON public."Выступление"
FOR EACH ROW
EXECUTE PROCEDURE public.update_compatible_dances();
-- 5. Полный пересчёт совместимости
-- Функция последовательно обновляет результат подбора для всех выступлений. Она вызывается вручную после изменения правил совместимости или иерархии жанров.
CREATE OR REPLACE FUNCTION public.refresh_all_compatible_dances()
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    performance_id INTEGER;
BEGIN
    FOR performance_id IN
        SELECT id
        FROM public."Выступление"
        ORDER BY id
    LOOP
        PERFORM public.refresh_compatible_dances(performance_id);
    END LOOP;
END;
$$;
-- Вызов полного пересчёта:
SELECT public.refresh_all_compatible_dances();
