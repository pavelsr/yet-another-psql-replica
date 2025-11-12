#!/bin/bash
set -e

echo "Запуск кастомного entrypoint для реплики repl1..."

# Проверяем, инициализирована ли реплика
if [ ! -s "$PGDATA/PG_VERSION" ]; then
    echo "База данных не инициализирована, запускаем pg_basebackup..."
    
    # Ожидаем доступности master
    until PGPASSWORD=$POSTGRES_PASSWORD pg_isready -h master -p 5432 -U $POSTGRES_USER; do
        echo "Ожидание доступности master..."
        sleep 2
    done
    
    echo "Master доступен, выполняем pg_basebackup..."
    
    # Выполняем базовый бэкап с master
    PGPASSWORD=replication_password pg_basebackup \
        -h master \
        -D "$PGDATA" \
        -U replication_user \
        -v \
        -P \
        -R \
        -X stream \
        -C -S repl1_slot
    
    echo "pg_basebackup завершен успешно"
    
    # Создаем конфигурацию для реплики
    cat >> "$PGDATA/postgresql.auto.conf" << EOF
hot_standby = on
hot_standby_feedback = on
max_standby_archive_delay = 30s
max_standby_streaming_delay = 30s
wal_receiver_status_interval = 10s
wal_receiver_timeout = 60s
wal_retrieve_retry_interval = 5s
primary_conninfo = 'host=master port=5432 user=replication_user password=replication_password application_name=repl1'
EOF
    
    echo "Реплика repl1 настроена"
else
    echo "База данных уже инициализирована"
fi

# Запускаем стандартный entrypoint PostgreSQL
exec docker-entrypoint.sh "$@"

