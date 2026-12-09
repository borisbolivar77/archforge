#!/usr/bin/env bash
# ArchForge Live: inicializa el stack web en cada arranque de la Live.
set -u
LOG=/var/log/archforge-firstboot.log
exec >>"$LOG" 2>&1
echo "=== $(date) ==="

# PHP: extensiones
for ext in mysqli pdo_mysql pgsql pdo_pgsql curl gd; do
    sed -i "s/^;extension=${ext}\$/extension=${ext}/" /etc/php/php.ini
done

# Apache: prefork + PHP + phpMyAdmin
CONF=/etc/httpd/conf/httpd.conf
sed -i 's|^LoadModule mpm_event_module|#LoadModule mpm_event_module|; s|^#LoadModule mpm_prefork_module|LoadModule mpm_prefork_module|' "$CONF"
cat > /etc/httpd/conf/extra/phpmyadmin.conf <<'EOT'
Alias /phpmyadmin "/usr/share/webapps/phpMyAdmin"
<Directory "/usr/share/webapps/phpMyAdmin">
    DirectoryIndex index.php
    AllowOverride All
    Options FollowSymlinks
    Require all granted
</Directory>
EOT
if ! grep -q "^# ArchForge PHP" "$CONF"; then
cat >> "$CONF" <<'EOT'

# ArchForge PHP & phpMyAdmin
LoadModule php_module modules/libphp.so
AddHandler php-script .php
Include conf/extra/php_module.conf
Include conf/extra/phpmyadmin.conf
EOT
fi

# Bases de datos
[ -d /var/lib/mysql/mysql ] || mariadb-install-db --user=mysql --basedir=/usr --datadir=/var/lib/mysql
[ -f /var/lib/postgres/data/PG_VERSION ] || sudo -u postgres initdb -D /var/lib/postgres/data

systemctl start httpd mariadb postgresql sshd vsftpd docker

# Usuario de demostración (solo para la Live)
for i in 1 2 3 4 5 6 7 8 9 10; do mariadb -e "SELECT 1" >/dev/null 2>&1 && break; sleep 1; done
mariadb -e "CREATE USER IF NOT EXISTS 'archforge'@'localhost' IDENTIFIED BY 'archforge'; GRANT ALL PRIVILEGES ON *.* TO 'archforge'@'localhost' WITH GRANT OPTION; FLUSH PRIVILEGES;"
echo "=== listo ==="
