#!/usr/bin/env bash
# Mede o consumo de CPU e memória do BarStats (build/app.noindex/BarStats.app) em várias configurações.
# As opções vão pela linha de comando, então as preferências guardadas não mudam. Durante a
# medição aparece um segundo BarStats na barra de menus.
# Uso: Tools/medir.sh [segundos por cenário, padrão 30]
set -euo pipefail

cd "$(dirname "$0")/.."

DUR="${1:-30}"
BIN="build/app.noindex/BarStats.app/Contents/MacOS/BarStats"
CPUT="build/cput"
[ -x "$BIN" ] || ./build.sh >/dev/null
swiftc -O Tools/cput.swift -o "$CPUT"

CHILD=""
trap '[ -n "$CHILD" ] && kill "$CHILD" 2>/dev/null' EXIT

rodar() {
    local nome=$1
    shift
    "$BIN" "$@" >/dev/null 2>&1 &
    CHILD=$!
    sleep 6 # deixa o app abrir e assentar
    echo "$nome | $("$CPUT" "$CHILD" "$DUR")"
    kill "$CHILD" 2>/dev/null
    wait "$CHILD" 2>/dev/null || true
    CHILD=""
    sleep 1
}

rodar "texto, sem animar, 10 s     " -estilo text -animarNumeros NO -intervalo 10
rodar "texto, sem animar, 2 s      " -estilo text -animarNumeros NO
rodar "medidor, sem animações, 2 s " -estilo gauge -animarPonteiro NO -animarNumeros NO
rodar "texto, animando números, 2 s" -estilo text -animarNumeros YES
rodar "medidor, só números, 2 s    " -estilo gauge -animarPonteiro NO -animarNumeros YES
rodar "medidor, só ponteiro, 2 s   " -estilo gauge -animarPonteiro YES -animarNumeros NO
rodar "medidor, tudo animado, 2 s  " -estilo gauge -animarPonteiro YES -animarNumeros YES
rodar "medidor, tudo animado, 1 s  " -estilo gauge -animarPonteiro YES -animarNumeros YES -intervalo 1

# Janela (fase J): aberta atrás das outras (nada aparece na frente nem rouba o foco). Janela coberta pode
# desenhar menos que uma visível; a conferência com a janela à vista é roteiro do dono (docs/roadmap.md).
rodar "janela fechada (padrão)     " -estilo text
rodar "janela aberta, Visão geral  " -estilo text --window-back
