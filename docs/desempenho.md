# Desempenho do BarStats

Tabela de referência do consumo de CPU e memória, para comparar antes e depois de cada otimização.

## Como medir

```bash
./build.sh && Tools/medir.sh        # 30 s por cenário
Tools/medir.sh 60                   # mais tempo por cenário, menos ruído
```

O script abre `build/BarStats.app` em cada configuração (as opções vão pela linha de comando, então
as preferências guardadas não mudam) e mede com `Tools/cput.swift`:

- **CPU**: % médio de um núcleo no período.
- **Despertares/s**: quantas vezes por segundo o app acorda o processador (pesa na bateria).
- **Memória**: footprint, o mesmo número da coluna "Memória" do Monitor de Atividade.

Cada linha é uma rodada única; variações de alguns décimos de ponto são ruído.

## Referência: versão 1.5.0 (antes das otimizações)

Medido em 2026-12-09, Mac com chip Apple, macOS 27.2, 30 s por cenário.

| Cenário | CPU | Despertares/s | Memória |
|---|---|---|---|
| Texto, sem animar, 10 s | 0,14% | 1,2 | 13,8 MB |
| Texto, sem animar, 2 s | 0,51% | 4,8 | 14,6 MB |
| Medidor, sem animações, 2 s | 0,63% | 5,0 | 13,6 MB |
| Texto, animando números, 2 s | 3,17% | 31,2 | 14,5 MB |
| Medidor, só números animados, 2 s | 4,15% | 26,4 | 13,6 MB |
| Medidor, só ponteiro animado, 2 s | 8,19% | 28,7 | 13,5 MB |
| Medidor, tudo animado, 2 s | 10,86% | 33,2 | 13,5 MB |
| Medidor, tudo animado, 1 s | 12,02% | 34,7 | 13,6 MB |
| App instalado (medidor, tudo animado, 2 s), aberto há 17 min | 10,64% | 34,7 | 25,7 MB |

Custo das leituras, por chamada: CPU, GPU, memória e rede juntas 0,10 ms; lista de apps do menu
0,75 ms (só com o menu aberto). A lista de rede por app roda o `nettop` a cada 2 s com o menu
aberto: cerca de 15 ms por leitura, fora da thread principal.

O que o perfil mostrou no pior cenário: cerca de 65% do tempo dos timers é o macOS atualizando o
item da barra a cada quadro da animação; montar o texto e desenhar o medidor é a menor parte.
Sem vazamento de memória (`leaks`: 0) e sem crescimento em 90 s animando.

## Versão 1.5.1 (depois das otimizações)

Medido em 2026-12-09, na mesma máquina. Cada cenário foi medido de 1 a 4 vezes, em rodadas de 20 a
30 s; onde houve mais de uma rodada, a tabela mostra a faixa. Parte das rodadas aconteceu com outros
processos de teste abertos, então os valores variam mais que os da referência. Vale refazer com
`Tools/medir.sh 60` numa máquina parada para ter números mais firmes.

| Cenário | CPU antes (1.5.0) | CPU depois (1.5.1) | Despertares/s depois |
|---|---|---|---|
| Texto, sem animar, 10 s | 0,14% | 0,10% | 0,6 |
| Texto, sem animar, 2 s | 0,51% | 0,43% | 5,2 |
| Medidor, sem animações, 2 s | 0,63% | 0,60% a 0,85% | 4,6 a 5,6 |
| Texto, animando números, 2 s | 3,17% | 1,39% a 3,17% | 14,2 a 17,4 |
| Medidor, só números animados, 2 s | 4,15% | 1,90% | 12,9 |
| Medidor, só ponteiro animado, 2 s | 8,19% | 2,49% a 4,09% | 14,0 a 17,9 |
| Medidor, tudo animado, 2 s | 10,86% | 2,06% a 2,92% | 9,6 a 17,4 |
| Medidor, tudo animado, 1 s | 12,02% | 1,64% a 5,33% | 12,4 a 26,9 |

Memória ao abrir: 13,8 a 14,9 MB, igual à 1.5.0.

O que mudou:

- A animação passou de 20 para 12 quadros por segundo, dura no máximo 0,6 s (antes 1,2 s) e só
  acontece quando o valor muda 3 pontos ou mais; mudanças menores são aplicadas direto.
