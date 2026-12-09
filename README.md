<p align="center"><img src="docs/icon.png" width="128" alt="Ícone do BarStats"></p>

# BarStats

Miniapp de barra de menus para macOS que mostra o uso de **CPU** e **GPU** e a **pressão da
memória** (ex.: `CPU 12%  GPU 35%  PRES 15%`), além da velocidade de **download e upload**, atualizado a cada 2 segundos. Não aparece no Dock.
Se preferir, cada indicador pode aparecer como um **mini medidor com ponteiro** (veja *Estilo*
em Configurações).
Clicando no texto abre um menu com os detalhes (incluindo a memória usada em GB), as listas
**Apps que mais usam memória** e **Apps que mais usam CPU** (os 10 primeiros, com ícone, medidos só
enquanto o menu está aberto; clicar abre o Monitor de Atividade),
**Configurações**, a opção **Abrir ao iniciar o Mac** e **Sair** (⌘Q).

Swift puro + AppKit, compilado com `swiftc` (Command Line Tools); não precisa de Xcode.

## Instalar

```bash
./install.sh
```

Compila (`build.sh`), copia para `~/Applications/BarStats.app` e abre o app.
Para iniciar junto com o Mac, marque **Abrir ao iniciar o Mac** no menu do app.

Só compilar, sem instalar: `./build.sh` (gera `build/BarStats.app`).

## Configurações

No menu do app, em **Configurações** (as escolhas ficam guardadas e valem na hora):

- **Mostrar CPU / GPU / pressão da memória / rede**: escolhe o que aparece na barra. Pelo menos um
  indicador fica sempre ligado. A rede aparece como `↓1,2M ↑340K` (download e upload por segundo,
  somando Wi-Fi e Ethernet; sempre em texto, mesmo no estilo Medidor) e, no menu, com mais detalhe.
- **Colorir a pressão**: liga ou desliga a cor verde, amarela e vermelha.
- **Mostrar rótulos (CPU, GPU, PRES)** (ligado por padrão): desligado, a barra mostra só os valores,
  como `12%  35%  15%`, sem as palavras. Vale nos dois estilos.
- **Estilo**: **Texto (só números)** (padrão, `CPU 12%`, sem medidor) ou **Medidor**, um mini medidor com ponteiro no
  mesmo desenho do ícone do app.
- **Mostrar número no medidor**: mantém o `12%` ao lado do medidor (ligado por padrão). Só vale
  no estilo Medidor.
- **Medidor colorido**: arco verde, amarelo e vermelho; desligado, o arco usa a cor do texto da
  barra (e, na pressão, a cor do nível se **Colorir a pressão** estiver ligado). Só vale no estilo
  Medidor.
- **Animar números** (ligado por padrão): o número conta de um valor ao outro (14, 15, 16...) junto
  com o ponteiro, em vez de trocar de uma vez. Vale nos dois estilos.
- **Animar ponteiro** (ligado por padrão): o ponteiro desliza até o novo valor. Desligado, ele
  salta a cada leitura e o app gasta bem menos CPU. Só vale no estilo Medidor.
- **Intervalo de atualização**: 1, 2 (padrão), 5 ou 10 segundos.
- **Espaçamento**: normal (padrão) ou compacto, entre os indicadores.
- **Avisar quando a pressão ficar crítica**: manda uma notificação ao entrar em pressão crítica,
  repetindo no máximo a cada 10 minutos enquanto continuar crítica. Vem desligado; ao ligar, o
  macOS pede permissão de notificações.
- **Testar notificação**: manda um aviso na hora, para conferir se as notificações funcionam.

Os números reservam espaço para 2 dígitos (` 5%`, `10%`), então a barra não muda de largura nem
empurra os outros ícones do macOS entre 0% e 99%.

## Pressão da memória

O valor `PRES` é `100 − kern.memorystatus_level`, ou seja, quanto a memória disponível do
sistema está apertada. A cor do trecho segue o nível oficial
(`kern.memorystatus_vm_pressure_level`), o mesmo das cores do Monitor de Atividade:
verde (normal), amarelo (aviso) e vermelho (crítico). Se não for possível ler, aparece `PRES –`.

## Posicionar o ícone

Segure **⌘ (Command)** e arraste o texto do BarStats na barra de menus até a posição desejada.

## Ícone

O ícone (um medidor com ponteiro, nas cores da pressão da memória) é desenhado em código.
Para mudar cores ou desenho, edite `Tools/make-icon.swift` e gere de novo:

```bash
swiftc -O Tools/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
```

Isso atualiza `Resources/AppIcon.icns`, que o `build.sh` copia para dentro do app.

## Desinstalar

1. No menu do app, desmarque **Abrir ao iniciar o Mac** e clique em **Sair**.
2. Apague o app e o LaunchAgent de reserva (se existir):

```bash
pkill -x BarStats || true
rm -rf ~/Applications/BarStats.app
rm -f ~/Library/LaunchAgents/br.local.barstats.plist
```

## Início automático

Usa `SMAppService.mainApp` (Ajustes do Sistema › Geral › Itens de Início). Testado com
assinatura ad-hoc no macOS 27.2: o registro funciona e continua válido após recompilar.
Se o registro falhar, o app cria como reserva um LaunchAgent em
`~/Library/LaunchAgents/br.local.barstats.plist`, que abre
`~/Applications/BarStats.app` no login.
