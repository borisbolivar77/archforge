#!/usr/bin/env bash
# Genera la ISO de ArchForge. Uso: ./build.sh i3   |   ./build.sh hyprland
set -euo pipefail
VARIANT="${1:-i3}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="$ROOT/archiso-profile/$VARIANT"
WORK="$HOME/archforge-work/$VARIANT"   # /tmp es RAM en Arch: el trabajo va en disco
OUT="$HOME/archforge-out"

command -v mkarchiso >/dev/null || { echo "[ERROR] Instala archiso: sudo pacman -S archiso"; exit 1; }
"$ROOT/scripts/prepare-profile.sh" "$VARIANT"
sudo rm -rf "$WORK"
mkdir -p "$OUT" "$WORK"
sudo mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE"
echo "[OK] ISO en $OUT:"; ls -lh "$OUT"
