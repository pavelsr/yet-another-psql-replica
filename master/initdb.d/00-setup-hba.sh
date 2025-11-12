#!/bin/bash
set -e

echo "Настройка pg_hba.conf для репликации..."

# Добавляем правила для репликации в pg_hba.conf
cat >> /var/lib/postgresql/data/pg_hba.conf << EOF

# Репликация
host    replication     replication_user     0.0.0.0/0     md5
host    replication     replication_user     ::/0          md5

# Доступ для всех пользователей из сети
host    all             all                  0.0.0.0/0     md5
host    all             all                  ::/0          md5
EOF

echo "pg_hba.conf настроен успешно"

