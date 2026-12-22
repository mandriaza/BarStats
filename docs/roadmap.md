# BarStats: roadmap

## Andamento

- **Feito:** v1.6.0 (2026-12-11): lista "Apps que mais usam rede" (nettop), captura no README.
- **Feito:** v1.7.0 (2026-12-11): disco (linha com leitura/gravação por segundo e espaço livre; lista "Apps que mais usam disco", de atividade, não de espaço). Captura do painel Disco já entrou nos READMEs (2026-12-21); eventual captura do submenu no menu fica no roteiro manual.
- **Feito:** v1.8.0 (2026-12-11): bateria (linha de estado + saúde e ciclos; some sem bateria) e lista "Apps que mais gastam energia" (watts da CPU por app). Testado só na tomada e com bateria cheia: os estados "carregando" e "na bateria" não foram vistos ao vivo. Captura do painel Bateria já entrou nos READMEs (2026-12-21); eventual captura dos submenus de disco/energia no menu fica no roteiro manual.
- **Feito:** v1.9.0 (2026-12-11): alertas configuráveis (CPU alta contínua e pouco espaço livre, além da pressão), em Configurações › Alertas; regras testadas isoladamente (12 casos). Alerta de rede fora do normal ficou de fora (exige medir apps o tempo todo).
- **Feito:** v1.10.0 (2026-12-11): inglês e português (L("...") com chave em inglês, tabelas em `Resources/*.lproj`, `Tools/check-strings.py` no build). Capturas e banner ainda mostram a interface em português.
- **Feito:** v1.11.0 (2026-12-11): temperaturas só leitura (chip, SSD e bateria; `TEMP` opcional na barra; alerta "Chip quente"), leitura de 8 sensores a ~5,5 ms; modo `--dump-menu` e `Tools/test-menu.sh` para testar o menu sem tela. Não verificado ao vivo: o chip subindo sob carga (carga de CPU recusada pelo usuário) e o alerta disparando.
- **Feito:** v1.12.0 (2026-12-11): ações nos apps (encerrar, forçar encerramento com confirmação, mostrar no Finder) em todas as listas; só para apps .app, nunca BarStats, Finder, Dock nem loginwindow.
- **Feito:** v1.13.0 (2026-12-11): CPU por núcleo, IP local, Bluetooth (bateria de dispositivos) e modo --json.
- **Feito:** v2.0.0 (2026-12-11): histórico de 7 dias com resumos e gráficos, local e desligável.
- **Feito (2026-12-19, v2.6.0 com histórico de 30 dias e bateria; v2.4.0: fase Telemetria total T1a–T6 parciais, ver abaixo; v2.3.1 publicada com o ícone em camadas):** ver v2.3.0 abaixo.  fase Janela completa (J3–J8) e H5/H8. Janela com Visão geral (anéis), painéis CPU/GPU/Memória/Rede/Disco/Bateria/Temperaturas/Bluetooth, Apps (busca e ações), Histórico (1 h–7 d, dica ao passar o mouse) e Ajustes (⌘,); menu enxuto (só o que mostrar na barra e o estilo, mais "Todas as configurações…"). Consumo (`Tools/medir.sh`, janela atrás das outras): fechada 0,41%; aberta na Visão geral ~2,2% e no painel CPU ~1,9% (eram 12% antes de tirar as animações implícitas dos anéis e gráficos). **Falta:** roteiro do dono abaixo (H10 feito depois).
- **Roteiro do dono (fase J/H, 2026-12-19, atualizado 2026-12-22):** (1) abrir pelo menu (⌘O) e passar por todos os painéis em claro e escuro (incluindo os novos switches de Ajustes); (2) passar o mouse nos gráficos e ver a dica; (3) em Apps, abrir o menu "…" de um app de teste e encerrar; (4) Ajustes: mudar estilo/intervalo e ver a barra reagir, ligar um alerta; (5) com a janela à vista, conferir o consumo no Monitor de Atividade (alvo < 5% parado); (6) H8: papel de parede claro e escuro, em duas telas, medidor legível; (7) bateria "carregando"/"na bateria" e temperaturas ao vivo no painel; (8) VoiceOver nos painéis; (9) recapturar `docs/screenshots/menu.png` (e, se quiser, submenus de disco/energia) no menu real, além de regerar `janela-historico-ajustes.png` via `--capture` num terminal com permissão de Gravação de Tela.
- **Próximo (estratégia contra o Stats, plano em `~/.claude/plans/nosso-principal-concorrente-hoje-elegant-fairy.md`):** **Notarização/DMG/cask adiada por decisão do usuário até o app estar muito acima dos outros (sem conta Apple Developer por ora)** ; depois itens separados. Publicar comparação de desempenho com o Stats só com números medidos.
- **Feito (auditoria das regras, 2026-12-19):** compilação em `build/app.noindex/BarStats.app` (`build.sh`, `install.sh`, `Tools/`, READMEs); `verificar.sh` sem cópia extra no Launchpad.

