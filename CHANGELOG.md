# Changelog - Исправления конфигурации

## Дата: 2025-11-12

### Проблемы, которые были исправлены:

#### 1. ❌ Синтаксическая ошибка в nginx.conf
**Проблема:** 
```
nginx: [emerg] location "/" is outside location "/db_query" in /etc/nginx/nginx.conf:21
```

**Причина:** 
- Вложенный `location "/"` внутри `location "/db_query"` (недопустимо в nginx)
- Попытка использовать HTTP proxy для PostgreSQL (который использует бинарный протокол)

**Решение:**
- Полностью переписан `nginx.conf` для использования модуля `stream` вместо `http`
- Настроен TCP load balancing для PostgreSQL
- Порт 81: proxy к master (для записи)
- Порт 82: proxy к репликам (для чтения) с алгоритмом least_conn

#### 2. ❌ Репликация не работала
**Проблема:**
- Реплики запускались как обычные PostgreSQL серверы, а не как standby
- Не выполнялся pg_basebackup для создания реплик
- Отсутствовал файл standby.signal

**Причина:**
- Стандартный docker-entrypoint PostgreSQL инициализировал базу данных до выполнения скриптов инициализации
- Неправильная настройка volumes и entrypoint для реплик

**Решение:**
- Созданы кастомные entrypoint скрипты для реплик (`replica1/docker-entrypoint.sh`, `replica2/docker-entrypoint.sh`)
- Скрипты выполняют pg_basebackup от master перед запуском PostgreSQL
- Автоматическое создание replication slots (repl1_slot, repl2_slot)
- Настройка primary_conninfo и параметров hot standby

#### 3. ❌ Проблемы с pg_hba.conf
**Проблема:**
- Реплики не могли подключиться к master для репликации
- Ошибка: "no pg_hba.conf entry for replication connection"

**Решение:**
- Создан скрипт `master/initdb.d/00-setup-hba.sh` для настройки pg_hba.conf
- Добавлены правила для replication_user с доступом из любой сети
- Настроен доступ для всех пользователей через md5 аутентификацию

#### 4. ❌ Синтаксическая ошибка в init.sql
**Проблема:**
```
psql: ERROR: syntax error at or near "$"
```

**Решение:**
- Исправлен синтаксис DO блоков: `DO $` → `DO $$`
- Упрощен скрипт: используются POSTGRES_USER и POSTGRES_DB из docker-compose
- Скрипт теперь только создает пользователя репликации

#### 5. ✓ Улучшения в docker-compose.yml
**Изменения:**
- Добавлена dedicated network `postgres_network` для изоляции
- Использование named volumes вместо bind mounts для data директорий
- Улучшенные healthchecks для master
- Правильная настройка зависимостей между сервисами
- Nginx теперь экспонирует два порта: 81 (master) и 82 (replicas)

### Результаты тестирования:

✅ **Репликация работает идеально:**
- Обе реплики подключены к master в режиме streaming
- Задержка репликации: 0 bytes
- Реплики в режиме read-only (hot standby)
- Автоматическое восстановление после перезапуска

✅ **Nginx load balancing работает:**
- Порт 81 → master (для INSERT, UPDATE, DELETE)
- Порт 82 → реплики (для SELECT) с балансировкой least_conn
- Запросы распределяются между repl1 и repl2 равномерно

✅ **Архитектура:**
```
Client
   ↓
Nginx (ports 81, 82)
   ├─→ Port 81 → Master (write operations)
   └─→ Port 82 → Replicas (read operations, load balanced)
                  ├─→ repl1 (hot standby)
                  └─→ repl2 (hot standby)
```

### Новые файлы:

1. **nginx.conf** (переписан) - конфигурация stream load balancer
2. **replica1/docker-entrypoint.sh** - кастомный entrypoint для repl1
3. **replica2/docker-entrypoint.sh** - кастомный entrypoint для repl2
4. **master/initdb.d/00-setup-hba.sh** - настройка pg_hba.conf
5. **test-replication.sh** - скрипт для проверки репликации
6. **README.md** - полная документация
7. **CHANGELOG.md** - этот файл

### Команды для использования:

```bash
# Запуск
docker compose up -d

# Проверка статуса
docker compose ps

# Тестирование репликации
./test-replication.sh

# Подключение для записи (через nginx)
PGPASSWORD=mypassword psql -h localhost -p 81 -U myuser -d mydb

# Подключение для чтения (через nginx, с балансировкой)
PGPASSWORD=mypassword psql -h localhost -p 82 -U myuser -d mydb

# Просмотр логов
docker compose logs -f

# Остановка
docker compose down

# Полная очистка
docker compose down -v
```

### Технические детали:

**Master конфигурация (config/master.conf):**
- wal_level = replica
- max_wal_senders = 10
- wal_keep_size = 1GB
- synchronous_commit = off (асинхронная репликация для производительности)

**Replica конфигурация (автоматическая через pg_basebackup -R):**
- hot_standby = on
- hot_standby_feedback = on
- primary_conninfo с application_name (repl1/repl2)
- Автоматические replication slots

**Nginx stream:**
- upstream least_conn для балансировки
- proxy_connect_timeout 1s
- TCP прокси без SSL (для production добавить SSL)

### Безопасность:

⚠️ Текущая конфигурация для development/testing!

Для production необходимо:
1. Использовать SSL/TLS для всех подключений
2. Надежные пароли и secrets
3. Ограничить доступ через firewall
4. Настроить более строгие правила pg_hba.conf
5. Включить логирование и мониторинг
6. Рассмотреть synchronous_commit = on для критичных данных

