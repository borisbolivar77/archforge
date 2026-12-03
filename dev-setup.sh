#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# ArchForge - Script Modular de Configuración de Entorno (dev-setup.sh)
# Soporta: --group [web|editors|services|full] y --wm [hyprland|i3]
# ==============================================================================

GROUP=""
WM=""
PKG_MANAGER=""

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
    echo "Uso: $0 [--group <web|editors|services|full>] [--wm <hyprland|i3>]"
    echo ""
    echo "Opciones:"
    echo "  --group web       Instala Apache, PHP 8.x, MariaDB, PostgreSQL, phpMyAdmin, Node.js, Composer y Hugo"
    echo "  --group editors   Instala Vim, Neovim, VSCodium, herramientas TUI (LazyGit, Btop, Yazi, Lazydocker) y OpenCode"
    echo "  --group services  Instala y configura Git, OpenSSH, servidor FTP (vsftpd) y Docker"
    echo "  --group full      Instala todos los grupos anteriores"
    echo "  --wm <nombre>     Configura el Window Manager seleccionado (hyprland o i3)"
    exit 1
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
            sudo pacman -Sy --noconfirm --needed "$@"
            ;;
        apt)
            sudo apt-get update && sudo apt-get install -y "$@"
            ;;
        dnf)
            sudo dnf install -y "$@"
            ;;
    esac
}

configure_web_arch() {
    echo "[INFO] Configurando Apache, PHP 8.x, phpMyAdmin, MariaDB y PostgreSQL..."

    if [ -f /etc/php/php.ini ]; then
        sudo sed -i 's/^;extension=mysqli/extension=mysqli/' /etc/php/php.ini
        sudo sed -i 's/^;extension=pdo_mysql/extension=pdo_mysql/' /etc/php/php.ini
        sudo sed -i 's/^;extension=pgsql/extension=pgsql/' /etc/php/php.ini
        sudo sed -i 's/^;extension=pdo_pgsql/extension=pdo_pgsql/' /etc/php/php.ini
        sudo sed -i 's/^;extension=curl/extension=curl/' /etc/php/php.ini
        sudo sed -i 's/^;extension=gd/extension=gd/' /etc/php/php.ini
        sudo sed -i 's/^;extension=mbstring/extension=mbstring/' /etc/php/php.ini
    fi

    if [ -f /etc/httpd/conf/httpd.conf ]; then
        sudo sed -i 's|^LoadModule mpm_event_module|#LoadModule mpm_event_module|' /etc/httpd/conf/httpd.conf
        sudo sed -i 's|^#LoadModule mpm_prefork_module|LoadModule mpm_prefork_module|' /etc/httpd/conf/httpd.conf

        if ! grep -q "php_module" /etc/httpd/conf/httpd.conf; then
            cat << 'EOF' | sudo tee -a /etc/httpd/conf/httpd.conf > /dev/null

# ArchForge PHP & phpMyAdmin
LoadModule php_module modules/libphp.so
AddHandler php-script .php
Include conf/extra/php_module.conf
Include conf/extra/phpmyadmin.conf
EOF
        fi
    fi

    cat << 'EOF' | sudo tee /etc/httpd/conf/extra/phpmyadmin.conf > /dev/null
Alias /phpmyadmin "/usr/share/webapps/phpMyAdmin"
<Directory "/usr/share/webapps/phpMyAdmin">
    DirectoryIndex index.php
    AllowOverride All
    Options FollowSymlinks
    Require all granted
</Directory>
EOF

    if [ ! -d /var/lib/mysql/mysql ]; then
        sudo mariadb-install-db --user=mysql --basedir=/usr --datadir=/var/lib/mysql
    fi

    if [ ! -d /var/lib/postgres/data/base ]; then
        sudo -u postgres initdb -D /var/lib/postgres/data
    fi

    sudo systemctl enable --now httpd mariadb postgresql
}

