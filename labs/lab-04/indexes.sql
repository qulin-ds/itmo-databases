-- Кандидаты для проверки на отдельной копии базы
CREATE INDEX idx_vedomosti_person_id
ON "Н_ВЕДОМОСТИ" USING btree ("ЧЛВК_ИД", "ИД");
CREATE INDEX idx_sessiya_person_id
ON "Н_СЕССИЯ" USING btree ("ЧЛВК_ИД", "ИД");
