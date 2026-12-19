# Decisões do dono

- **2026-12-19 — App com janela, não só barra.** O BarStats também tem interface própria em janela, para quem
  quiser abrir, tão bonita quanto a do FileDiet: painéis, muitos detalhes, régua CleanMyMac/iStat Menus. A barra
  continua sendo o modo principal e leve; a janela é opcional. Plano na fase "Janela" do `docs/roadmap.md`.

- **2026-12-19 — Janela com leituras próprias; menu só com o rápido.** A janela tem `WindowFeeder` (amostradores
  próprios, 2 s) e não reaproveita os da barra (a CPU é diferença entre leituras). No menu ficam só os indicadores,
  o estilo e "Todas as configurações…"; o resto vive na janela (H5/J7). H10 (ícone escuro/tingido) fica bloqueado até
  haver Xcode (`actool`).

## 2026-12-19: BarStats extremamente completo (dono)
- Meta: acompanhar TUDO da telemetria do Mac e dos apps (CPU, GPU, RAM, rede, disco, bateria, energia, sensores, Bluetooth, processos, histórico), no nível do melhor concorrente ou acima. Cada área nova entra no roadmap com o que o macOS permite medir. Xcode já está instalado (destrava H10 e testes).
