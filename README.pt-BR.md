<p align="center"><a href="README.md">English</a> · <b>Português (Brasil)</b></p>

<p align="center">
  <img src="docs/banner.png" width="100%" alt="BarStats: CPU, GPU, memória e rede sempre à vista na barra de menus do macOS">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-111?logo=apple&logoColor=white" alt="macOS 14 ou mais novo">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/AppKit-nativo-0A84FF" alt="AppKit nativo">
  <img src="https://img.shields.io/badge/Apple_Silicon-arm64-555" alt="Apple Silicon">
  <a href="https://github.com/mandriaza/BarStats/releases/latest"><img src="https://img.shields.io/github/v/release/mandriaza/BarStats?label=vers%C3%A3o&color=34C759" alt="Versão mais recente"></a>
</p>

<p align="center">
  <b>Saiba na hora o que o seu Mac está fazendo, sem abrir o Monitor de Atividade.</b><br>
  Uso de CPU e GPU, pressão da memória e velocidade da rede direto na barra de menus, em texto ou em mini medidores com ponteiro.
  Leve, nativo, em português e inglês e sem ícone no Dock.
</p>

---

## Recursos

### Tudo na barra de menus

- **CPU**: uso total, média de todos os núcleos.
- **GPU**: utilização da placa de vídeo, lida do sistema sem senha de administrador.
- **PRES**: pressão da memória, nas mesmas cores do Monitor de Atividade: verde (normal), amarelo (aviso) e vermelho (crítica).
- **Rede**: download e upload por segundo (`↓1,2M ↑340K`), somando Wi-Fi e Ethernet.
- Atualiza a cada 1, 2 (padrão), 5 ou 10 segundos. Os números reservam espaço fixo, então a barra não muda de largura nem empurra os outros ícones.

<p align="center"><img src="docs/screenshots/barra-texto.png" width="657" alt="Barra de menus no estilo Texto, em fundo escuro e claro"></p>

### Estilo Medidor

- Cada indicador vira um mini medidor com ponteiro, no mesmo desenho do ícone do app.
- Desenho vetorial: fica nítido em qualquer tela, no tema claro ou escuro.
- O ponteiro desliza até o novo valor e o número conta junto (14, 15, 16...). Dá para desligar as duas animações.

<p align="center"><img src="docs/screenshots/barra-medidor.png" width="725" alt="Barra de menus no estilo Medidor, em fundo escuro e claro"></p>

### Do seu jeito

Escolha o que aparece e como. De cima para baixo:

1. Sem rótulos: só os números.
2. Medidor monocromático, com o arco da pressão na cor do nível (aqui, em aviso).
3. Só os medidores, sem números nem rede, com espaçamento compacto.
4. Pressão crítica em vermelho.

<p align="center"><img src="docs/screenshots/barra-variacoes.png" width="725" alt="Variações da barra: sem rótulos, medidor monocromático, só medidores e pressão crítica"></p>

### Menu com os detalhes

- **Cabeçalho**: no topo, quatro blocos compactos de CPU, GPU, memória e rede, cada um com um anel pequeno e um número grande. O anel fica verde, amarelo ou vermelho conforme a carga (a memória usa o nível da pressão, com os GB usados embaixo); a rede mostra download e upload, ou **Parada** quando nada passa. Segue o modo claro e o escuro, e o VoiceOver lê todos os valores.
- Abaixo dele: o disco (leitura e gravação por segundo, com o espaço livre), a bateria (porcentagem, estado, tempo restante, saúde e ciclos) e as temperaturas (chip, SSD e bateria). As linhas de bateria e de temperatura somem em Mac que não as tem.
- **CPU por núcleo**: uma linha **Núcleos** com a carga de cada núcleo. **E** é eficiência e **P** é desempenho (chip Apple).
- **IP local**: linha como `IP local: 192.168.0.29 (Wi-Fi)`, com o IPv4 ou, se não houver, o IPv6 global. É lido localmente, sem internet: o BarStats nunca consulta o IP público.
- **Bluetooth**: a bateria de teclados, mouses e trackpads conectados que a expõem ao macOS pelo IOKit, sem pedir permissão de Bluetooth. A linha some se não houver nenhum. Limitação: dispositivos que só expõem a bateria por GATT (alguns teclados Logitech) e talvez AirPods não aparecem; ainda não conferido com Magic Mouse e Magic Keyboard.
- Atalhos para o **Histórico**, as listas de apps, as configurações, **Abrir ao iniciar o Mac**, **Sobre o BarStats** e **Sair** (⌘Q).
- **Abrir o BarStats…** (⌘O) abre a janela do app, com uma barra lateral de painéis (visão geral, CPU, GPU, memória, rede, disco, bateria, temperaturas, apps, histórico, configurações). Com ela aberta o BarStats aparece no Dock; ao fechar, volta a ficar só na barra. *A janela está em construção: os painéis ganham conteúdo nas próximas versões.*

