#!/usr/bin/env bash
# Teste sem tela do gráfico do histórico (normalização + PNG fora da tela). Uso: Tools/test-chart.sh [pasta-PNG]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(mktemp -d)
swiftc -parse-as-library -swift-version 6 -target "$(uname -m)-apple-macosx14.0" -framework AppKit -framework IOKit \
    Sources/History.swift Sources/HistoryChart.swift Sources/Metrics.swift Sources/Localization.swift \
    Tools/test-chart.swift -o "$OUT/test-chart" 2>&1 | grep -v "^$" || true
"$OUT/test-chart" "${1:-$OUT}"; rc=$?
rm -rf "$OUT"/test-chart
exit $rc