- As linhas de detalhe do menu só são atualizadas com o menu aberto.
- O cache de ícones das listas de apps tem teto de 64 apps.

O que foi testado e descartado:

- **Cache das imagens do medidor**: sem ganho mensurável de CPU (2,54% contra 2,49% em "só
  ponteiro") e cerca de 1,5 MB a mais de memória.
- **Rasterizar os ícones das listas ou esvaziar o cache ao fechar o menu**: não libera memória; a
  rasterização ficou até um pouco pior.

Sobre a memória depois de abrir o menu: o app sobe cerca de 12 MB na primeira vez que qualquer menu
abre e fica assim. Num programa de teste, um menu só de texto, sem ícones, tem o mesmo salto; a
origem são tabelas de conversão de cor do macOS (ColorSync) criadas ao desenhar a janela do menu.
É custo fixo do sistema, fora do alcance do app. No app instalado isso é inferência (o tamanho do
salto e dos blocos de memória batem), não foi confirmado com rastro de pilha.

Não concluído: animar o ponteiro com Core Animation, para o app não acordar a cada quadro. O
experimento foi interrompido antes de dar resultado.

## Histórico (v2.0.0)

O histórico amostra CPU, GPU, memória, rede, disco e temperatura do chip a cada 10 s, também com o
menu fechado, e guarda até 7 dias em `~/Library/Application Support/BarStats/history.json`.

| Operação | Custo (Apple silicon) |
|---|---|
| Adicionar uma amostra | 0,3 µs |
| Montar a série de 24 h dos gráficos | 0,1 ms |
| Gravar o arquivo | cerca de 16 ms no máximo, a cada 5 min (≈0,005% de CPU somado) |
| Memória extra | cerca de 1,1 MB |
| Timer novo | nenhum |
| Desenhar os gráficos | só quando o submenu Histórico abre |

Método: dados sintéticos de 7 dias (amostras a cada 10 s, com as camadas de 10 s, 1 min e 10 min),
medindo cada operação isoladamente num Mac com chip Apple. Não é uma medição de uso real de uma
máquina ao longo de uma semana.

Limites conhecidos: os gráficos têm janela fixa de 24 h; o app mais ativo só é registrado quando a
lista de processos está sendo medida (menu aberto); o resumo de "pressão crítica" usa 80% como
limiar.

## Janela (v2.3.0)

A janela só existe aberta: fechada, o app segue como antes (0,41% de CPU parado, texto, 2 s). Aberta, ela tem
leituras próprias (a cada 2 s, sem mexer nas da barra) e só mede processos quando o painel mostra apps.

| Cenário (`Tools/medir.sh`, 20 s, janela atrás das outras) | CPU | Memória |
|---|---|---|
| Janela fechada | 0,41% | 20 MB |
| Visão geral | 2,2% | 53 MB |
| Painel CPU | 1,9% | 51 MB |
| Ajustes | 1,0% | 54 MB |

Lição: com as animações implícitas dos anéis e gráficos a Visão geral gastava 12% e fazia ~60 despertares/s
(redesenho contínuo); `.transaction { $0.animation = nil }` nos gráficos e sem `.animation` nos anéis levou a 2,2%.
Limite do método: janela coberta pode desenhar menos que uma à vista; conferir com a janela à vista (roteiro do dono).

## Comparação com o Stats (2026-12-19)

BarStats 2.6.0 (padrão, janela fechada) contra Stats 3.1.4 (instalado pelo Homebrew, configuração padrão, depois de pular a tela
de boas-vindas), no mesmo Mac (chip Apple M4, macOS 27.3), duas rodadas de 60 s lado a lado com `Tools/cput.swift`:

| App | CPU | Despertares/s | Memória |
|---|---|---|---|
| BarStats 2.6.0 | 0,59% e 0,66% | 5,9 e 5,3 | 14,0 e 14,2 MB |
| Stats 3.1.4 | 3,15% e 3,01% | 29,3 e 21,1 | 36,8 e 36,7 MB |

Ressalvas: o Stats padrão liga mais módulos na barra (CPU, GPU, memória, disco, rede, bateria, sensores, Bluetooth e relógio) que o
BarStats padrão (CPU, GPU, pressão e rede), então a comparação mostra o custo de cada app **como vem de fábrica**, não do mesmo conjunto
de dados. Outras janelas e sessões estavam abertas no Mac durante a medição (ruído de alguns décimos).