## Ideias para depois (decididas em 2026-12-11, em ordem)

1. ~~Bateria e energia (v1.8.0)~~ feito.
2. ~~Alertas configuráveis (v1.9.0)~~ feito (CPU alta contínua e pouco espaço livre; o alerta de rede fora do normal ficou de fora).
3. ~~Histórico: mini-gráfico das últimas horas no menu~~ feito (v2.0.0).
4. ~~Encerrar app pela lista~~ feito (v1.12.0).
5. ~~Atalhos/CLI com JSON~~ feito (v1.13.0).
6. ~~Bluetooth~~ feito (v1.13.0).
7. ~~IP local~~ feito (v1.13.0).
8. ~~CPU por núcleo~~ feito (v1.13.0).

## Evitar por ora

- **Ventoinha:** depende de interfaces não oficiais, que quebram a cada macOS e variam por chip (temperaturas só leitura entraram na v1.11.0).
- **Latência, IP público, teste de velocidade:** exigem acessar a internet e contrariam "o app não acessa a internet nem envia nada". Só como opção desligada por padrão.

## Regras

- Versões pelo SemVer 2.0.0 (MAIOR.MENOR.CORREÇÃO). Push na main não é release; release = Info.plist + zip + tag + notas.

## Fase Janela: app com interface própria (decisão do dono, 2026-12-19)

Além da barra, uma janela opcional tão bonita quanto a do FileDiet (painéis, muitos detalhes). A barra segue leve e
principal; a janela só existe quando o usuário abre. Base: SwiftUI em janela, visual e componentes do FileDiet
(`FileDiet/Sources/Core/Glass.swift`, `LoopMotion`), Liquid Glass no macOS 26+ com volta ao estilo antigo no 14/15.
Passos a detalhar ao começar a fase (um por vez, cada um termina em algo que se confere):
- [x] **J1** (feito 2026-12-19) Abrir: "Abrir o BarStats…" no menu da barra; com a janela aberta o app ganha Dock e menu de app
      (Sobre, Fechar ⌘W, Sair ⌘Q) e volta a só barra ao fechar; "Sobre o BarStats" também no fim do menu da barra
      (cobre o H9). Confere: compila, `--dump-menu` mostra os itens, roteiro do dono abre e fecha a janela.
- [x] **J2** (feito 2026-12-19; capturas olhadas em claro e escuro) Esqueleto: `MainWindow.swift` (janela e menu do app), `WindowUI.swift` (barra lateral em grupos
      Visão geral / Hardware / Atividade, ícones coloridos com profundidade, fundo com brilho na cor do painel,
      cabeçalho de cada painel com o valor ao vivo), `LiveModel` atualizado só com a janela aberta; modo
      `--capture <pasta>` grava cada painel em claro e escuro com `screencapture -l` (janela atrás das outras).
      Confere: compila, capturas saem e são olhadas.
      **Roteiro do dono (J1/J2):** abrir pelo menu (⌘O), ver o Dock aparecer, trocar de painel, fechar (⌘W) e ver o
      Dock sumir; Sobre o BarStats pelo menu da barra. **Próximo: J3** (visão geral com anéis grandes e cartões).