<p align="center"><img src="docs/screenshots/cabecalho.png" width="446" alt="Cabeçalho do menu com os anéis de CPU, GPU, memória e rede, no modo claro e no escuro"></p>

<p align="center"><img src="docs/screenshots/menu.png" width="845" alt="Menu do BarStats aberto, com os detalhes de CPU, GPU, memória, pressão e rede"></p>

### Histórico

- O BarStats amostra CPU, GPU, memória, rede, disco e temperatura do chip **a cada 10 segundos, mesmo com o menu fechado**, e guarda até 30 dias no seu Mac, em `~/Library/Application Support/BarStats/history.json` (cerca de 1 MB). Os dados antigos ficam com menos detalhe: 10 segundos nas últimas 6 horas, médias de 1 minuto até 48 horas e de 10 minutos até 7 dias.
- Abra **Histórico** no menu para ver resumos em linguagem simples das últimas 24 horas (CPU alta de uma hora a outra e o app por trás, pressão de memória crítica, picos de temperatura) e gráficos de CPU, memória, download da rede, gravação no disco e temperatura do chip.
- Nada sai do Mac. Desligue **Guardar histórico** em Configurações para parar de gravar e apagar o arquivo, ou use **Apagar histórico…** para limpá-lo.
- Limites: os gráficos sempre mostram uma janela fixa de 24 horas. O app mais ativo só é registrado enquanto as listas de apps estão sendo medidas (menu aberto), e o resumo usa 80% como limiar para a pressão de memória crítica.

### Apps que mais consomem

- **Apps que mais usam memória**, **Apps que mais usam CPU**, **Apps que mais usam rede**, **Apps que mais usam disco** e **Apps que mais gastam energia**: os 5 primeiros (ou 10, em Configurações › Apps por lista), com os processos auxiliares que ficam dentro do app somados a ele (os do Chrome, por exemplo, contam como Chrome).
- A rede mostra o download e o upload de cada app por segundo (`↓ 4 KB/s  ↑ 96 KB/s`) e esconde quem usa menos de 100 B/s. Vem do `nettop`, que já faz parte do macOS e não pede senha de administrador; a lista aparece cerca de 2 segundos depois de abrir o menu. Programas que abrem e fecham dentro de um intervalo de leitura (como um `curl` rápido) podem não aparecer.
- O disco mostra a **atividade** de cada app, a leitura e a gravação por segundo (`↓ 8 KB/s  ↑ 189 MB/s`), como a aba Disco do Monitor de Atividade; não é o espaço que o app ocupa. Esconde quem faz menos de 1 KB/s. Um programa que abre e fecha entre duas leituras pode não aparecer. O espaço livre aparece na linha **Disco** do topo do menu.
- A energia mostra a potência da **CPU** de cada app em watts (`5,5 W`), a partir da energia que o macOS contabiliza por processo (`ri_energy_nj`); não inclui tela, GPU nem o resto do Mac, então é uma comparação entre apps, não o consumo total. Esconde quem gasta menos de 0,05 W.
- Processos sem app ganham nome legível: binário com nome de versão mostra a pasta dele (`claude`), e serviços do sistema mostram o dono (`MTLCompilerService (Metal)`).
- A memória é a mesma da coluna "Memória" do Monitor de Atividade.
- As listas de apps só medem enquanto o menu está aberto, para não gastar nada no resto do tempo.
- Clique num app para abrir um submenu: **Encerrar** (encerra o app normalmente), **Forçar encerramento…** (pede confirmação e avisa que trabalho não salvo se perde), **Mostrar no Finder** e **Abrir o Monitor de Atividade**. O app é achado pelo caminho do `.app`, nunca por nome nem por pid solto.
- As três primeiras ações só existem para apps `.app`, nunca para o BarStats, o Finder, o Dock ou a janela de login. Processos soltos só têm **Abrir o Monitor de Atividade**.

