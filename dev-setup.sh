#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# ArchForge - Script Modular de Configuración de Entorno (dev-setup.sh)
# Soporta: --group [web|editors|services|full] y --wm [hyprland|i3]
# ==============================================================================

GROUP=""
WM=""
PKG_MANAGER=""
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

print_banner() {
    cat << 'EOF'
        /\
       /  \        _             _     ___
      / /\ \      | |           | |   |  _|
     / /  \ \   _| | __  _   | |_ | |_ _  _ _ _ _  _
    / /_\ \ / _` |/ _ \| | | | ' \|  / _ \| '_/ _` |/ _ \
   / /__\ \ (| | () | || | | | | || () | | | (| |  _/
  //        \\_,|\_/ \_,|| ||| \_/||  \_, |\__|
                                                       __/ |
        [ Wayland: Hyprland | X11: i3 | Web: Apache ]  |_/
EOF
}

usage() {
    local code="${1:-1}"
    echo "Uso: $0 [--group <web|editors|services|full>] [--wm <hyprland|i3>]"
    echo ""
    echo "  --group web       Apache, PHP, MariaDB, PostgreSQL, phpMyAdmin, Node.js, Composer y Hugo"
    echo "  --group editors   Vim, Neovim, Code - OSS, LazyGit, Lazydocker, Btop, Yazi y OpenCode"
    echo "  --group services  Git, OpenSSH, vsftpd y Docker"
    echo "  --group full      Todos los grupos anteriores"
    echo "  --wm <nombre>     Configura hyprland o i3"
    exit "$code"
}

detect_base() {
    if command -v pacman &>/dev/null; then
        PKG_MANAGER="pacman"
    elif command -v apt-get &>/dev/null; then
        PKG_MANAGER="apt"
    elif command -v dnf &>/dev/null; then
        PKG_MANAGER="dnf"
    else
        echo "[ERROR] No se detectó un gestor de paquetes compatible (pacman, apt, dnf)."
        exit 1
    fi
    echo "[INFO] Gestor de paquetes detectado: $PKG_MANAGER"
}

install_pkgs() {
    case "$PKG_MANAGER" in
        pacman)
            # -Syu evita actualizaciones parciales, no soportadas en Arch
            sudo pacman -Syu --noconfirm --needed "$@"
            ;;
        apt)
            sudo apt-get update && sudo apt-get install -y "$@"
            ;;
        dnf)
            echo "[ERROR] DNF se detecta, pero esta distribución solo soporta su base Arch (y APT parcialmente)."
            exit 1
            ;;
    esac
}

configure_web_arch() {
    echo "[INFO] Configurando Apache, PHP, phpMyAdmin, MariaDB y PostgreSQL..."

    local ext
    for ext in mysqli pdo_mysql pgsql pdo_pgsql curl gd; do
        sudo sed -i "s/^;extension=${ext}\$/extension=${ext}/" /etc/php/php.ini
    done

    local conf=/etc/httpd/conf/httpd.conf
    sudo sed -i 's|^LoadModule mpm_event_module|#LoadModule mpm_event_module|' "$conf"
    sudo sed -i 's|^#LoadModule mpm_prefork_module|LoadModule mpm_prefork_module|' "$conf"

    sudo tee /etc/httpd/conf/extra/phpmyadmin.conf > /dev/null << 'EOF'
Alias /phpmyadmin "/usr/share/webapps/phpMyAdmin"
<Directory "/usr/share/webapps/phpMyAdmin">
    DirectoryIndex index.php
    AllowOverride All
    Options FollowSymlinks
    Require all granted
</Directory>
EOF

    if ! grep -q "^# ArchForge PHP" "$conf"; then
        sudo tee -a "$conf" > /dev/null << 'EOF'

# ArchForge PHP & phpMyAdmin
LoadModule php_module modules/libphp.so
AddHandler php-script .php
Include conf/extra/php_module.conf
Include conf/extra/phpmyadmin.conf
EOF
    fi

    # Estos directorios solo los puede leer su dueño: hay que comprobar con sudo
    if ! sudo test -d /var/lib/mysql/mysql; then
        sudo mariadb-install-db --user=mysql --basedir=/usr --datadir=/var/lib/mysql
    fi

    if ! sudo test -f /var/lib/postgres/data/PG_VERSION; then
        sudo -u postgres initdb -D /var/lib/postgres/data
    fi

    sudo systemctl enable httpd mariadb postgresql
    sudo systemctl restart httpd mariadb postgresql
}