- [x] **J3** (feito 2026-12-19) Visão geral: anéis grandes de CPU, GPU, memória e rede, cartões de disco, bateria e temperatura.
- [x] **J4** (feito 2026-12-19) Painéis de detalhe: CPU (núcleos E/P, gráfico ao vivo), GPU, Memória (pressão, composição), Rede,
      Disco (espaço e atividade), Bateria (saúde, ciclos), Temperaturas, Bluetooth.
- [x] **J5** (feito 2026-12-19) Apps: listas completas com busca e ações (encerrar, Finder), as mesmas regras de segurança do menu.
- [x] **J6** (feito 2026-12-19) Histórico: 7 dias com gráficos maiores, dica ao passar o mouse e escolha do período.
- [x] **J7** (feito 2026-12-19) Ajustes (absorve o H5): painéis de Ajustes na janela; no menu ficam só as escolhas rápidas.
- [x] **J8** (feito 2026-12-19) Desempenho e HIG: CPU com a janela aberta parada < 5% e fechada igual à de hoje (`Tools/medir.sh`);
      revisão HIG (Windows, Sidebars, Settings, Charts, Dark Mode, Accessibility, Motion); README com capturas.

## Revisão HIG (pedido do dono, 2026-12-18)

- [x] **Revisão HIG feita (2026-12-21, por código contra as páginas do tema):** OK: Reduzir movimento respeitado (barra e janela); rótulos VoiceOver na barra, anéis, gráficos e painéis; aparência do sistema (claro/escuro) sem forçar, só nas capturas; ⌘, abre Ajustes; janela com posição lembrada (`setFrameAutosaveName`); materiais do sistema (respeitam Reduzir transparência e Aumentar contraste); permissões só com texto de uso (localização); app de barra (`LSUIElement`). Corrigido: bolinhas de status (interfaces de rede, serviços) só tinham cor, agora com rótulo VoiceOver e dica. Pendente só na tela real: contraste com "Aumentar contraste" ligado e navegação por teclado completa na janela.
- [x] Todo app Mac segue a Apple HIG (cópia local em `~/Claude/Apple HIG/paginas/`). Revisar o BarStats
      contra as páginas do tema: The menu bar, Menus, Settings, Charts, Dark Mode, Accessibility, Motion,
      Privacy, App icons. Cada desvio vira item deste plano.
- [x] Somar as orientações de design do FileDiet (PLANO v0.8–v0.10 de lá, `~/Claude/licoes/mac.md` › Visual,
      memória `visual-de-primeira`): régua de acabamento CleanMyMac/iStat Menus; menu estilo widget (anéis, números
      grandes, cartões); seguir aparência do sistema (claro e escuro, sem forçar); Liquid Glass só em controles
      (macOS 26+, com retrocompatibilidade); animação só por Core Animation, respeitando "Reduzir movimento", CPU
      parada medida (`Tools/medir.sh`); zero em destaque vira texto; conferir em claro e escuro na tela real.
      **Feito em código (2026-12-22):** `PanelSettings.swift` com switches à direita (`texto + Spacer + Toggle().labelsHidden().toggleStyle(.switch)`); zero em destaque silenciado (`Parada`/`–` em `OverviewPanel`, `NetworkPanel` e `DiskPanel` via `BigStat(muted:)`); `PanelHeader` respeita `accessibilityReduceMotion` em `contentTransition`; `build.sh` com `-num-threads $(sysctl -n hw.ncpu)`; `Tools/medir.sh 8`: janela fechada 0,27% CPU e aberta (Visão geral) 1,19% CPU. Pendente só na tela real (roteiro do dono).
