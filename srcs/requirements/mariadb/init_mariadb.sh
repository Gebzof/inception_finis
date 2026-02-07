#!/bin/bash

set -e

if [ -f /run/secrets/db_password ]; then
	DB_PASSWORD=$(cat /run/secrets/db_password | tr -d '\n\r')
fi
if [ -f /run/secrets/db_admin_password ]; then
	DB_ADMIN_PASSWORD=$(cat /run/secrets/db_admin_password | tr -d '\n\r')
fi

if [ -z "$DB_NAME" ] || [ -z "$DB_USER" ] || [ -z "$DB_PASSWORD" ] || [ -z "$DB_ADMIN_USER" ] || [ -z "$DB_ADMIN_PASSWORD" ]; then
    echo "Error: Required DB_NAME, DB_USER, DB_PASSWORD, DB_ADMIN_USER, DB_ADMIN_PASSWORD (env or secrets) are not set."
    exit 1
fi

echo "Initializing mariadb..."

if [ ! -d /var/lib/mysql/mysql ]; then
	echo "init bdd of mariadb"
	mysql_install_db --user=mysql --basedir=/usr --datadir=/var/lib/mysql
fi

echo "stating mariadb"
mysqld_safe --user=mysql --datadir=/var/lib/mysql --skip-networking & MYSQL_PID=$!

echo "waiting for mariadb to start"

until mysqladmin ping --silent 2>/dev/null; do
	echo "waiting"
	sleep 1
done

echo "mariadb is ready"

echo "Creating database and users"

mysql -u root -p"${DB_ADMIN_PASSWORD}"<<EOF
ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ADMIN_PASSWORD}';


CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'%';

CREATE USER IF NOT EXISTS '${DB_ADMIN_USER}'@'%' IDENTIFIED BY '${DB_ADMIN_PASSWORD}';
GRANT ALL PRIVILEGES ON *.* TO '${DB_ADMIN_USER}'@'%' WITH GRANT OPTION;

FLUSH PRIVILEGES;
EOF

echo "stop mariadb temporary"
mysqladmin -u root -p"${DB_ADMIN_PASSWORD}" shutdown

wait $MYSQL_PID 2>/dev/null || true
#hown -R mysql:mysql /var/lib/mysql

echo "MariaDB est configuré et prêt !"

exec mysqld --user=mysql
