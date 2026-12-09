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
0,75 ms (só com o menu aberto).

O que o perfil mostrou no pior cenário: cerca de 65% do tempo dos timers é o macOS atualizando o
item da barra a cada quadro da animação; montar o texto e desenhar o medidor é a menor parte.
Sem vazamento de memória (`leaks`: 0) e sem crescimento em 90 s animando.
