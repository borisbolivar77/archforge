#!/usr/bin/env bash
# Prepara archiso-profile/i3 a partir del perfil releng copiado.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
P="$ROOT/archiso-profile/i3"
[ -f "$P/profiledef.sh" ] || { echo "[ERROR] Falta $P (copia antes el perfil releng)"; exit 1; }
command -v hugo >/dev/null || { echo "[ERROR] Falta hugo: sudo pacman -S hugo"; exit 1; }

# Identidad de la ISO
sed -i 's/^iso_name=.*/iso_name="archforge-i3"/; s/^iso_label=.*/iso_label="ARCHFORGE_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="ArchForge"/; s/^iso_application=.*/iso_application="ArchForge Live (i3)"/' "$P/profiledef.sh"

# Paquetes
sed -i '/^virtualbox-guest-utils-nox$/d' "$P/packages.x86_64"
for pkg in xorg-server xorg-xinit virtualbox-guest-utils \
           i3-wm i3status i3lock rofi kitty feh picom xclip polkit-gnome \
           ttf-jetbrains-mono-nerd vim neovim git btop lazygit lazydocker yazi opencode \
           apache php php-apache php-gd php-pgsql php-sqlite mariadb postgresql phpmyadmin \
           nodejs npm pnpm composer hugo docker docker-compose openssh vsftpd sudo; do
    grep -qx "$pkg" "$P/packages.x86_64" || echo "$pkg" >> "$P/packages.x86_64"
done

# Configuración de i3
mkdir -p "$P/airootfs/root/.config/i3"
cp "$ROOT/dotfiles/i3/config" "$P/airootfs/root/.config/i3/config"

# Arrancar i3 en tty1
if ! grep -q "ArchForge" "$P/airootfs/root/.zlogin"; then
cat >> "$P/airootfs/root/.zlogin" <<'EOT'

# ArchForge: arrancar i3 en la primera consola
if [[ -z "$DISPLAY" && "$(tty)" == /dev/tty1 ]]; then
    exec startx /usr/bin/i3
fi
EOT
fi

# Más espacio de escritura en RAM para las bases de datos de la Live
for f in "$P"/syslinux/*.cfg "$P"/grub/grub.cfg "$P"/efiboot/loader/entries/*.conf; do
    [ -f "$f" ] && ! grep -q cow_spacesize "$f" && sed -i 's/archisobasedir=%INSTALL_DIR%/archisobasedir=%INSTALL_DIR% cow_spacesize=1G/' "$f"
done

# Stack web: script de arranque y servicio
mkdir -p "$P/airootfs/usr/local/bin" "$P/airootfs/etc/systemd/system/multi-user.target.wants"
cp "$ROOT/scripts/archforge-firstboot.sh" "$P/airootfs/usr/local/bin/archforge-firstboot.sh"
cat > "$P/airootfs/etc/systemd/system/archforge-firstboot.service" <<'EOT'
[Unit]
Description=ArchForge: inicializar stack web
After=network.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/bin/archforge-firstboot.sh

[Install]
WantedBy=multi-user.target
EOT
ln -sf /etc/systemd/system/archforge-firstboot.service "$P/airootfs/etc/systemd/system/multi-user.target.wants/archforge-firstboot.service"
grep -q archforge-firstboot "$P/profiledef.sh" || \
    sed -i '/^file_permissions=(/a\  ["/usr/local/bin/archforge-firstboot.sh"]="0:0:755"' "$P/profiledef.sh"

# Blog local, generado con Hugo en la propia ISO
rm -rf "$P/airootfs/srv/http/blog"
mkdir -p "$P/airootfs/srv/http"
hugo --source "$ROOT/blog-hugo" --destination "$P/airootfs/srv/http/blog" --baseURL "http://localhost/blog/" --quiet

echo "[OK] Perfil i3 preparado en $P"
