-- Additive and retry-safe after an interrupted DDL migration (MySQL/MariaDB).
SET @planivro_name_exists = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = 'display_name');
SET @planivro_name_ddl = IF(@planivro_name_exists = 0, 'ALTER TABLE users ADD COLUMN display_name VARCHAR(60) NULL', 'DO 0');
PREPARE planivro_name_statement FROM @planivro_name_ddl;
EXECUTE planivro_name_statement;
DEALLOCATE PREPARE planivro_name_statement;