<table align="center">
  <tr>
    <td><img src="docs/screenshots/apps-memoria.png" width="332" alt="Lista dos apps que mais usam memória"></td>
    <td><img src="docs/screenshots/apps-cpu.png" width="332" alt="Lista dos apps que mais usam CPU"></td>
    <td><img src="docs/screenshots/apps-rede.png" width="332" alt="Lista dos apps que mais usam rede, com download e upload de cada um"></td>
  </tr>
</table>

### A janela

Além da barra de menus, o BarStats tem uma janela opcional (**Abrir o BarStats…**, ⌘O). Ela só existe enquanto está aberta: ao fechar, o app volta a ser só barra, sem nada rodando para ela.

- **Visão geral:** anéis grandes de CPU, GPU, memória e rede, mais cartões de disco, bateria e temperatura; clique num cartão para abrir o painel.
- **Painéis de hardware:** CPU (gráfico ao vivo, núcleos de eficiência e de desempenho em cores diferentes), GPU, Memória (pressão, composição, swap), Rede (velocidades, endereços locais), Disco (espaço e atividade), Bateria (estado, saúde, ciclos), Temperaturas e Bluetooth. Passe o mouse em qualquer gráfico para ler os valores exatos.
- **Apps:** listas completas por CPU, memória, rede, disco ou energia, com busca e as mesmas ações do menu (Encerrar, Forçar encerramento com confirmação, Mostrar no Finder). BarStats, Finder, Dock e a janela de login nunca podem ser encerrados.
- **Histórico:** de 1 hora a 30 dias, com carga e potência da bateria, gráficos maiores com dica ao passar o mouse e o resumo em linguagem simples.
- **Detalhe do app:** clique num app em **Apps** para ver gráficos ao vivo (CPU, memória, disco, energia, rede) e o que ele tem aberto agora: processos, threads, arquivos, portas e conexões.
- **Sistema:** modelo, chip, núcleos, macOS, tempo ligado, pressão térmica, swap, telas, e os itens de login e serviços em segundo plano.
- **Rede:** sinal, ruído, canal e padrão do Wi-Fi (o nome da rede pede Serviços de Localização), interfaces, conexões por app e ping opcional (desligado por padrão; o único recurso que acessa a rede).
- **Disco e energia:** todos os volumes, saúde SMART, carregador, tensão, corrente e fluxo da bateria.
- **Exportar:** Histórico em CSV ou JSON.
- **Atalhos:** a ação "Measure the Mac" para o app Atalhos e o Spotlight devolve CPU, GPU, memória, rede e disco numa frase.
- **Histórico e alertas por app:** 30 dias de energia, CPU e disco por app no Histórico, GPU por app, travamentos e diagnósticos, e um alerta opcional para um app usando muita CPU.
- **Configurações** (⌘,): todas as opções num só lugar; o menu fica só com as escolhas rápidas.

<p align="center"><img src="docs/screenshots/janela-visao-geral.png" width="760" alt="Janela do BarStats, painel Visão geral, em claro e escuro"></p>

<p align="center"><img src="docs/screenshots/janela-cpu-apps.png" width="760" alt="Janela do BarStats, painéis CPU e Apps"></p>

<p align="center"><img src="docs/screenshots/janela-historico-ajustes.png" width="760" alt="Janela do BarStats, painéis Histórico e Configurações"></p>

<p align="center"><img src="docs/screenshots/janela-sistema-rede.png" width="760" alt="Janela do BarStats, painéis Sistema e Rede, em claro e escuro"></p>

<p align="center"><img src="docs/screenshots/janela-disco.png" width="760" alt="Janela do BarStats, painel Disco com espaço livre, leitura e gravação e volumes, em claro e escuro"></p>

<p align="center"><img src="docs/screenshots/janela-bateria.png" width="760" alt="Janela do BarStats, painel Bateria com carga, saúde e detalhes de energia, em claro e escuro"></p>

### Desempenho

Medido num Apple M4 (macOS 27.3), duas rodadas de 60 s lado a lado, cada app com a configuração padrão e sem janela aberta: o BarStats usa cerca de **0,6% de CPU, 5 a 6 despertares/s e 14 MB**; o Stats 3.1.4 usa cerca de **3% de CPU, 21 a 29 despertares/s e 37 MB**. O Stats liga mais módulos na barra de fábrica, então a comparação é dos dois como vêm. Detalhes em [docs/desempenho.md](docs/desempenho.md).

