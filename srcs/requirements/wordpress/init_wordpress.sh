#!/bin/bash

set -e

if echo "${WP_ADMIN_USER:-}" | grep -qiE 'admin|administrator'; then
	echo "Error: WP_ADMIN_USER must not contain 'admin' or 'administrator'. Use e.g. superuser or manager."
	exit 1
fi

if [ -f /run/secrets/wp_admin_password ]; then
    WP_ADMIN_PASSWORD=$(cat /run/secrets/wp_admin_password | tr -d '\n\r')
fi
if [ -f /run/secrets/db_password ]; then
    DB_PASSWORD=$(cat /run/secrets/db_password | tr -d '\n\r')
fi

if [ ! -f /var/www/html/index.php ]; then
	echo "Copying WordPress files to volume..."
	cp -a /usr/src/wordpress/. /var/www/html/
fi

echo "Downloading wordpress"

echo "waiting for mariadb"
#je ping mariadb silencieusement voir si c'est bon 
until mysqladmin ping -h "${DB_HOST:-mariadb}" -P 3306 --silent 2>/dev/null; do
	echo "mariadb is not ready yet"
	sleep 1
done

echo "mariadb is ready"
sleep 2

# Toujours régénérer wp-config.php pour utiliser le mot de passe correct (secrets lus avec tr -d)
echo "configuring wordpress.."
rm -f /var/www/html/wp-config.php
wp core config \
	--path=/var/www/html \
	--dbname="${DB_NAME:-wordpress}" \
	--dbuser="${DB_USER:-wordpress}" \
	--dbpass="${DB_PASSWORD:-wordpress}" \
	--dbhost="${DB_HOST:-mariadb}" \
	--allow-root \
	--skip-check || true

if ! wp core is-installed -path=/var/www/html --allow-root 2>/dev/null; then
	echo "installing wordpress"
	wp core install \
	--url="${WP_URL:-https://localhost}"\
	--title="${WP_TITLE:-WordPress inception}"\
	--admin_user="${WP_ADMIN_USER}"\
	--admin_password="${WP_ADMIN_PASSWORD}"\
	--admin_email="${WP_ADMIN_EMAIL:-admin@example.com}"\
	--path=/var/www/html\
	--allow-root
	echo "wordpress is installed"
else
	echo "WordPress already installed, updating password..."
    wp user update "${WP_ADMIN_USER}" --user_pass="${WP_ADMIN_PASSWORD}" --path=/var/www/html --allow-root
fi

if [ -n "${WP_ADMIN_USER:-}" ] && [ -n "${WP_ADMIN_PASSWORD:-}" ]; then
	wp user update "${WP_ADMIN_USER}" --user_pass="${WP_ADMIN_PASSWORD}" --path=/var/www/html --allow-root 2>/dev/null || true
fi

chown -R www-data:www-data /var/www/html

mkdir -p /run/php

echo "wordpress is ready"

exec php-fpm8.2 -F