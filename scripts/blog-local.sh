#!/usr/bin/env bash
# Genera el blog con Hugo y lo publica en http://localhost/blog/
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

hugo --source "$ROOT/blog-hugo" --destination "$TMP" --baseURL "http://localhost/blog/"
sudo mkdir -p /srv/http/blog
sudo cp -r "$TMP"/. /srv/http/blog/
sudo chmod -R a+rX /srv/http/blog
echo "[OK] Blog disponible en http://localhost/blog/"