### Configurações

A lista completa fica na janela (**Todas as configurações…**, ⌘,); o próprio menu guarda só as escolhas rápidas (o que mostrar na barra e o estilo). Tudo vale na hora:

- Mostrar ou esconder CPU, GPU, pressão e rede (pelo menos um fica sempre ligado).
- **Mostrar temperatura do chip** coloca `TEMP 45°` na barra de menus (desligado de início; veja abaixo).
- Colorir a pressão, mostrar rótulos, estilo (Texto ou Medidor), número no medidor, medidor colorido.
- Animar ponteiro e animar números. Com **Reduzir movimento** ligado (Ajustes do Sistema › Acessibilidade › Tela), os valores mudam sem animação.
- O VoiceOver lê o item da barra como frase ("CPU 22%, GPU 56%, pressão da memória 31%…"), também no estilo medidor, e cada gráfico do histórico com o valor atual e o máximo.
- Intervalo de atualização, espaçamento (normal ou compacto) e apps por lista (5 ou 10).
- **Guardar histórico** (ligado por padrão): desligar para de gravar e apaga o arquivo. **Apagar histórico…** limpa o que já foi guardado.

<p align="center"><img src="docs/screenshots/configuracoes.png" width="344" alt="Submenu de configurações"></p>

### Alertas

Na janela, em **Configurações › Alertas**, há quatro avisos por notificação do macOS, todos desligados de início:

- **Avisar quando a pressão ficar crítica:** avisa ao entrar em pressão crítica e repete no máximo a cada 10 minutos enquanto continuar assim; oscilar entre aviso e crítica não gera avisos repetidos.
- **CPU alta por vários minutos:** escolha entre 70%, 80% ou 90% por 5 minutos, ou 90% por 10 minutos (média de todos os núcleos). A contagem só zera se o uso ficar abaixo do limite por mais de 30 segundos ou se o Mac dormir; depois de avisar, repete no máximo a cada 30 minutos.
- **Chip quente:** avisa quando o sensor mais quente do chip fica em 85 °C ou 90 °C por 3 minutos, ou em 95 °C por 1 minuto. O macOS começa a reduzir o desempenho perto de 100 °C. Lê os sensores a cada 10 segundos e repete no máximo a cada 30 minutos.
- **Pouco espaço livre no disco:** avisa quando restarem menos de 5, 10, 20 ou 50 GB (o "disponível" do Finder), conferindo uma vez por minuto, e repete no máximo a cada 6 horas.
- **Testar notificação** confere na hora se as notificações estão liberadas.
- Não há alerta de rede fora do normal: ele exigiria medir o tráfego de cada app o tempo todo, e as listas de apps só medem com o menu aberto.

> As capturas usam dados de demonstração.

### Temperaturas

- O menu mostra a temperatura do chip (média de uma amostra dos sensores do chip, mais o sensor mais quente), do SSD e da bateria. Lê ao abrir o menu e, com o histórico ligado, a cada 10 segundos.
- Vêm da interface de sensores do chip Apple, que a Apple não documenta. Os nomes dos sensores mudam de um chip para outro e podem mudar com o macOS; num Mac em que nada for encontrado, as linhas simplesmente somem.
- É **só leitura**: o BarStats nunca controla as ventoinhas nem escreve no hardware.
- Uma leitura leva cerca de 5 ms (lê 8 dos ~47 sensores que o Mac expõe, porque cada um custa de 1 a 2 ms). Com `TEMP` na barra, o alerta ou o histórico ligados, lê a cada 10 segundos, o que dá cerca de 0,05% de um núcleo.

### Linha de comando

`BarStats.app/Contents/MacOS/BarStats --json` imprime um JSON estável com a versão, CPU, núcleos, GPU, RAM, pressão, rede, disco, bateria e temperaturas. Não abre janela. Com `--json --apps`, traz também os 10 primeiros apps de CPU, memória, rede, disco e energia. Valores ausentes saem como `null`.

```sh
~/Applications/BarStats.app/Contents/MacOS/BarStats --json | jq .cpu
```

## Privacidade

