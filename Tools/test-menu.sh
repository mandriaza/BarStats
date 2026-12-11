#!/usr/bin/env bash
# Testa o conteúdo do menu sem abrir nada na tela: roda o app em modo --dump-menu nos dois idiomas
# e confere as linhas principais, as traduções e os alertas. Precisa de build/BarStats.app (./build.sh).
# Não mexe no app instalado, no teclado nem na carga do Mac.
set -euo pipefail
cd "$(dirname "$0")/.."

BIN="build/BarStats.app/Contents/MacOS/BarStats"
[ -x "$BIN" ] || ./build.sh >/dev/null
Tools/check-strings.py >/dev/null

PT=$("$BIN" --dump-menu -AppleLanguages "(pt-BR)" -AppleLocale pt_BR 2>&1)
EN=$("$BIN" --dump-menu -AppleLanguages "(en)" -AppleLocale en_US 2>&1)
FAIL=0
check() { # check "<texto>" "<regex>" "<descrição>"
    if grep -Eq "$2" <<<"$1"; then echo "ok: $3"; else echo "FALHOU: $3"; FAIL=1; fi
}
absent() {
    if grep -Eq "$2" <<<"$1"; then echo "FALHOU: $3"; grep -E "$2" <<<"$1" | head -3; FAIL=1; else echo "ok: $3"; fi
}

for LANG_NAME in PT EN; do
    TEXT=${!LANG_NAME}
    check "$TEXT" '^barra: CPU .* GPU .* PRES' "$LANG_NAME: barra com CPU, GPU e pressão"
    check "$TEXT" '(CPU: [0-9]+%)' "$LANG_NAME: linha de CPU"
    check "$TEXT" '↓ [^ ]+ [KMG]?B/s' "$LANG_NAME: velocidades no formato esperado"
done
check "$PT" 'Memória: [0-9]+,[0-9] GB de' "PT: memória com vírgula decimal"
check "$EN" 'Memory: [0-9]+\.[0-9] GB of' "EN: memória com ponto decimal"
check "$PT" 'Apps que mais usam rede' "PT: lista de rede"
check "$EN" 'Top apps by network' "EN: lista de rede"
check "$PT" 'Chip quente' "PT: alerta de temperatura"
check "$EN" 'Hot chip' "EN: alerta de temperatura"
check "$EN" 'PRESS' "EN: rótulo PRESS"
absent "$EN" 'Mostrar|Apps que|Configurações|Alertas|Pressão|Bateria|Disco|Sair|Desligado|ciclos' "EN: nenhum texto em português"
absent "$PT" 'Show |Top apps|Settings|Quit|Battery:|Pressure' "PT: nenhum texto em inglês"
# Cada linha de app tem o submenu com as 4 ações (Finder/Dock/BarStats e processos soltos só têm a do
# Monitor de Atividade). A lista de memória sempre tem apps .app, então pelo menos uma linha completa.
actions() { # actions "<texto>" "<Sair>" "<Forçar>" "<Finder>" "<Monitor>"
    awk -v a="$2" -v b="$3" -v c="$4" -v d="$5" '
        { t=$0; sub(/^ +/, "", t) }
        t==a {s=1; next}
        s==1 && t==b {s=2; next}
        s==2 && t==c {s=3; next}
        s==3 && t==d {n++}
        {s=0}
        END {exit n>0 ? 0 : 1}' <<<"$1"
}
if actions "$PT" "Sair" "Forçar encerramento…" "Mostrar no Finder" "Abrir o Monitor de Atividade"; then
    echo "ok: PT: submenu das linhas com as 4 ações"; else echo "FALHOU: PT: submenu das linhas com as 4 ações"; FAIL=1; fi
if actions "$EN" "Quit" "Force quit…" "Show in Finder" "Open Activity Monitor"; then
    echo "ok: EN: submenu das linhas com as 4 ações"; else echo "FALHOU: EN: submenu das linhas com as 4 ações"; FAIL=1; fi
absent "$EN" 'Forçar|Mostrar no Finder|Abrir o Monitor' "EN: ações sem texto em português"
absent "$PT" 'Force quit|Show in Finder|Open Activity' "PT: ações sem texto em inglês"
# Em Mac com bateria e sensores, as linhas aparecem; em Mac sem eles, somem (não é falha).
if grep -q 'Bateria:' <<<"$PT"; then check "$PT" 'saúde [0-9]+%' "PT: saúde da bateria"; fi
if grep -q 'Temperatura:' <<<"$PT"; then check "$PT" 'Temperatura: chip [0-9]+ °C \(máx\. [0-9]+ °C\)' "PT: temperatura do chip"; fi
check "$PT" '^ +E [0-9 ]+ +· +P [0-9 ]+$' "PT: carga por núcleo (E e P)"
if grep -q 'IP local:' <<<"$PT"; then check "$PT" 'IP local: [0-9a-f.:]+ \(' "PT: IP local"; check "$EN" 'Local IP: ' "EN: Local IP"; absent "$EN" 'IP local' "EN: sem IP local em português"; fi
JSON=$("$BIN" --json 2>&1) && python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert len(d["cores"])>0 and "version" in d' <<<"$JSON" && echo "ok: --json válido" || { echo "FALHOU: --json"; FAIL=1; }
# A lista reordena a cada 2 s com o menu aberto: a ação tem de seguir o app que estava na linha ao abrir.
ROWS=$("$BIN" --test-rows 2>&1) || { echo "$ROWS"; FAIL=1; }
echo "$ROWS" | sed 's/^/rows: /'
[ "$FAIL" = 0 ] && echo "TUDO OK" || { echo "HÁ FALHAS"; exit 1; }
