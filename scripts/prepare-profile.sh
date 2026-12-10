#!/usr/bin/env bash
# Prepara archiso-profile/<i3|hyprland> a partir del perfil releng.
set -euo pipefail
WM="${1:-i3}"
case "$WM" in i3|hyprland) ;; *) echo "[ERROR] Variante inválida: $WM"; exit 1 ;; esac
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
P="$ROOT/archiso-profile/$WM"
command -v hugo >/dev/null || { echo "[ERROR] Falta hugo: sudo pacman -S hugo"; exit 1; }
[ -f "$P/profiledef.sh" ] || { mkdir -p "$ROOT/archiso-profile"; cp -r /usr/share/archiso/configs/releng "$P"; }

sed -i "s/^iso_name=.*/iso_name=\"archforge-$WM\"/; s/^iso_label=.*/iso_label=\"ARCHFORGE_\$(date +%Y%m)\"/; s/^iso_publisher=.*/iso_publisher=\"ArchForge\"/; s/^iso_application=.*/iso_application=\"ArchForge Live ($WM)\"/" "$P/profiledef.sh"

sed -i '/^virtualbox-guest-utils-nox$/d' "$P/packages.x86_64"
if [ "$WM" = "hyprland" ]; then
    WMPKGS="hyprland waybar wofi swaybg wl-clipboard xdg-desktop-portal-hyprland xorg-xwayland foot"
else
    WMPKGS="xorg-server xorg-xinit i3-wm i3status i3lock rofi feh picom xclip"
fi
for pkg in $WMPKGS virtualbox-guest-utils kitty polkit-gnome ttf-jetbrains-mono-nerd \
           vim neovim git btop lazygit lazydocker yazi opencode \
           apache php php-apache php-gd php-pgsql php-sqlite mariadb postgresql phpmyadmin \
           nodejs npm pnpm composer hugo docker docker-compose openssh vsftpd sudo; do
    grep -qx "$pkg" "$P/packages.x86_64" || echo "$pkg" >> "$P/packages.x86_64"
done

# Configuración del WM y arranque automático en tty1
mkdir -p "$P/airootfs/root"
if [ "$WM" = "hyprland" ]; then
    mkdir -p "$P/airootfs/root/.config/hypr"
    cp "$ROOT/dotfiles/hyprland/hyprland.lua" "$P/airootfs/root/.config/hypr/hyprland.lua"
    LAUNCH='command -v start-hyprland >/dev/null && exec start-hyprland; exec Hyprland'
else
    mkdir -p "$P/airootfs/root/.config/i3"
    cp "$ROOT/dotfiles/i3/config" "$P/airootfs/root/.config/i3/config"
    LAUNCH='exec startx /usr/bin/i3'
fi
if ! grep -q "ArchForge" "$P/airootfs/root/.zlogin"; then
cat >> "$P/airootfs/root/.zlogin" <<EOT

# ArchForge: arrancar el entorno gráfico en la primera consola
if [[ -z "\$DISPLAY" && "\$(tty)" == /dev/tty1 ]]; then
    $LAUNCH
fi
EOT
fi

# Más memoria de escritura para las bases de datos de la Live
for f in "$P"/syslinux/*.cfg "$P"/grub/grub.cfg "$P"/efiboot/loader/entries/*.conf; do
    [ -f "$f" ] && ! grep -q cow_spacesize "$f" && sed -i 's/archisobasedir=%INSTALL_DIR%/archisobasedir=%INSTALL_DIR% cow_spacesize=1G/' "$f"
done

# Scripts, servicio y marca de variante
mkdir -p "$P/airootfs/usr/local/bin" "$P/airootfs/etc/systemd/system/multi-user.target.wants"
cp "$ROOT/scripts/archforge-firstboot.sh" "$ROOT/scripts/archforge-install.sh" "$P/airootfs/usr/local/bin/"
echo "$WM" > "$P/airootfs/etc/archforge-wm"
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
for s in archforge-firstboot archforge-install; do
    grep -q "$s.sh" "$P/profiledef.sh" || sed -i "/^file_permissions=(/a\\  [\"/usr/local/bin/$s.sh\"]=\"0:0:755\"" "$P/profiledef.sh"
done

# Blog local generado con Hugo
rm -rf "$P/airootfs/srv/http/blog"; mkdir -p "$P/airootfs/srv/http"
hugo --source "$ROOT/blog-hugo" --destination "$P/airootfs/srv/http/blog" --baseURL "http://localhost/blog/" --quiet
echo "[OK] Perfil $WM preparado en $P"
