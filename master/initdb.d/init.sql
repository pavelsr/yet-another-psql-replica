-- Этот скрипт запускается после создания базы данных mydb (POSTGRES_DB)
-- Пользователь myuser уже создан через POSTGRES_USER

-- Создаем пользователя репликации
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'replication_user') THEN
    CREATE ROLE replication_user WITH REPLICATION LOGIN PASSWORD 'replication_password';
  END IF;
END
$$;

-- Даем права пользователю myuser на базу данных
GRANT ALL PRIVILEGES ON DATABASE mydb TO myuser;