- **Referências de design (as mesmas do FileDiet v0.9, adaptadas a app de barra):** HIG local (Materials, Color,
  Typography, Layout, Motion, Icons); Central de Controle do macOS 26 (blocos de vidro, controles grandes: modelo do
  menu e dos Ajustes); widgets da Apple Bateria, Tempo e Atividade (anéis com gradiente, número enorme: modelo do
  cabeçalho H7); Ajustes › Armazenamento, Fotos, Fitness (cartões e números); WWDC25 "Meet Liquid Glass" e "Get to
  know the new design system", exemplo Landmarks; Apple Design Resources (kit do macOS 26). Apps de barra
  caprichados: iStat Menus (régua principal), Stats, One Thing, Raycast; e Things, Flighty, Screen Studio pelo
  acabamento (tipografia, profundidade, movimento). CleanMyMac (inclusive o menu da barra dele) como nível de
  qualidade, sem copiar.
- **O que as referências ensinam (pesquisa minha, 2026-12-19):**
  - *iStat Menus 7/7.5:* menus com Liquid Glass no macOS 27; gráficos de histórico com dica ao passar o mouse e janela
    de 10 min a 28 dias; núcleos E e P em cores diferentes; seções que se escondem e reordenam; modo simples e
    detalhado. Crítica comum dos usuários: os anéis grandes da v7 gastam espaço demais (a v6 compacta agradava mais).
    → anéis pequenos e densos, nunca blocos gigantes; detalhe em submenu.
  - *Stats:* um popup por métrica (CPU, GPU, RAM, disco, rede, bateria, sensores), 13 estilos de item na barra; no
    macOS 26 o app precisa ser liberado em Ajustes › Barra de menus (pôr no guia de instalação).
  - *WWDC25 (novo design e Liquid Glass):* hierarquia por layout e agrupamento, não por fundos e bordas extras;
    formas concêntricas (raio interno = raio externo − margem), cantos alinhados à borda do menu; vidro só na
    camada de controle, nunca vidro sobre vidro; conteúdo (números, gráficos) em superfície simples; cor só na
    ação principal e no conteúdo; tipos mais fortes e alinhados à esquerda; cores do sistema (claro, escuro,
    contraste aumentado).
  - *Central de Controle do macOS 26:* blocos agrupados por função, tamanhos variáveis, rearranjáveis.
- **Direção para H7/H4/H5:** cabeçalho com 4 blocos compactos (CPU, GPU, memória, rede) em grade, cada um com anel
  pequeno, número grande em `monospacedDigit` semibold e rótulo secundário; blocos concêntricos com o menu, sem
  borda nem fundo extra (o menu do sistema já é vidro no 26+); cor só no anel, pela faixa (verde/amarelo/vermelho
  com forma ou texto junto, não só cor); listas de apps abaixo, curtas (5); detalhe e ajustes em submenu/janela.
