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
# Em Mac com bateria e sensores, as linhas aparecem; em Mac sem eles, somem (não é falha).
if grep -q 'Bateria:' <<<"$PT"; then check "$PT" 'saúde [0-9]+%' "PT: saúde da bateria"; fi
if grep -q 'Temperatura:' <<<"$PT"; then check "$PT" 'Temperatura: chip [0-9]+ °C \(máx\. [0-9]+ °C\)' "PT: temperatura do chip"; fi
[ "$FAIL" = 0 ] && echo "TUDO OK" || { echo "HÁ FALHAS"; exit 1; }