- Tudo é lido localmente, de contadores do próprio macOS. O app não acessa a internet nem envia nada.
- A lista de apps só lê nomes e consumo dos processos do seu usuário, e só com o menu aberto.
- O histórico fica só no seu Mac, em `~/Library/Application Support/BarStats/history.json`, e nunca é enviado para lugar nenhum. Ele registra o app mais ativo apenas enquanto as listas de apps estão sendo medidas. Para apagar, desligue **Guardar histórico** em Configurações (isso também apaga o arquivo) ou use **Apagar histórico…**.
- Nenhuma permissão especial é necessária. As notificações só são pedidas se você ligar algum dos alertas.

## Desempenho

O BarStats foi medido em cada configuração (CPU média, despertares por segundo e memória) e otimizado na versão 1.5.1.
Resumo num Mac com chip Apple:

| Configuração | CPU | Memória |
|---|---|---|
| Texto, sem animar, 10 s | 0,10% | ~14 MB |
| Texto, sem animar, 2 s | 0,43% | ~14 MB |
| Medidor, tudo animado, 2 s | 2 a 3% (era 10,9% na 1.5.0) | ~14 MB |

- Na primeira vez que o menu abre, a memória sobe cerca de 12 MB e fica assim: é custo fixo do macOS ao desenhar menus.
- Uma leitura de CPU, GPU, memória e rede custa cerca de 0,1 ms; a de temperatura, cerca de 5 ms; a lista de apps, 0,75 ms, e a leitura de rede por app (`nettop`), cerca de 15 ms fora da thread principal, só com o menu aberto.
- Animação a 12 quadros por segundo, curta e só quando o valor muda de forma visível.
- Para gastar o mínimo: estilo Texto, sem animações e intervalo maior.

Histórico (v2.0.0), medido em Apple silicon com 7 dias de dados sintéticos:

- Adicionar uma amostra custa 0,3 µs; montar a série de 24 horas dos gráficos, 0,1 ms.
- Gravar o arquivo custa no máximo cerca de 16 ms, a cada 5 minutos (cerca de 0,005% de CPU somado).
- Cerca de 1,1 MB de memória extra. Não há timer novo, e os gráficos só são desenhados quando o submenu Histórico abre.

Tabelas completas, método e o que foi testado e descartado em [docs/desempenho.md](docs/desempenho.md).

## Instalação

<img src="docs/icon.png" width="96" align="right" alt="Ícone do BarStats">

