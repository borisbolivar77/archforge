# fix for screen readers
if grep -Fqa 'accessibility=' /proc/cmdline &> /dev/null; then
    setopt SINGLE_LINE_ZLE
fi

~/.automated_script.sh

# ArchForge: arrancar el entorno gráfico en la primera consola
if [[ -z "$DISPLAY" && "$(tty)" == /dev/tty1 ]]; then
    exec Hyprland --i-am-really-stupid
fi