- [x] **Leitura feita (2026-12-19):** The menu bar, Menus, Settings, Charts, Dark Mode, Accessibility, Motion, Privacy,
      App icons, comparadas com o código e o `--dump-menu`. Já seguem: menu (não popover) no item da barra; Sair e
      ações perigosas com reticências/confirmação; itens sem efeito desativados (opções do medidor); cores do
      sistema (`labelColor`, `systemGreen/Red`); nada pedido ao abrir (sem permissões; Bluetooth lido sem
      IOBluetooth); tudo local. Desvios, em ordem de prioridade:
  - [x] **H1 — (feito 2026-12-19; não ouvido com VoiceOver real) Acessibilidade (Accessibility, Charts):** o item da barra não tem `accessibilityLabel` (no modo
        medidor o VoiceOver não lê nada) e os 5 gráficos do histórico não têm rótulo nem resumo. Pôr rótulo com
        os valores no botão e em cada gráfico ("CPU, últimas 24 h, agora 21%, máximo 92%").
  - [x] **H2 — (feito 2026-12-19) Reduzir movimento (Motion):** "Animar ponteiro" e "Animar números" vêm ligados e ignoram o ajuste
        do sistema. Com `accessibilityDisplayShouldReduceMotion`, mostrar o valor direto (sem tirar a opção).
  - [x] **H3 — (feito 2026-12-19) Nomes claros na lista de apps (Menus: rótulo claro):** aparecem "2.1.353",
        "com.apple.appkit.xpc.openAn…", "MTLCompilerService". Trocar por nome do app dono (pai do processo /
        bundle que o contém) ou nome legível; sem nome, agrupar em "Processos do sistema".
  - [x] **H4 — (feito 2026-12-19, v2.2.0) Tamanho do menu (Menus: cuidado com o comprimento):** 5 listas de até 10 apps + histórico + ajustes
        passam da altura da tela. Listas com 5 itens por padrão (opção de 10) e menu em blocos estilo widget.
        Passos (2026-12-19): [x] **H4a** (feito 2026-12-19) opção "Apps por lista" (5 padrão, 10) em Ajustes, listas cortadas por ela;
        conferir com `--dump-menu` (5 linhas por lista) e `Tools/test-menu.sh`.
  - [x] **H5 — (feito 2026-12-19 no J7: janela de Ajustes ⌘, e menu enxuto) Janela de Ajustes (Settings, e régua visual do FileDiet):** ~25 opções em submenus de 3 níveis
        (Alertas › CPU alta › limiar). Trocar por "Ajustes…" ⌘, abrindo janela própria (blocos estilo Central de
        Controle, abas fixas, volta ao último painel); no menu ficam só as escolhas rápidas.
  - [x] **H6 — (feito 2026-12-19) Maiúsculas no inglês (Menus: title-style):** "Open at login", "Show number on the gauge", "Animate
        numbers"… viram "Open at Login", "Show Number on the Gauge", "Animate Numbers". Português segue minúsculas.
  - [x] **H7 — (feito 2026-12-19, falta o roteiro do dono abaixo) Cabeçalho estilo widget (régua visual):** topo do menu com anéis de CPU, GPU, memória e um número
        grande cada, em vez de linhas de texto; "0 B/s" fica discreto ou some (zero em destaque parece erro).
        Feito (2026-12-19): `Sources/MenuHeader.swift` com 4 blocos (CPU, GPU, Memória com anel = pressão e GB
        usados, Rede com ↓↑ ou "Parada"); as 5 linhas de texto saíram do menu e viraram o rótulo do VoiceOver e o
        `[header]` do `--dump-menu`; linha de núcleos ganhou rótulo ("Núcleos: E … · P …"); modo
        `--render-header <pasta>` grava `cabecalho.png` (README) e `cabecalho-alerta.png` em 2x, claro e escuro.
        CPU parada não muda: o cabeçalho só se atualiza com o menu aberto (`menuIsOpen`), por isso `medir.sh` não
        foi rodado. **Roteiro do dono:** abrir o menu em claro e escuro, ver os anéis andarem a cada leitura, ouvir
        o cabeçalho no VoiceOver e recapturar `docs/screenshots/menu.png` (a atual ainda mostra as linhas antigas).
  - [x] **H8 — (feito 2026-12-19 em código: KVO de `effectiveAppearance` redesenha a barra; falta o roteiro do dono na tela real) Medidor no modo claro/escuro da barra (Dark Mode):** o desenho usa `labelColor` resolvido ao criar a
        imagem; conferir na tela real com papel de parede claro e escuro e em duas telas (a barra muda por tela).
  - [x] **H9 — (feito 2026-12-19 no J1) Sobre o BarStats:** app sem menu de app (LSUIElement); pôr "Sobre o BarStats" no fim do menu.
  - [x] **H10 — (feito 2026-12-19) Ícone (App icons):** `Resources/AppIcon.icon` (Icon Composer: fundo + medidor em camadas, gerado por `Tools/make-icon-layers.swift`), compilado por `actool` no `build.sh` em `Assets.car` (claro, escuro e tingido; conferido com `ictool`); `CFBundleIconName` no Info.plist; o `.icns` segue para o macOS antigo.

