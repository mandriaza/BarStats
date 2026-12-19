#!/usr/bin/env bash
# Compila, instala em ~/Applications/BarStats.app e abre o app.
# Não ativa o início automático — isso é feito pelo menu do próprio app.
set -euo pipefail

cd "$(dirname "$0")"

./build.sh

pkill -x BarStats || true
# Espera a instância antiga sair; senão o `open` pode só reativar o processo que está morrendo.
for _ in $(seq 50); do pgrep -x BarStats >/dev/null || break; sleep 0.1; done

DEST="$HOME/Applications"
mkdir -p "$DEST"
rm -rf "$DEST/BarStats.app"
cp -R build/app.noindex/BarStats.app "$DEST/"

open "$DEST/BarStats.app"
echo "Instalado em $DEST/BarStats.app"
