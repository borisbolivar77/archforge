#!/usr/bin/env bash
# Prepara archiso-profile/i3 a partir del perfil releng copiado.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
P="$ROOT/archiso-profile/i3"
[ -f "$P/profiledef.sh" ] || { echo "[ERROR] Falta $P (copia antes el perfil releng)"; exit 1; }

# Identidad de la ISO
sed -i 's/^iso_name=.*/iso_name="archforge-i3"/; s/^iso_label=.*/iso_label="ARCHFORGE_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="ArchForge"/; s/^iso_application=.*/iso_application="ArchForge Live (i3)"/' "$P/profiledef.sh"

# Paquetes: quitar la variante sin interfaz de las guest utils y añadir los nuestros
sed -i '/^virtualbox-guest-utils-nox$/d' "$P/packages.x86_64"
for pkg in xorg-server xorg-xinit virtualbox-guest-utils \
           i3-wm i3status i3lock rofi kitty feh picom xclip polkit-gnome \
           ttf-jetbrains-mono-nerd vim neovim git btop lazygit yazi opencode; do
    grep -qx "$pkg" "$P/packages.x86_64" || echo "$pkg" >> "$P/packages.x86_64"
done

# Configuración de i3 para el usuario de la Live (root con autologin en releng)
mkdir -p "$P/airootfs/root/.config/i3"
cp "$ROOT/dotfiles/i3/config" "$P/airootfs/root/.config/i3/config"

# Arrancar i3 automáticamente en tty1
if ! grep -q "ArchForge" "$P/airootfs/root/.zlogin"; then
cat >> "$P/airootfs/root/.zlogin" <<'EOT'

# ArchForge: arrancar i3 en la primera consola
if [[ -z "$DISPLAY" && "$(tty)" == /dev/tty1 ]]; then
    exec startx /usr/bin/i3
fi
EOT
fi
echo "[OK] Perfil i3 preparado en $P"