## Fase Telemetria total (decisão do dono, 2026-12-19: "overkill em recursos de telemetria")

Objetivo: acompanhar TUDO do Mac e dos apps, com histórico e detalhe. Regras: tudo local, só leitura, nada de internet
(ping só opcional e desligado); sem administrador (decisão 2026-12-19); Wi-Fi com nome da rede pede Serviços de Localização.
Consumo medido (`Tools/medir.sh`, 2026-12-19): v2.4.0 fechada 0,25% e aberta 1,2%; v2.5.0 (com histórico por app a cada minuto) fechada 0,54% e aberta 2,2% (medida única, ruído possível; reavaliar). Reavaliado depois: fechada 0,72% e aberta 1,23% na mesma rodada (ruído: outra instância e esperas rodando junto); a amostra de apps do histórico custa 1,5 ms por minuto, desprezível.
- [x] **T1 Por app (2026-12-19):** séries ao vivo e folha de detalhe (processos, threads, arquivos, portas, conexões; `--inspect`);
      histórico por app de 30 dias, por hora, no painel Histórico (energia, CPU, disco; `--test-apphistory`); GPU por app;
      itens de login e agentes; alerta de um app com CPU alta por 5 min (`--test-appalert`, desligado por padrão).
- [x] **T2 Rede (2026-12-19):** Wi-Fi (sinal, ruído, canal, padrão, segurança, nome com Localização), interfaces com totais,
      conexões por app, ping opcional desligado (`--ping`).
- [x] **T3 Energia e térmica (histórico da bateria feito 2026-12-19, v2.6.0):** feito pressão térmica, modo de pouca energia, carregador, tensão, corrente, fluxo, capacidade.
      Fora por decisão/viabilidade: ventoinhas (interfaces não oficiais; o Mac do dono nem tem) e Neural Engine
      (só por API privada ou administrador). Histórico da bateria: carga e watts em gráficos no Histórico.
- [x] **T4 Disco (2026-12-19):** volumes, saúde SMART, I/O por app no histórico. TBW exige administrador: fora.
- [x] **T5 Dados:** feito exportar CSV/JSON e histórico por app de 30 dias. Fora por viabilidade: widgets e Atalhos exigem
      extensão/metadados gerados pelo Xcode (o app compila com `swiftc`); avaliar projeto Xcode só para isso. Histórico geral agora vai até 30 dias (v2.6.0).
- [x] **T6 Extras (2026-12-19):** painel Sistema (modelo, chip, núcleos, macOS, uptime, telas, swap, comprimida),
      travamentos e diagnósticos dos últimos 30 dias.

Falta ver na tela real (só `--probe`/testes por terminal): folha de detalhe do app, cartões Volumes, Energia, Conexões,
Inicialização, Diagnósticos, Apps ao longo do tempo (com dados reais), menu Exportar.

**Comparação com o Stats (2026-12-19): feita** e publicada no README e em `docs/desempenho.md` (BarStats ~0,6% CPU, 14 MB; Stats padrão ~3%, 37 MB). Stats desinstalado depois.
**Atalhos (App Intents) feito 2026-12-19, v2.7.0:** `Sources/Intents.swift` (ação "Measure the Mac"); o `build.sh` gera os metadados com
`appintentsmetadataprocessor` (sem Xcode) e copia `Metadata.appintents`. Falta conferir no app Atalhos na tela real.
**2026-12-21:** capturas de Disco e Bateria (claro/escuro, via `--capture`) entraram nos dois READMEs; build, `test-menu.sh` e `test-chart.sh` OK na v2.7.0.
Widgets: exigem extensão assinada com time (sem conta Apple Developer não registra): adiados junto com a notarização.
