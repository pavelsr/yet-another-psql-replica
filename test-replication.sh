#!/bin/bash

echo "======================================"
echo "Проверка репликации PostgreSQL"
echo "======================================"

# Проверяем статус репликации на master
echo -e "\n1. Статус репликации на master:"
docker exec master psql -U myuser -d mydb -c "SELECT application_name, state, sync_state, sync_priority FROM pg_stat_replication;"

# Создаем тестовую таблицу и вставляем данные на master
echo -e "\n2. Создаем тестовую таблицу на master:"
docker exec master psql -U myuser -d mydb -c "DROP TABLE IF EXISTS replication_test;"
docker exec master psql -U myuser -d mydb -c "CREATE TABLE replication_test (id serial PRIMARY KEY, data text, created_at timestamp DEFAULT now());"
docker exec master psql -U myuser -d mydb -c "INSERT INTO replication_test (data) VALUES ('test data 1'), ('test data 2'), ('test data 3');"

# Даем время на репликацию
echo -e "\nОжидание репликации... (2 секунды)"
sleep 2

# Проверяем данные на master
echo -e "\n3. Данные на master:"
docker exec master psql -U myuser -d mydb -c "SELECT * FROM replication_test;"

# Проверяем данные на repl1
echo -e "\n4. Данные на repl1:"
docker exec repl1 psql -U myuser -d mydb -c "SELECT * FROM replication_test;"

# Проверяем данные на repl2
echo -e "\n5. Данные на repl2:"
docker exec repl2 psql -U myuser -d mydb -c "SELECT * FROM replication_test;"

# Проверяем, что реплики в режиме read-only
echo -e "\n6. Проверка режима read-only на repl1 (должна быть ошибка):"
docker exec repl1 psql -U myuser -d mydb -c "INSERT INTO replication_test (data) VALUES ('should fail');" 2>&1 | grep -q "read-only" && echo "✓ Реплика в режиме read-only" || echo "✗ Реплика не в режиме read-only!"

# Проверяем задержку репликации
echo -e "\n7. Задержка репликации:"
docker exec master psql -U myuser -d mydb -c "SELECT application_name, pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)) AS lag FROM pg_stat_replication;"

# Тестируем подключение через nginx
echo -e "\n8. Тестирование подключения через nginx:"
echo "   - Порт 81 (master - для записи):"
docker exec -e PGPASSWORD=mypassword master psql -h nginx -p 81 -U myuser -d mydb -c "SELECT 'Connected to master via nginx' as status;" 2>&1 | grep -q "Connected" && echo "     ✓ Подключение к master успешно" || echo "     ✗ Ошибка подключения к master"

echo "   - Порт 82 (replicas - для чтения):"
docker exec -e PGPASSWORD=mypassword master psql -h nginx -p 82 -U myuser -d mydb -c "SELECT 'Connected to replica via nginx' as status;" 2>&1 | grep -q "Connected" && echo "     ✓ Подключение к реплике успешно" || echo "     ✗ Ошибка подключения к реплике"

# Тестируем балансировку нагрузки
echo -e "\n9. Тестирование балансировки нагрузки на репликах (5 запросов):"
for i in {1..5}; do
  docker exec -e PGPASSWORD=mypassword master psql -h nginx -p 82 -U myuser -d mydb -t -c "SELECT inet_server_addr();" 2>/dev/null || echo "Error"
done

echo -e "\n======================================"
echo "Проверка завершена!"
echo "======================================"

