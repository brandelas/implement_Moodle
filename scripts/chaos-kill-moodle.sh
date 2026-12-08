#!/bin/bash
set -euo pipefail

# =============================================================================
# Chaos Experiment — Container Kill + Recovery (Aula 14, Lab 1A)
#
# Hipótese: após uma falha abrupta, o container volta a responder em < 30 s
# graças à restart policy (restart: unless-stopped) do docker-compose.yml.
#
# Uso:
#   bash scripts/chaos-kill-moodle.sh [SERVICO] [URL] [MODO]
#
#   SERVICO  serviço do compose a derrubar   (padrão: moodle)
#   URL      URL monitorada                  (padrão: http://127.0.0.1:8080/login/index.php)
#            Obs.: 127.0.0.1 em vez de "localhost" porque, neste Windows + Docker
#            Desktop, "localhost" resolve primeiro para ::1 (IPv6) e a requisição
#            fica sem resposta (curl: timeout com 0 bytes).
#   MODO     kill  -> docker kill no container (SIGKILL enviado pelo daemon)   [padrão]
#            crash -> encerra o processo principal (PID 1) de dentro do container,
#                     simulando um crash da aplicação
#
# Blast radius: somente o ambiente Docker local. Nenhum recurso AWS é tocado.
# =============================================================================

SERVICE="${1:-moodle}"
URL="${2:-http://127.0.0.1:8080/login/index.php}"
MODE="${3:-kill}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-${REPO_ROOT}/docker/docker-compose.yml}"

POLL_INTERVAL=2      # segundos entre consultas
TIMEOUT=180          # segundos até desistir
HYPOTHESIS_RTO=30    # meta da hipótese, em segundos

compose() {
    docker compose -f "${COMPOSE_FILE}" "$@"
}

# Retorna o código HTTP da URL ("000" se não houver resposta)
http_code() {
    curl -s -o /dev/null -w "%{http_code}" --max-time 5 "${URL}" || true
}

is_up() {
    [[ "$1" == "200" || "$1" == "303" ]]
}

now_ms() {
    date +%s%3N
}

container_state() {
    docker inspect -f '{{.State.Status}} (exit={{.State.ExitCode}}, restarts={{.RestartCount}})' "$1" 2>/dev/null || echo "desconhecido"
}

# -----------------------------------------------------------------------------
# 1. Pré-condições
# -----------------------------------------------------------------------------
CID="$(compose ps -q "${SERVICE}")"
if [[ -z "${CID}" ]]; then
    echo "[✗] Serviço '${SERVICE}' não está em execução. Suba com:"
    echo "    docker compose -f docker/docker-compose.yml up -d"
    exit 1
fi

code="$(http_code)"
if ! is_up "${code}"; then
    echo "[✗] ${URL} retornou HTTP ${code} antes do experimento (esperado 200 ou 303). Abortando."
    exit 1
fi

echo "== Chaos Experiment: ${MODE} do serviço '${SERVICE}' =="
echo "Container:        ${CID:0:12}"
echo "Restart policy:   $(docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' "${CID}")"
echo "Estado inicial:   $(container_state "${CID}") | HTTP ${code}"
echo "Hipótese:         volta a responder (200/303) em < ${HYPOTHESIS_RTO}s"
echo

# -----------------------------------------------------------------------------
# 2. Injeta a falha
# -----------------------------------------------------------------------------
FAIL_TIME="$(date +%H:%M:%S)"
T0="$(now_ms)"
echo "[!] Hora da falha: ${FAIL_TIME}"

case "${MODE}" in
    kill)
        docker kill "${CID}" > /dev/null
        ;;
    crash)
        # SIGTERM para o PID 1 (apache2 em foreground): o processo principal termina
        # sozinho, sem um "stop" registrado pelo Docker.
        compose exec -T "${SERVICE}" sh -c 'kill -TERM 1' || true
        ;;
    *)
        echo "[✗] Modo inválido: ${MODE} (use kill ou crash)"
        exit 1
        ;;
esac

# -----------------------------------------------------------------------------
# 3. Monitora até recuperar ou estourar o timeout
# -----------------------------------------------------------------------------
RECOVERED=false
while :; do
    sleep "${POLL_INTERVAL}"
    elapsed=$(( ( $(now_ms) - T0 ) / 1000 ))
    code="$(http_code)"
    echo "  $(date +%H:%M:%S) | +${elapsed}s | HTTP ${code} | container: $(container_state "${CID}")"
    if is_up "${code}"; then
        RECOVERED=true
        break
    fi
    if (( elapsed >= TIMEOUT )); then
        break
    fi
done

# -----------------------------------------------------------------------------
# 4. Resultado
# -----------------------------------------------------------------------------
echo
echo "== Resultado =="
echo "Hora da falha:        ${FAIL_TIME}"
if [[ "${RECOVERED}" == "true" ]]; then
    T1="$(now_ms)"
    RTO_MS=$(( T1 - T0 ))
    RTO="$(awk "BEGIN { printf \"%.1f\", ${RTO_MS} / 1000 }")"
    echo "Hora da recuperação:  $(date +%H:%M:%S)"
    echo "RTO medido:           ${RTO}s (resolução da medição: ${POLL_INTERVAL}s)"
    if (( RTO_MS < HYPOTHESIS_RTO * 1000 )); then
        echo "Hipótese (< ${HYPOTHESIS_RTO}s):     VALIDADA"
    else
        echo "Hipótese (< ${HYPOTHESIS_RTO}s):     REFUTADA (recuperou, mas acima da meta)"
    fi
    RESULT=0
else
    echo "Hora da recuperação:  — (sem recuperação automática em ${TIMEOUT}s)"
    echo "RTO medido:           > ${TIMEOUT}s"
    echo "Hipótese (< ${HYPOTHESIS_RTO}s):     REFUTADA"
    echo "Recuperação manual:   docker compose -f docker/docker-compose.yml up -d"
    RESULT=2
fi

echo
echo "== docker compose ps =="
compose ps
echo
echo "RestartCount (${SERVICE}): $(docker inspect -f '{{.RestartCount}}' "${CID}")"

exit "${RESULT}"
