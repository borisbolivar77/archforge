# ArchForge

Distribución basada en Arch Linux con dos variantes: *i3 (X11)* y *Hyprland (Wayland)*. Incluye modo Live, instalador y scripts de construcción.

Documentación completa de diseño: [README.pdf](README.pdf) y [diseno.pdf](diseno.pdf).

## ISO Hyprland (Wayland)

Variante con *Hyprland* y *foot* como terminal por defecto.

### Compilar

bash
./build.sh hyprland


Tarda de 20 a 40 minutos. La ISO queda en ~/archforge-out/.

### Probar en VirtualBox

- RAM: 4096 MB, 2 CPU, disco de 30 GB
- Pantalla: VMSVGA, 128 MB de vídeo, aceleración 3D activada

Al arrancar el Live, Hyprland inicia automáticamente.

### Instalar

bash
sudo archforge-install.sh


Pide el disco (con doble confirmación), nombre del equipo, usuario y contraseña. Al reiniciar, el sistema instalado entra a Hyprland.

## ISO i3 (X11)

bash
./build.sh i3


Incluye Live, instalador y persistencia.
