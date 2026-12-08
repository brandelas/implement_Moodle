# Chaos Experiment — Container Kill + Recovery (Moodle local)

> Aula 14 — Disaster Simulation (Lab 1A). Experimento executado em 08/12/2026, no ambiente Docker local.

## 1. Objetivo

Verificar se o serviço `moodle` do ambiente local (`docker/docker-compose.yml`) se recupera sozinho depois de uma falha abrupta do container e medir o tempo de recuperação (RTO).

## 2. Hipótese

> Se o container `moodle` for morto com `docker kill`, a restart policy `restart: unless-stopped` vai reiniciá-lo e a página `/login/index.php` voltará a responder HTTP 200/303 em **menos de 30 segundos**.

## 3. Blast radius

- **Somente o ambiente Docker local** (Windows 11 + Docker Desktop 29.3.1 sobre WSL2).
- Serviço alvo: `moodle`. O `db` (PostgreSQL) não foi tocado de propósito.
- Nenhum recurso AWS envolvido.
- **Efeito colateral real:** o travamento descrito abaixo atingiu o Docker Desktop e o WSL2 inteiros, derrubando também os containers de outro projeto que rodavam na mesma máquina.

## 4. Método

Script: [`scripts/chaos-kill-moodle.sh`](../scripts/chaos-kill-moodle.sh)

```bash
# Pré-condição: ambiente no ar e /login/index.php respondendo 200/303
docker compose -f docker/docker-compose.yml ps

# Experimento (padrões: serviço moodle, URL http://127.0.0.1:8080/login/index.php, modo kill)
bash scripts/chaos-kill-moodle.sh
```

O script:

1. confere se a URL responde 200/303 antes de começar;
2. registra a hora da falha e executa `docker kill` no container retornado por `docker compose -f docker/docker-compose.yml ps -q moodle`;
3. consulta a URL a cada 2 s até receber 200/303 ou atingir 180 s;
4. imprime hora da falha, hora da recuperação, RTO e se a hipótese foi validada;
5. mostra `docker compose ps` e o `RestartCount` do container.

Recuperação manual (quando não houve recuperação automática):

```bash
docker compose -f docker/docker-compose.yml up -d
# e consulta de /login/index.php a cada 2 s até HTTP 200
```

## 5. Resultados

| Métrica | Valor medido |
|---|---|
| Estado inicial | `running`, `restarts=0`, HTTP 200, restart policy `unless-stopped` |
| Hora da falha (`docker kill`) | 13:06:06 |
| Recuperação automática | **Não houve** |
| RTO automático | — (o script não chegou a medir: o `docker kill` não retornou) |
| Hipótese (< 30 s) validada? | **Não — REFUTADA** |
| Início da recuperação manual (`docker compose up -d`) | 14:13:30 |
| Hora da recuperação (HTTP 200) | 14:13:38 |
| MTTR manual (`up -d` → HTTP 200) | **8,0 s** |
| Indisponibilidade total do Moodle | 13:06:06 → 14:13:38 = **67 min 32 s** |
| `RestartCount` do `moodle` após a recuperação | 0 |

### Linha do tempo

| Hora | Evento |
|---|---|
| 13:06:06 | `docker kill` enviado. O Moodle para de responder (HTTP 000), mas o comando `docker kill` **não retorna**. |
| 13:12:11 | `docker ps` ainda mostra `docker-moodle-1 Up 44 hours`; `docker inspect` e `docker info` estouram o timeout de 15 s; `docker top` não lista processos. |
| 13:27:15 | Última checagem antes de intervir: `docker kill` ainda pendurado, HTTP 000. |
| 13:27:32 | `docker desktop restart`: o Docker Desktop para, mas não volta. O `docker kill` pendente só então termina, com erro: `error during connect: Post ".../containers/224144f06943.../kill": EOF`. |
| 13:35:40 | Log do Docker Desktop: `engine linux/wsl failed to start … DockerDesktop/Wsl/CommandTimedOut`. |
| 13:53:18 | `wsl --shutdown` (e depois `wsl --shutdown --force`) ficam travados. |
| 13:59:45 | Com o `wslservice` encerrado em um PowerShell de administrador, o `wsl --shutdown` termina com `Wsl/RPC_S_CALL_FAILED`. O processo `vmmem` da VM antiga não pôde ser encerrado (acesso negado). Docker Desktop reaberto. |
| ~14:10 | Engine do Docker volta a responder (sem reiniciar o Windows). O `db` sobe sozinho; o `moodle` fica `Exited (255)` com `restarts=0`. |
| 14:13:30 | `docker compose up -d`. |
| 14:13:38 | `/login/index.php` responde HTTP 200. |

## 6. Observações

- **A restart policy não foi o que falhou primeiro.** O `docker kill` em si travou: o processo do Moodle morreu, mas o daemon (dentro da VM do WSL2) não concluiu a transição de estado do container, e todo comando que tocava esse container passou a travar.
- **Depois que o daemon voltou, o `unless-stopped` também não religou o `moodle`.** O `db`, que não tinha sido parado, voltou sozinho; o `moodle` permaneceu `Exited (255)` com `RestartCount=0`. Ou seja, o Docker tratou o `docker kill` como parada manual, e nesse caso o `unless-stopped` não reinicia o container.
- **`localhost` × `127.0.0.1`:** neste Windows, `http://localhost:8080` resolve primeiro para `::1` (IPv6) e o curl espera 10 s sem receber nenhum byte, enquanto `http://127.0.0.1:8080` responde em ~0,05 s. Por isso o script usa `127.0.0.1` como padrão. Sem esse ajuste, o monitoramento mediria timeouts e não a disponibilidade real.
- Quando o Docker estava saudável, a recuperação manual foi rápida (8,0 s), porque a imagem já estava construída e o banco estava `healthy`.

## 7. Aprendizados

1. `docker kill` não simula um crash da aplicação do ponto de vista da restart policy: para o Docker, é uma parada manual.
2. O RTO real foi dominado pela plataforma (Docker Desktop/WSL2), não pela aplicação: 67 min de indisponibilidade contra 8 s de recuperação quando a plataforma estava saudável.
3. O monitoramento precisa ter timeout em **todos** os comandos (curl, `docker inspect`), senão o próprio instrumento de medição trava junto com o sistema.
4. No ambiente local não há redundância: um único host Docker é um ponto único de falha.

## 8. Próximos passos

- Repetir o experimento simulando um crash do processo principal (`bash scripts/chaos-kill-moodle.sh moodle http://127.0.0.1:8080/login/index.php crash`), para observar o `unless-stopped` agindo de fato.
- Adicionar `healthcheck` ao serviço `moodle` no `docker-compose.yml`, para que o estado `unhealthy` seja visível no `docker compose ps`.
- Envolver as chamadas `docker` do script em `timeout`, para que um travamento do daemon seja reportado como falha em vez de bloquear o experimento.
- Avaliar o mesmo experimento na EC2 (systemd + Docker Engine nativo), onde o daemon não depende do WSL2.
