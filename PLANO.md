# BarStats: plano

## Andamento

- **Feito:** v1.6.0 (2026-12-11): lista "Apps que mais usam rede" (nettop), captura no README.
- **Feito:** v1.7.0 (2026-12-11): disco (linha com leitura/gravação por segundo e espaço livre; lista "Apps que mais usam disco", de atividade, não de espaço). Falta captura da lista no README.
- **Feito:** v1.8.0 (2026-12-11): bateria (linha de estado + saúde e ciclos; some sem bateria) e lista "Apps que mais gastam energia" (watts da CPU por app). Testado só na tomada e com bateria cheia: os estados "carregando" e "na bateria" não foram vistos ao vivo. Faltam capturas de disco e energia no README.
- **Feito:** v1.9.0 (2026-12-11): alertas configuráveis (CPU alta contínua e pouco espaço livre, além da pressão), em Configurações › Alertas; regras testadas isoladamente (12 casos). Alerta de rede fora do normal ficou de fora (exige medir apps o tempo todo).
- **Feito:** v1.10.0 (2026-12-11): inglês e português (L("...") com chave em inglês, tabelas em `Resources/*.lproj`, `Tools/check-strings.py` no build). Capturas e banner ainda mostram a interface em português.
- **Feito:** v1.11.0 (2026-12-11): temperaturas só leitura (chip, SSD e bateria; `TEMP` opcional na barra; alerta "Chip quente"), leitura de 8 sensores a ~5,5 ms; modo `--dump-menu` e `Tools/test-menu.sh` para testar o menu sem tela. Não verificado ao vivo: o chip subindo sob carga (carga de CPU recusada pelo usuário) e o alerta disparando.
- **Feito:** v1.12.0 (2026-12-11): ações nos apps (encerrar, forçar encerramento com confirmação, mostrar no Finder) em todas as listas; só para apps .app, nunca BarStats, Finder, Dock nem loginwindow.
- **Feito:** v1.13.0 (2026-12-11): CPU por núcleo, IP local, Bluetooth (bateria de dispositivos) e modo --json.
- **Feito:** v2.0.0 (2026-12-11): histórico de 7 dias com resumos e gráficos, local e desligável.
- **Próximo (estratégia contra o Stats, plano em `~/.claude/plans/nosso-principal-concorrente-hoje-elegant-fairy.md`):** **Notarização/DMG/cask adiada por decisão do usuário até o app estar muito acima dos outros (sem conta Apple Developer por ora)** ; depois itens separados. Publicar comparação de desempenho com o Stats só com números medidos.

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

## Revisão HIG (pedido do dono, 2026-12-18)

- [ ] Todo app Mac segue a Apple HIG (cópia local em `~/Claude/Apple HIG/paginas/`). Revisar o BarStats
      contra as páginas do tema: The menu bar, Menus, Settings, Charts, Dark Mode, Accessibility, Motion,
      Privacy, App icons. Cada desvio vira item deste plano.
