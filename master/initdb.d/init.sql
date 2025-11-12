-- Создаем пользователя раньше БД (логичнее для OWNER)
DO $
BEGIN
IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'myuser') THEN
CREATE ROLE myuser WITH LOGIN PASSWORD 'mypassword';
END IF;
END;
$;

-- Создаем БД с явным указанием владельца
CREATE DATABASE mydb OWNER myuser;

-- Создаем пользователя репликации
DO $
BEGIN
IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'replication_user') THEN
CREATE ROLE replication_user WITH REPLICATION LOGIN PASSWORD 'replication_password';
END IF;
END;
$;

-- Даем права (если нужно)
GRANT ALL PRIVILEGES ON DATABASE mydb TO myuser;