# PostgreSQL Репликация с Nginx Load Balancer

Этот проект настраивает PostgreSQL репликацию с одним master и двумя replica серверами, используя nginx в качестве load balancer для распределения запросов.

## Архитектура

- **Master (master)**: Основной сервер PostgreSQL для операций записи
- **Replica 1 (repl1)**: Реплика для операций чтения
- **Replica 2 (repl2)**: Реплика для операций чтения
- **Nginx**: Load balancer для маршрутизации запросов

## Порты

- **5432**: Прямой доступ к master (для отладки)
- **81**: Nginx proxy к master (для операций записи)
- **82**: Nginx proxy к репликам (для операций чтения с балансировкой нагрузки)

## Быстрый старт

### 1. Запуск контейнеров

```bash
docker compose up -d
```

### 2. Проверка статуса

```bash
docker compose ps
```

Все контейнеры должны быть в статусе "healthy" или "running".

### 3. Проверка репликации

Используйте скрипт для автоматической проверки:

```bash
chmod +x test-replication.sh
./test-replication.sh
```

## Подключение к базе данных

### Для операций записи (через nginx на порт 81):

```bash
psql -h localhost -p 81 -U myuser -d mydb
# Пароль: mypassword
```

### Для операций чтения (через nginx на порт 82, балансировка на реплики):

```bash
psql -h localhost -p 82 -U myuser -d mydb
# Пароль: mypassword
```

### Прямое подключение к master (порт 5432):

```bash
psql -h localhost -p 5432 -U myuser -d mydb
# Пароль: mypassword
```

## Проверка репликации вручную

### 1. Проверить статус репликации на master:

```bash
docker exec master psql -U myuser -d mydb -c "SELECT * FROM pg_stat_replication;"
```

### 2. Создать тестовые данные на master:

```bash
docker exec master psql -U myuser -d mydb -c "CREATE TABLE test (id serial, data text);"
docker exec master psql -U myuser -d mydb -c "INSERT INTO test (data) VALUES ('test data');"
```

### 3. Проверить данные на реплике:

```bash
docker exec repl1 psql -U myuser -d mydb -c "SELECT * FROM test;"
```

### 4. Проверить, что реплика в режиме read-only:

```bash
docker exec repl1 psql -U myuser -d mydb -c "INSERT INTO test (data) VALUES ('should fail');"
# Должна быть ошибка: "cannot execute INSERT in a read-only transaction"
```

## Остановка и очистка

### Остановить контейнеры:

```bash
docker compose down
```

### Остановить и удалить все данные:

```bash
docker compose down -v
```

## Структура проекта

```
.
├── docker-compose.yml          # Конфигурация Docker Compose
├── nginx.conf                  # Конфигурация Nginx (stream mode)
├── config/
│   ├── master.conf            # Конфигурация master PostgreSQL
│   ├── replica.conf           # Конфигурация replica PostgreSQL
│   └── pg_hba.conf            # Правила аутентификации
├── master/
│   └── initdb.d/
│       └── init.sql           # Скрипт инициализации master
├── replica1/
│   └── init-replica.sh        # Скрипт инициализации реплики 1
├── replica2/
│   └── init-replica.sh        # Скрипт инициализации реплики 2
├── test-replication.sh        # Скрипт тестирования репликации
└── README.md                  # Эта документация
```

## Настройки репликации

### Master (master.conf):
- `wal_level = replica` - включает репликацию
- `max_wal_senders = 10` - максимум 10 реплик
- `wal_keep_size = 1GB` - сохраняет 1GB WAL логов
- `synchronous_commit = off` - асинхронная репликация для лучшей производительности

### Replica (настраиваются автоматически скриптами init-replica.sh):
- `hot_standby = on` - позволяет читать данные с реплик
- `primary_conninfo` - настройки подключения к master
- Автоматическое создание replication slot

## Мониторинг

### Проверка задержки репликации:

```bash
docker exec master psql -U myuser -d mydb -c "
  SELECT 
    application_name,
    state,
    pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)) AS lag
  FROM pg_stat_replication;
"
```

### Просмотр логов:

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

## Troubleshooting

### Проблема: Реплики не запускаются

Проверьте логи реплик:
```bash
docker compose logs repl1
```

Убедитесь, что master запущен и доступен:
```bash
docker exec master pg_isready -U myuser
```

### Проблема: Репликация не работает

1. Проверьте статус репликации:
```bash
docker exec master psql -U myuser -d mydb -c "SELECT * FROM pg_stat_replication;"
```

2. Проверьте пользователя репликации:
```bash
docker exec master psql -U myuser -d mydb -c "SELECT rolname, rolreplication FROM pg_roles WHERE rolname='replication_user';"
```

### Проблема: Nginx не может подключиться

Проверьте, что все контейнеры в одной сети:
```bash
docker network inspect nginx_postgres_network
```

## Безопасность

⚠️ **ВАЖНО**: Эта конфигурация использует простые пароли и предназначена для разработки/тестирования!

Для production:
1. Используйте надежные пароли
2. Настройте SSL/TLS
3. Ограничьте доступ через firewall
4. Используйте secrets для хранения паролей
5. Настройте pg_hba.conf с более строгими правилами

## Производительность

Nginx использует модуль `stream` для TCP load balancing с минимальными задержками.
Для операций чтения используется алгоритм `least_conn` для равномерного распределения нагрузки между репликами.

## Дополнительная информация

- [PostgreSQL Replication](https://www.postgresql.org/docs/current/high-availability.html)
- [Nginx Stream Module](https://nginx.org/en/docs/stream/ngx_stream_core_module.html)
- [pg_basebackup](https://www.postgresql.org/docs/current/app-pgbasebackup.html)

