# BarStats

Miniapp de barra de menus para macOS que mostra o uso de **CPU** e **GPU** e a **pressão da
memória** (ex.: `CPU 12%  GPU 35%  PRES 15%`), atualizado a cada 2 segundos. Não aparece no Dock.
Clicando no texto abre um menu com os detalhes (incluindo a memória usada em GB), a opção
**Abrir ao iniciar o Mac** e **Sair** (⌘Q).

Swift puro + AppKit, compilado com `swiftc` (Command Line Tools); não precisa de Xcode.

## Instalar

```bash
./install.sh
```

Compila (`build.sh`), copia para `~/Applications/BarStats.app` e abre o app.
Para iniciar junto com o Mac, marque **Abrir ao iniciar o Mac** no menu do app.

Só compilar, sem instalar: `./build.sh` (gera `build/BarStats.app`).

## Pressão da memória

O valor `PRES` é `100 − kern.memorystatus_level`, ou seja, quanto a memória disponível do
sistema está apertada. A cor do trecho segue o nível oficial
(`kern.memorystatus_vm_pressure_level`), o mesmo das cores do Monitor de Atividade:
verde (normal), amarelo (aviso) e vermelho (crítico). Se não for possível ler, aparece `PRES –`.

## Posicionar o ícone

Segure **⌘ (Command)** e arraste o texto do BarStats na barra de menus até a posição desejada.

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
