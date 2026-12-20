#!/bin/sh
# Modes:
#   loop [reanchor run args...]   run one round every REANCHOR_INTERVAL
#                                 seconds (default 1200, start-to-start),
#                                 after REANCHOR_START_DELAY seconds.
#   <anything else>               passed through to reanchor.py unchanged,
#                                 e.g. probe / regions / fingerprint / run.
set -u

if [ "$(id -u)" = "0" ]; then
  mkdir -p /data
  chown reanchor:reanchor /data 2>/dev/null || true
  exec gosu reanchor /usr/local/bin/entrypoint.sh "$@"
fi

if [ "${1:-}" != "loop" ]; then
  exec python3 /app/reanchor.py "$@"
fi
shift

interval="${REANCHOR_INTERVAL:-1200}"
delay="${REANCHOR_START_DELAY:-0}"

# Forward SIGTERM to the round in progress so `docker stop` is clean.
child=""
term() {
  if [ -n "$child" ]; then
    kill -TERM "$child" 2>/dev/null || true
  fi
  exit 0
}
trap term TERM INT

if [ "$delay" -gt 0 ] 2>/dev/null; then
  echo "[entrypoint] start delay ${delay}s"
  sleep "$delay" &
  child=$!
  wait "$child" || true
  child=""
fi

while true; do
  start=$(date +%s)
  touch /data/.heartbeat 2>/dev/null || true
  python3 /app/reanchor.py run "$@" &
  child=$!
  wait "$child"
  rc=$?
  child=""
  touch /data/.heartbeat 2>/dev/null || true
  elapsed=$(( $(date +%s) - start ))
  remain=$(( interval - elapsed ))
  echo "[entrypoint] round finished rc=${rc} elapsed=${elapsed}s next_in=$([ "$remain" -gt 0 ] && echo "$remain" || echo 0)s"
  if [ "$remain" -gt 0 ]; then
    sleep "$remain" &
    child=$!
    wait "$child" || true
    child=""
  fi
done