1. Baixe o `.zip` da [versão mais recente](https://github.com/mandriaza/BarStats/releases/latest) e descompacte.
2. Arraste o **BarStats.app** para a pasta Aplicativos (ou `~/Applications`).
3. O app é para Macs com **chip Apple** e **macOS 14 ou mais novo**.
4. Como ele não é notarizado pela Apple, o macOS bloqueia a primeira abertura. Tente abrir uma vez e depois vá em
   **Ajustes do Sistema › Privacidade e Segurança** e clique em **Abrir mesmo assim**.
5. Na primeira execução o BarStats já liga **Abrir ao iniciar o Mac**; desmarque no menu se não quiser.

Para mudar a posição na barra, segure **⌘ (Command)** e arraste o BarStats.

### Desinstalar

No menu do app, desmarque **Abrir ao iniciar o Mac** e clique em **Sair**. Depois apague o app, o LaunchAgent de reserva (se existir) e o histórico:

```sh
pkill -x BarStats || true
rm -rf ~/Applications/BarStats.app   # ou /Applications/BarStats.app
rm -f ~/Library/LaunchAgents/br.local.barstats.plist
rm -rf "$HOME/Library/Application Support/BarStats"   # histórico
```

## Compilar do código

Precisa só das **Command Line Tools** (`xcode-select --install`), sem Xcode.

```sh
./install.sh   # compila, copia para ~/Applications/BarStats.app e abre
./build.sh     # só compila: gera build/app.noindex/BarStats.app (assinado ad-hoc)
```

Para regerar o ícone e o banner, e medir o desempenho:

```sh
cat Tools/IconArt.swift Tools/make-icon.swift | swift - --preview docs/icon.png   # Resources/AppIcon.icns + prévia
cat Tools/IconArt.swift Tools/make-banner.swift | swift -                         # docs/banner.png
Tools/medir.sh                                                                    # CPU e memória por cenário
Tools/test-menu.sh                                                                # conteúdo do menu, nos dois idiomas, sem abrir janela
```

## Idiomas

A interface segue o idioma do macOS: inglês e português do Brasil por enquanto. Os textos ficam em `Resources/<idioma>.lproj/Localizable.strings`, e a chave é o texto em inglês. Para adicionar um idioma, copie `Resources/en.lproj` para uma nova pasta `<idioma>.lproj`, traduza os valores, inclua o idioma em `CFBundleLocalizations` no `Resources/Info.plist` e rode `Tools/check-strings.py`, que confere se todos os textos estão presentes e se os valores (`%d`, `%@`) batem.

## Como funciona

Swift puro com AppKit, sem dependências. O item da barra é um `NSStatusItem` com texto e imagens desenhadas na hora; o app roda como acessório (`LSUIElement`), sem Dock.

```
Sources/
├── App.swift          item da barra, menu, configurações, animação e início automático
├── AppActions.swift   encerrar e forçar o encerramento de apps com segurança
├── Metrics.swift      leituras de CPU, GPU, memória, pressão e rede
├── TopApps.swift      consumo por app (processos somados ao .app de origem)
├── Gauge.swift        desenho do mini medidor
├── History.swift      amostras a cada 10 s e o arquivo do histórico de 30 dias
├── HistoryChart.swift gráficos do histórico
├── Settings.swift     opções guardadas no UserDefaults
├── AlertPolicy.swift  regras dos alertas (pressão, CPU contínua, espaço livre)
├── Notifier.swift     notificações do macOS
├── Sensors.swift      temperaturas do chip, SSD e bateria (só leitura)
├── Addresses.swift    endereços locais (IP)
├── Bluetooth.swift    baterias Bluetooth
├── CLI.swift          modo --json
└── Localization.swift busca de textos L("...")
Resources/*.lproj      textos traduzidos
Tools/                 geradores do ícone e do banner, script de medição, conferência dos textos, teste do menu
```

De onde vêm os números:

- **CPU**: ticks de todos os núcleos (`host_processor_info`) entre duas leituras.
- **GPU**: `Device Utilization %` das estatísticas do `IOAccelerator` (a maior, se houver mais de uma GPU).
- **Memória usada**: como o Monitor de Atividade, memória de apps + wired + comprimida (`host_statistics64`).
- **Pressão**: `100 − kern.memorystatus_level`; a cor segue `kern.memorystatus_vm_pressure_level`.
- **Bateria**: porcentagem, estado e tempo restante vêm do `IOPowerSources`; saúde (capacidade máxima atual sobre a de fábrica, o mesmo número dos Ajustes do Sistema), ciclos e watts vêm do `AppleSmartBattery`. Em Mac sem bateria as linhas somem.
- **Bluetooth**: níveis de bateria que os dispositivos expõem ao macOS pelo IOKit; não precisa de permissão de Bluetooth.
- **Energia por app**: `ri_energy_nj` do `proc_pid_rusage` (v6), em nanojoules; a diferença entre duas leituras dividida pelo tempo dá os watts.
- **Disco**: bytes lidos e gravados do `IOBlockStorageDriver` (IOKit), somando os discos; por app, `ri_diskio_bytesread` e `ri_diskio_byteswritten` do `proc_pid_rusage`. O espaço livre é o `volumeAvailableCapacityForImportantUsage`, o mesmo "disponível" do Finder.
- **Temperaturas**: `Product` e eventos de temperatura dos serviços HID de sensores (página de uso `0xff00`, uso 5); sensores `tdie` para o chip, `NAND` para o SSD e `gas gauge battery` para a bateria. Valores fora de 0 a 130 °C são descartados.
- **Rede**: bytes recebidos e enviados das interfaces físicas `en*`, sem loopback nem VPN, para não contar o mesmo tráfego duas vezes.
- **Início automático**: `SMAppService.mainApp` (Ajustes do Sistema › Geral › Itens de Início); se o registro falhar, um LaunchAgent em `~/Library/LaunchAgents/br.local.barstats.plist`.
- **Histórico**: as leituras gerais, amostradas a cada 10 segundos e gravadas em `history.json` no máximo a cada 5 minutos; os períodos antigos ficam como médias em passos mais largos.

## Roteiro

- [ ] Animar o ponteiro com Core Animation, para o app não precisar acordar a cada quadro (experimento iniciado, veja [docs/desempenho.md](docs/desempenho.md)).
