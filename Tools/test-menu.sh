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
check "$EN" 'Top Apps by Network' "EN: lista de rede"
check "$PT" 'Chip quente' "PT: alerta de temperatura"
check "$EN" 'Hot Chip' "EN: alerta de temperatura"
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
if actions "$EN" "Quit" "Force Quit…" "Show in Finder" "Open Activity Monitor"; then
    echo "ok: EN: submenu das linhas com as 4 ações"; else echo "FALHOU: EN: submenu das linhas com as 4 ações"; FAIL=1; fi
absent "$EN" 'Forçar|Mostrar no Finder|Abrir o Monitor' "EN: ações sem texto em português"
absent "$PT" 'Force [qQ]uit|Show in Finder|Open Activity' "PT: ações sem texto em inglês"
# Em Mac com bateria e sensores, as linhas aparecem; em Mac sem eles, somem (não é falha).
if grep -q 'Bateria:' <<<"$PT"; then check "$PT" 'saúde [0-9]+%' "PT: saúde da bateria"; fi
if grep -q 'Temperatura:' <<<"$PT"; then check "$PT" 'Temperatura: chip [0-9]+ °C \(máx\. [0-9]+ °C\)' "PT: temperatura do chip"; fi
check "$PT" '^ +Núcleos: E [0-9 ]+ +· +P [0-9 ]+$' "PT: carga por núcleo (E e P)"
if grep -q 'IP local:' <<<"$PT"; then check "$PT" 'IP local: [0-9a-f.:]+ \(' "PT: IP local"; check "$EN" 'Local IP: ' "EN: Local IP"; absent "$EN" 'IP local' "EN: sem IP local em português"; fi
# Histórico (dados sintéticos só em memória): resumos e títulos dos gráficos, nos dois idiomas.
check "$PT" '^  Histórico$' "PT: item Histórico"
check "$PT" 'Últimas 24 horas' "PT: título do resumo"
check "$PT" 'A CPU ficou acima de 80% de ' "PT: resumo de CPU alta"
check "$PT" 'principalmente por causa de Safari' "PT: resumo cita o app"
check "$PT" '\[chart\] CPU  [0-9]+% \(máx\. [0-9]+%\)' "PT: gráfico de CPU"
check "$PT" '\[chart\] Memória  [0-9]+,[0-9] GB \(máx\.' "PT: gráfico de memória"
check "$PT" '\[chart\] Rede \(download\)' "PT: gráfico de rede"
check "$PT" '\[chart\] Disco \(escrita\)' "PT: gráfico de disco"
check "$PT" '\[chart\] Temperatura do chip  [0-9]+ °C \(máx\. 84 °C\)' "PT: gráfico de temperatura"
check "$PT" 'Guardar histórico' "PT: configuração Guardar histórico"
check "$PT" 'Apagar histórico…' "PT: item Apagar histórico"
check "$EN" '^  History$' "EN: item History"
check "$EN" 'Last 24 Hours' "EN: título do resumo"
check "$EN" 'CPU stayed above 80% from ' "EN: resumo de CPU alta"
check "$EN" 'mostly because of Safari' "EN: resumo cita o app"
check "$EN" '\[chart\] CPU  [0-9]+% \(max [0-9]+%\)' "EN: gráfico de CPU"
check "$EN" '\[chart\] Memory  [0-9]+\.[0-9] GB \(max' "EN: gráfico de memória"
check "$EN" '\[chart\] Network \(download\)' "EN: gráfico de rede"
check "$EN" '\[chart\] Disk \(write\)' "EN: gráfico de disco"
check "$EN" '\[chart\] Chip temperature  [0-9]+ °C \(max 84 °C\)' "EN: gráfico de temperatura"
check "$EN" 'Keep History' "EN: Keep history"
check "$EN" 'Clear History…' "EN: Clear history"
absent "$EN" 'Histórico|Últimas 24|Apagar histórico|Guardar histórico|Rede \(|Memória  ' "EN: histórico sem texto em português"
absent "$PT" 'Last 24 [hH]ours|Keep [hH]istory|Clear [hH]istory|Chip temperature|Network \(|Disk \(write' "PT: histórico sem texto em inglês"
# O arquivo real do histórico não pode ser criado nem alterado pelo modo de teste.
REAL="$HOME/Library/Application Support/BarStats/history.json"
BEFORE=$(stat -f '%m %z' "$REAL" 2>/dev/null || echo ausente)
"$BIN" --dump-menu >/dev/null 2>&1; "$BIN" --test-rows >/dev/null 2>&1
AFTER=$(stat -f '%m %z' "$REAL" 2>/dev/null || echo ausente)
[ "$BEFORE" = "$AFTER" ] && echo "ok: testes não tocam history.json ($AFTER)" || { echo "FALHOU: history.json mudou"; FAIL=1; }
# Normalização e desenho do gráfico (PNG fora da tela, apagado ao final).
Tools/test-chart.sh "$(mktemp -d)" | grep -v '^  →' | sed 's/^/chart: /' | tee /dev/stderr | grep -q FALHOU && FAIL=1 || true
JSON=$("$BIN" --json 2>&1) && python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert len(d["cores"])>0 and "version" in d' <<<"$JSON" && echo "ok: --json válido" || { echo "FALHOU: --json"; FAIL=1; }
# A lista reordena a cada 2 s com o menu aberto: a ação tem de seguir o app que estava na linha ao abrir.
ROWS=$("$BIN" --test-rows 2>&1) || { echo "$ROWS"; FAIL=1; }
echo "$ROWS" | sed 's/^/rows: /'
[ "$FAIL" = 0 ] && echo "TUDO OK" || { echo "HÁ FALHAS"; exit 1; }
