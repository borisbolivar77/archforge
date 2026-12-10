#!/usr/bin/env bash
# ArchForge: instalador semigráfico (se ejecuta desde la Live).
set -euo pipefail

[ "$EUID" -eq 0 ] || { echo "Ejecuta como root (en la Live ya lo eres)."; exit 1; }
WM="$(cat /etc/archforge-wm 2>/dev/null || echo i3)"
echo "=== Instalador de ArchForge ($WM) ==="
ping -c1 -W3 archlinux.org >/dev/null 2>&1 || { echo "[ERROR] Sin internet: el instalador descarga los paquetes."; exit 1; }

lsblk -dpno NAME,SIZE,MODEL | grep -v -E 'loop|sr0'
read -rp "Disco donde instalar (ej. /dev/sda): " DISK
[ -b "$DISK" ] || { echo "[ERROR] $DISK no existe."; exit 1; }
read -rp "Escribe el nombre del disco otra vez para CONFIRMAR que se BORRARÁ todo: " CONF
[ "$CONF" = "$DISK" ] || { echo "Cancelado."; exit 1; }
read -rp "Nombre del equipo [archforge]: " HOSTN; HOSTN="${HOSTN:-archforge}"
read -rp "Nombre de usuario: " USERN
[[ "$USERN" =~ ^[a-z_][a-z0-9_-]*$ ]] || { echo "[ERROR] Usuario inválido."; exit 1; }
read -rsp "Contraseña: " PASS; echo
read -rsp "Repite la contraseña: " PASS2; echo
[ -n "$PASS" ] && [ "$PASS" = "$PASS2" ] || { echo "[ERROR] Las contraseñas no coinciden."; exit 1; }

# Particiones
PART_PREFIX="$DISK"; [[ "$DISK" =~ [0-9]$ ]] && PART_PREFIX="${DISK}p"
umount -R /mnt 2>/dev/null || true
if [ -d /sys/firmware/efi ]; then
    UEFI=1
    parted -s "$DISK" mklabel gpt mkpart ESP fat32 1MiB 513MiB set 1 esp on mkpart root ext4 513MiB 100%
    BOOT="${PART_PREFIX}1"; ROOT="${PART_PREFIX}2"
else
    UEFI=0
    parted -s "$DISK" mklabel gpt mkpart bios 1MiB 3MiB set 1 bios_grub on mkpart root ext4 3MiB 100%
    ROOT="${PART_PREFIX}2"
fi
partprobe "$DISK"; sleep 2
mkfs.ext4 -F "$ROOT"
mount "$ROOT" /mnt
if [ "$UEFI" = 1 ]; then mkfs.fat -F32 "$BOOT"; mkdir -p /mnt/boot; mount "$BOOT" /mnt/boot; fi

# Sistema base y paquetes
COMMON="base linux linux-firmware grub sudo networkmanager vim neovim git btop lazygit lazydocker yazi opencode \
 apache php php-apache php-gd php-pgsql php-sqlite mariadb postgresql phpmyadmin nodejs npm pnpm composer hugo \
 docker docker-compose openssh vsftpd virtualbox-guest-utils polkit-gnome ttf-jetbrains-mono-nerd kitty"
if [ "$WM" = "hyprland" ]; then
    WMPKGS="hyprland waybar wofi swaybg wl-clipboard xdg-desktop-portal-hyprland xorg-xwayland foot"
else
    WMPKGS="xorg-server xorg-xinit i3-wm i3status i3lock rofi feh picom xclip"
fi
[ "$UEFI" = 1 ] && WMPKGS="$WMPKGS efibootmgr"
# shellcheck disable=SC2086
pacstrap -K /mnt $COMMON $WMPKGS
genfstab -U /mnt >> /mnt/etc/fstab

# Configuración
echo "$HOSTN" > /mnt/etc/hostname
ln -sf /usr/share/zoneinfo/America/La_Paz /mnt/etc/localtime
sed -i 's/^#\(en_US.UTF-8\)/\1/; s/^#\(es_BO.UTF-8\)/\1/' /mnt/etc/locale.gen
echo "LANG=es_BO.UTF-8" > /mnt/etc/locale.conf
echo "KEYMAP=la-latin1" > /mnt/etc/vconsole.conf
arch-chroot /mnt locale-gen
arch-chroot /mnt useradd -m -G wheel,docker -s /bin/bash "$USERN"
printf '%s:%s\n' "$USERN" "$PASS" | arch-chroot /mnt chpasswd
echo '%wheel ALL=(ALL:ALL) ALL' > /mnt/etc/sudoers.d/10-wheel; chmod 440 /mnt/etc/sudoers.d/10-wheel

# Cargador de arranque
if [ "$UEFI" = 1 ]; then
    arch-chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=ArchForge --removable
else
    arch-chroot /mnt grub-install --target=i386-pc "$DISK"
fi
arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg

# Stack web: servicio de arranque, blog y entorno gráfico
mkdir -p /mnt/usr/local/bin /mnt/srv/http
cp /usr/local/bin/archforge-firstboot.sh /mnt/usr/local/bin/
cp /etc/systemd/system/archforge-firstboot.service /mnt/etc/systemd/system/
[ -d /srv/http/blog ] && cp -a /srv/http/blog /mnt/srv/http/
H="/mnt/home/$USERN"
if [ "$WM" = "hyprland" ]; then
    mkdir -p "$H/.config/hypr"; cp /root/.config/hypr/hyprland.lua "$H/.config/hypr/"
    LAUNCH='command -v start-hyprland >/dev/null && exec start-hyprland; exec Hyprland'
else
    mkdir -p "$H/.config/i3"; cp /root/.config/i3/config "$H/.config/i3/"
    LAUNCH='exec startx /usr/bin/i3'
fi
cat >> "$H/.bash_profile" <<EOT
if [[ -z "\$DISPLAY" && "\$(tty)" == /dev/tty1 ]]; then
    $LAUNCH
fi
EOT
arch-chroot /mnt chown -R "$USERN:$USERN" "/home/$USERN"
arch-chroot /mnt systemctl enable NetworkManager archforge-firstboot vboxservice sshd vsftpd docker

umount -R /mnt
echo "=== Instalación terminada. Retira la ISO y ejecuta: reboot ==="