setup_web() {
    echo "=== Instalando Grupo: WEB (Apache, PHP, MariaDB, PostgreSQL, Hugo) ==="
    if [ "$PKG_MANAGER" = "pacman" ]; then
        install_pkgs apache php php-apache php-gd php-pgsql php-sqlite \
            mariadb postgresql phpmyadmin nodejs npm pnpm composer hugo
        configure_web_arch
    else
        echo "[AVISO] Modo de compatibilidad para $PKG_MANAGER: instalando equivalentes..."
        install_pkgs apache2 php libapache2-mod-php php-mysql php-pgsql php-curl php-gd php-mbstring php-xml \
            mariadb-server postgresql phpmyadmin nodejs npm composer hugo
    fi
}

setup_editors() {
    echo "=== Instalando Grupo: EDITORS, TUI e IA ==="
    if [ "$PKG_MANAGER" = "pacman" ]; then
        install_pkgs vim neovim code lazygit btop yazi lazydocker curl unzip
        if ! command -v opencode &>/dev/null; then
            echo "[INFO] Instalando OpenCode CLI..."
            curl -fsSL https://opencode.ai/install | bash || echo "[AVISO] Verifica instalación manual de OpenCode si no hay red."
        fi
    else
        install_pkgs vim neovim btop curl unzip
    fi
}

setup_services() {
    echo "=== Instalando Grupo: SERVICES (Git, OpenSSH, FTP, Docker) ==="
    if [ "$PKG_MANAGER" = "pacman" ]; then
        install_pkgs git openssh vsftpd docker docker-compose
        sudo systemctl enable --now sshd vsftpd docker
        sudo usermod -aG docker "$USER" || true
    else
        install_pkgs git openssh-server vsftpd docker.io
        sudo systemctl enable --now ssh vsftpd docker
    fi

    git config --global init.defaultBranch main
    git config --global core.editor nvim
}

setup_wm() {
    local target_wm="$1"
    echo "=== Configurando Window Manager: $target_wm ==="
    case "$target_wm" in
        hyprland)
            if [ "$PKG_MANAGER" = "pacman" ]; then
                install_pkgs hyprland waybar wofi kitty swaybg wl-clipboard \
                    xdg-desktop-portal-hyprland polkit-gnome ttf-jetbrains-mono-nerd
            fi
            mkdir -p ~/.config/hypr ~/.config/waybar
            echo "[INFO] Hyprland listo. Recuerda enlazar dotfiles/hyprland/hyprland.conf -> ~/.config/hypr/hyprland.conf"
            ;;
        i3)
            if [ "$PKG_MANAGER" = "pacman" ]; then
                install_pkgs xorg-server xorg-xinit i3-wm i3status i3lock rofi \
                    kitty feh picom xclip polkit-gnome ttf-jetbrains-mono-nerd
            fi
            mkdir -p ~/.config/i3
            echo "[INFO] i3 listo. Recuerda enlazar dotfiles/i3/config -> ~/.config/i3/config"
            ;;
        *)
            echo "[ERROR] Window Manager no soportado: '$target_wm'. Usa 'hyprland' o 'i3'."
            exit 1
            ;;
    esac
}

if [ $# -eq 0 ]; then
    usage
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        --group)
            GROUP="${2:-}"
            shift 2
            ;;
        --wm)
            WM="${2:-}"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "[ERROR] Argumento desconocido: $1"
            usage
            ;;
    esac
done

print_banner
detect_base

if [ -n "$GROUP" ]; then
    case "$GROUP" in
        web)      setup_web ;;
        editors)  setup_editors ;;
        services) setup_services ;;
        full)
            setup_web
            setup_editors
            setup_services
            ;;
        *)
            echo "[ERROR] Grupo inválido: '$GROUP'. Opciones: web, editors, services, full."
            exit 1
            ;;
    esac
fi

if [ -n "$WM" ]; then
    setup_wm "$WM"
fi

echo "=== [OK] Proceso de ArchForge finalizado correctamente ==="