setup_web() {
    echo "=== Instalando Grupo: WEB ==="
    if [ "$PKG_MANAGER" = "pacman" ]; then
        install_pkgs apache php php-apache php-gd php-pgsql php-sqlite \
            mariadb postgresql phpmyadmin nodejs npm pnpm composer hugo
        configure_web_arch
    else
        install_pkgs apache2 php libapache2-mod-php php-mysql php-pgsql php-curl php-gd php-mbstring php-xml \
            mariadb-server postgresql phpmyadmin nodejs npm composer hugo
    fi
}

setup_editors() {
    echo "=== Instalando Grupo: EDITORS, TUI e IA ==="
    if [ "$PKG_MANAGER" = "pacman" ]; then
        install_pkgs vim neovim code lazygit lazydocker btop yazi curl unzip
        if ! command -v opencode &>/dev/null; then
            echo "[INFO] Instalando OpenCode CLI..."
            curl -fsSL https://opencode.ai/install | bash || echo "[AVISO] OpenCode no se instaló."
        fi
    else
        install_pkgs vim neovim btop curl unzip
    fi
}

setup_services() {
    echo "=== Instalando Grupo: SERVICES ==="
    if [ "$PKG_MANAGER" = "pacman" ]; then
        install_pkgs git neovim openssh vsftpd docker docker-compose
        sudo systemctl enable --now sshd vsftpd docker
    else
        install_pkgs git neovim openssh-server vsftpd docker.io
        sudo systemctl enable --now ssh vsftpd docker
    fi
    sudo usermod -aG docker "$USER"

    git config --global init.defaultBranch main
    git config --global core.editor nvim
}

copy_dotfile() {
    local src="$SCRIPT_DIR/$1" dest="$2"
    if [ -f "$src" ]; then
        mkdir -p "$(dirname "$dest")"
        if [ -f "$dest" ]; then
            cp "$dest" "$dest.bak"
        fi
        cp "$src" "$dest"
        echo "[INFO] Configuración copiada en $dest"
    else
        echo "[AVISO] Falta $src: el Window Manager queda sin personalizar."
    fi
}

setup_wm() {
    echo "=== Configurando Window Manager: $1 ==="
    case "$1" in
        hyprland)
            if [ "$PKG_MANAGER" = "pacman" ]; then
                install_pkgs hyprland waybar wofi kitty swaybg wl-clipboard \
                    xdg-desktop-portal-hyprland polkit-gnome ttf-jetbrains-mono-nerd
            fi
            copy_dotfile dotfiles/hyprland/hyprland.conf "$HOME/.config/hypr/hyprland.conf"
            ;;
        i3)
            if [ "$PKG_MANAGER" = "pacman" ]; then
                install_pkgs xorg-server xorg-xinit i3-wm i3status i3lock rofi \
                    kitty feh picom xclip polkit-gnome ttf-jetbrains-mono-nerd
            fi
            copy_dotfile dotfiles/i3/config "$HOME/.config/i3/config"
            ;;
    esac
}

if [ $# -eq 0 ]; then
    usage
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        --group|--wm)
            if [ $# -lt 2 ]; then
                echo "[ERROR] Falta el valor de $1"
                usage
            fi
            if [ "$1" = "--group" ]; then GROUP="$2"; else WM="$2"; fi
            shift 2
            ;;
        -h|--help)
            usage 0
            ;;
        *)
            echo "[ERROR] Argumento desconocido: $1"
            usage
            ;;
    esac
done

# Validar antes de instalar nada
case "$GROUP" in ""|web|editors|services|full) ;; *) echo "[ERROR] Grupo inválido: $GROUP"; usage ;; esac
case "$WM" in ""|hyprland|i3) ;; *) echo "[ERROR] WM inválido: $WM"; usage ;; esac

if [ "$EUID" -eq 0 ]; then
    echo "[ERROR] Ejecuta el script como usuario normal (él usa sudo cuando hace falta)."
    exit 1
fi

print_banner
detect_base

case "$GROUP" in
    web)      setup_web ;;
    editors)  setup_editors ;;
    services) setup_services ;;
    full)     setup_web; setup_editors; setup_services ;;
esac

if [ -n "$WM" ]; then
    setup_wm "$WM"
fi

echo "=== [OK] Proceso de ArchForge finalizado ==="
