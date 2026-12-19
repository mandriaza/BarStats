# BarStats: erros e lições

Formato: data, o que houve, causa, como evitar.

## 2026-12-19 — Janela abria gastando 12% de CPU parada
- **O que houve:** a Visão geral, com anéis e gráficos do Swift Charts, fazia ~60 despertares/s e 12% de CPU.
- **Causa:** animações implícitas (`.animation(value:)` nos anéis, animação ambiente nos gráficos) redesenhando em
  sequência a cada leitura de 2 s, com gradiente cônico.
- **Como evitar:** gráficos com `.transaction { $0.animation = nil }`, anéis sem animação; medir toda tela nova com
  `Tools/medir.sh` (`--window-back --window-panel <painel>`) e `sample` antes de dar por pronta.
- **Também:** sem Xcode, `@State` não compila (plugin SwiftUIMacros ausente): usar `Box<T>` + `@StateObject`
  (lição em `~/Claude/licoes/mac.md`).
