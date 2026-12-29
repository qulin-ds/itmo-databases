\encoding UTF8
BEGIN TRANSACTION READ ONLY;

\echo === Задание 1 ===
-- Задание 1
SELECT т.ИД, в.ИД
FROM Н_ТИПЫ_ВЕДОМОСТЕЙ AS т
LEFT JOIN Н_ВЕДОМОСТИ AS в ON в.ТВ_ИД = т.ИД
WHERE т.ИД < 3
  AND в.ЧЛВК_ИД = 163249;

\echo === Задание 2 ===
-- Задание 2
SELECT л.ИД, в.ЧЛВК_ИД, с.ИД
FROM Н_ЛЮДИ AS л
RIGHT JOIN Н_ВЕДОМОСТИ AS в ON в.ЧЛВК_ИД = л.ИД
RIGHT JOIN Н_СЕССИЯ AS с ON с.ЧЛВК_ИД = в.ЧЛВК_ИД
WHERE л.ИМЯ < 'Николай'
  AND в.ИД < 1250981
  AND с.ЧЛВК_ИД = 151200;

\echo === Задание 3 ===
-- Задание 3
SELECT COUNT(*)
FROM Н_ЛЮДИ AS л
WHERE BTRIM(л.ОТЧЕСТВО) = '.'
  AND EXISTS (
      SELECT 1
      FROM Н_УЧЕНИКИ AS у
      JOIN Н_ПЛАНЫ AS п ON п.ИД = у.ПЛАН_ИД
      WHERE у.ЧЛВК_ИД = л.ИД
        AND п.ОТД_ИД = 703
  );

\echo === Задание 4 ===
-- Задание 4
SELECT гп.ПЛАН_ИД
FROM Н_ГРУППЫ_ПЛАНОВ AS гп
WHERE гп.ПЛАН_ИД IN (
    SELECT п.ИД
    FROM Н_ПЛАНЫ AS п
    JOIN Н_ФОРМЫ_ОБУЧЕНИЯ AS ф ON ф.ИД = п.ФО_ИД
    WHERE ф.НАИМЕНОВАНИЕ = 'Заочная'
)
GROUP BY гп.ПЛАН_ИД
HAVING COUNT(DISTINCT гп.ГРУППА) > 2;

\echo === Задание 5 ===
-- Задание 5
SELECT л.ИД AS "Номер",
       CONCAT_WS(' ', л.ФАМИЛИЯ, л.ИМЯ,
                 л.ОТЧЕСТВО) AS "ФИО",
       AVG(в.ОЦЕНКА::integer) AS "Ср_оценка"
FROM Н_ЛЮДИ AS л
JOIN Н_ВЕДОМОСТИ AS в ON в.ЧЛВК_ИД = л.ИД
WHERE в.ОЦЕНКА IN ('2', '3', '4', '5')
  AND EXISTS (
      SELECT 1
      FROM Н_УЧЕНИКИ AS у
      WHERE у.ЧЛВК_ИД = л.ИД AND у.ГРУППА = '4100'
  )
GROUP BY л.ИД, л.ФАМИЛИЯ, л.ИМЯ, л.ОТЧЕСТВО
HAVING AVG(в.ОЦЕНКА::integer) = (
    SELECT MAX(в2.ОЦЕНКА::integer)
    FROM Н_ВЕДОМОСТИ AS в2
    WHERE в2.ОЦЕНКА IN ('2', '3', '4', '5')
      AND EXISTS (
          SELECT 1
          FROM Н_УЧЕНИКИ AS у2
          WHERE у2.ЧЛВК_ИД = в2.ЧЛВК_ИД
            AND у2.ГРУППА = '1101'
      )
);

\echo === Задание 6 ===
-- Задание 6
SELECT у.ГРУППА AS "Группа", у.ИД AS "Номер",
       л.ФАМИЛИЯ, л.ИМЯ, л.ОТЧЕСТВО,
       у.П_ПРКОК_ИД AS "Пункт приказа", у.СОСТОЯНИЕ
FROM Н_УЧЕНИКИ AS у
JOIN Н_ЛЮДИ AS л ON л.ИД = у.ЧЛВК_ИД
WHERE у.НАЧАЛО >= TIMESTAMP '2012-09-01 00:00:00'
  AND у.НАЧАЛО <  TIMESTAMP '2012-09-02 00:00:00'
  AND у.ПЛАН_ИД IN (
      SELECT п.ИД
      FROM Н_ПЛАНЫ AS п
      JOIN Н_ФОРМЫ_ОБУЧЕНИЯ AS ф
        ON ф.ИД = п.ФО_ИД
      JOIN Н_НАПРАВЛЕНИЯ_СПЕЦИАЛ AS нс
        ON нс.ИД = п.НАПС_ИД
      JOIN Н_НАПР_СПЕЦ AS н ON н.ИД = нс.НС_ИД
      WHERE п.КУРС = 1
        AND ф.НАИМЕНОВАНИЕ IN ('Очная', 'Заочная')
        AND н.НАИМЕНОВАНИЕ = 'Программная инженерия'
  );

\echo === Задание 7 ===
-- Задание 7
SELECT л.ИД, л.ФАМИЛИЯ, л.ИМЯ, л.ОТЧЕСТВО
FROM Н_ЛЮДИ AS л
WHERE NOT EXISTS (
    SELECT 1
    FROM Н_УЧЕНИКИ AS у
    JOIN Н_ПЛАНЫ AS п ON п.ИД = у.ПЛАН_ИД
    WHERE у.ЧЛВК_ИД = л.ИД
      AND п.ОТД_ИД = 703
)
ORDER BY л.ИД;

COMMIT;
