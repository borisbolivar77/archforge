#!/usr/bin/env bash
# Genera la ISO de ArchForge. Uso: ./build.sh i3
set -euo pipefail
VARIANT="${1:-i3}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="$ROOT/archiso-profile/$VARIANT"
# /tmp es RAM en Arch: el directorio de trabajo va en disco
WORK="$HOME/archforge-work/$VARIANT"
OUT="$HOME/archforge-out"

[ -d "$PROFILE" ] || { echo "[ERROR] No existe $PROFILE"; exit 1; }
command -v mkarchiso >/dev/null || { echo "[ERROR] Instala archiso: sudo pacman -S archiso"; exit 1; }

"$ROOT/scripts/prepare-profile.sh"
sudo rm -rf "$WORK"
mkdir -p "$OUT" "$WORK"
sudo mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE"
echo "[OK] ISO en $OUT:"
ls -lh "$OUT"
