# Quick Start Guide

## 🚀 Быстрый старт

### 1. Запуск системы

```bash
docker compose up -d
```

Подождите ~30 секунд для полной инициализации всех компонентов.

### 2. Проверка статуса

```bash
docker compose ps
```

Все контейнеры должны быть в статусе "running" (master - "healthy").

### 3. Проверка репликации

```bash
./test-replication.sh
```

### 4. Использование

#### Подключение для ЗАПИСИ (INSERT, UPDATE, DELETE):
```bash
# Через nginx на порт 81
PGPASSWORD=mypassword psql -h localhost -p 81 -U myuser -d mydb
```

#### Подключение для ЧТЕНИЯ (SELECT):
```bash
# Через nginx на порт 82 (автоматическая балансировка между репликами)
PGPASSWORD=mypassword psql -h localhost -p 82 -U myuser -d mydb
```

#### Прямое подключение к master (для отладки):
```bash
PGPASSWORD=mypassword psql -h localhost -p 5432 -U myuser -d mydb
```

## 📊 Архитектура

```
┌─────────────────┐
│     Client      │
└────────┬────────┘
         │
    ┌────▼────┐
    │  Nginx  │
    │ (81,82) │
    └─┬─────┬─┘
      │     │
Port 81│     │Port 82
(write)│     │(read + load balancing)
      │     │
    ┌─▼─┐ ┌─▼──────────┐
    │   │ │            │
┌───▼───┐ ├────┐  ┌────┤
│Master │ │Rep1│  │Rep2│
│(R/W)  │ │(RO)│  │(RO)│
└───────┘ └────┘  └────┘
    │       │       │
    └───────┴───────┘
     Streaming WAL
```

## 🔧 Управление

### Остановка
```bash
docker compose down
```

### Полная очистка (удаление всех данных)
```bash
docker compose down -v
```

### Просмотр логов
```bash
# Все сервисы
docker compose logs -f

# Только master
docker compose logs -f master

# Только реплики
docker compose logs -f repl1 repl2

# Только nginx
docker compose logs -f nginx
```

### Перезапуск одного сервиса
```bash
docker compose restart master
# или
docker compose restart repl1
# или
docker compose restart nginx
```

## 🔍 Диагностика

### Проверка статуса репликации
```bash
docker exec master psql -U myuser -d mydb -c "SELECT * FROM pg_stat_replication;"
```

### Проверка задержки репликации
```bash
docker exec master psql -U myuser -d mydb -c "
  SELECT 
    application_name,
    state,
    pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)) AS lag
  FROM pg_stat_replication;
"
```

### Проверка, что реплика в режиме read-only
```bash
docker exec repl1 psql -U myuser -d mydb -c "SELECT pg_is_in_recovery();"
# Должно вернуть: t (true)
```

## 📝 Примеры использования

### Создание таблицы и данных (через master)
```bash
docker exec -e PGPASSWORD=mypassword master psql -h nginx -p 81 -U myuser -d mydb << EOF
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

INSERT INTO users (name, email) VALUES 
    ('Alice', 'alice@example.com'),
    ('Bob', 'bob@example.com'),
    ('Charlie', 'charlie@example.com');
EOF
```

### Чтение данных (через реплики)
```bash
docker exec -e PGPASSWORD=mypassword master psql -h nginx -p 82 -U myuser -d mydb -c "SELECT * FROM users;"
```

### Проверка балансировки
```bash
# Запустите несколько раз и увидите разные IP (172.19.0.3 и 172.19.0.4)
for i in {1..10}; do
  docker exec -e PGPASSWORD=mypassword master psql -h nginx -p 82 -U myuser -d mydb -t -c "SELECT inet_server_addr();" 2>/dev/null
done
```

## ⚠️ Важные замечания

1. **Это конфигурация для development/testing!**
   - Используйте простые пароли только для тестирования
   - Для production добавьте SSL/TLS
   - Настройте firewall и ограничьте доступ

2. **Операции записи только через порт 81!**
   - Порт 82 ведет на реплики (read-only)
   - Попытка записи на реплику вернет ошибку

3. **Задержка репликации**
   - В нормальных условиях: < 1 секунда
   - При большой нагрузке может увеличиться
   - Проверяйте через `pg_stat_replication`

4. **Автоматическое восстановление**
   - При перезапуске master реплики автоматически переподключаются
   - При перезапуске реплик они автоматически синхронизируются

## 📚 Дополнительная информация

- Полная документация: `README.md`
- История изменений: `CHANGELOG.md`
- Тест репликации: `./test-replication.sh`

## 🆘 Troubleshooting

**Проблема: Контейнеры не запускаются**
```bash
# Проверьте логи
docker compose logs
# Пересоздайте с чистыми volumes
docker compose down -v && docker compose up -d
```

**Проблема: Репликация не работает**
```bash
# Проверьте статус на master
docker exec master psql -U myuser -d mydb -c "SELECT * FROM pg_stat_replication;"
# Проверьте логи реплик
docker compose logs repl1 repl2
```

**Проблема: Nginx не отвечает**
```bash
# Проверьте логи nginx
docker compose logs nginx
# Проверьте, что все контейнеры в одной сети
docker network inspect nginx_postgres_network
```

