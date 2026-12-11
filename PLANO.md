# BarStats: plano

## Andamento

- **Feito:** v1.6.0 (2026-12-11): lista "Apps que mais usam rede" (nettop), captura no README.
- **Feito:** v1.7.0 (2026-12-11): disco (linha com leitura/gravação por segundo e espaço livre; lista "Apps que mais usam disco", de atividade, não de espaço). Falta captura da lista no README.
- **Feito:** v1.8.0 (2026-12-11): bateria (linha de estado + saúde e ciclos; some sem bateria) e lista "Apps que mais gastam energia" (watts da CPU por app). Testado só na tomada e com bateria cheia: os estados "carregando" e "na bateria" não foram vistos ao vivo. Faltam capturas de disco e energia no README.
- **Feito:** v1.9.0 (2026-12-11): alertas configuráveis (CPU alta contínua e pouco espaço livre, além da pressão), em Configurações › Alertas; regras testadas isoladamente (12 casos). Alerta de rede fora do normal ficou de fora (exige medir apps o tempo todo).
- **Próximo:** histórico (medir o custo antes), depois encerrar app pela lista.

## Ideias para depois (decididas em 2026-12-11, em ordem)

1. ~~Bateria e energia (v1.8.0)~~ feito.
2. ~~Alertas configuráveis (v1.9.0)~~ feito (CPU alta contínua e pouco espaço livre; o alerta de rede fora do normal ficou de fora).
3. **Histórico:** mini-gráfico das últimas horas no menu. Exige medir o tempo todo e muda a promessa de "não gasta nada fora do menu"; medir o custo antes. Candidato a 2.0.
4. **Encerrar app pela lista:** "Encerrar" e "Forçar encerramento" ao clicar num app, com confirmação.

## Evitar por ora

- **Temperatura e ventoinha:** depende de interfaces não oficiais, que quebram a cada macOS e variam por chip.
- **Latência, IP público, teste de velocidade:** exigem acessar a internet e contrariam "o app não acessa a internet nem envia nada". Só como opção desligada por padrão.

## Regras

- Versões pelo SemVer 2.0.0 (MAIOR.MENOR.CORREÇÃO). Push na main não é release; release = Info.plist + zip + tag + notas.
- A cada etapa, atualizar este arquivo e a nota de memória `projeto-barstats`.
