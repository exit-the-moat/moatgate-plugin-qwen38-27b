#!/bin/bash
set -euo pipefail

# Container-aware launcher for Qwen 3.8 27B DFlash2.
# Works inside the Moatgate TT container (skips nested podman & locks) and on host systemd.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IN_CONTAINER=0
if [[ -f /run/.containerenv || -f /.dockerenv ]]; then
  IN_CONTAINER=1
fi

CARDS="${MOATGATE_CARDS:-${TT_VISIBLE_DEVICES:-0}}"
PORT="${MOATGATE_BACKEND_PORT:-8096}"
QWEN38_ROOT="${QWEN38_27B_ROOT:-${SCRIPT_DIR}/engine}"

MODEL_DIR=""
DF2_DIR=""
if [[ -n "${MOATGATE_MODEL_PATHS:-}" ]]; then
  IFS=':' read -r -a MPATHS <<< "$MOATGATE_MODEL_PATHS"
  for p in "${MPATHS[@]}"; do
    [[ -d "$p" ]] || continue
    low="${p,,}"
    if [[ "$low" == *"dflash"* ]]; then
      DF2_DIR="$p"
    else
      MODEL_DIR="$p"
    fi
  done
fi
if [[ -z "$MODEL_DIR" ]]; then
  for cand in \
    "${MOATGATE_WEIGHTS_DIR:-}" \
    "${QWEN38_MODEL_DIR:-}" \
    "${MOATGATE_MODELS_DIR:-/data/models/hf}/Qwen/Qwen3.8-27B@main"; do
    [[ -n "$cand" && -d "$cand" ]] && { MODEL_DIR="$cand"; break; }
  done
fi
if [[ -z "$MODEL_DIR" || ! -d "$MODEL_DIR" ]]; then
  echo "Qwen 3.8 27B weights not found in MOATGATE_MODEL_PATHS; download weights first" >&2
  exit 3
fi

SERVER_PY=""
for cand in \
  "${SCRIPT_DIR}/adapter/df_server.py" \
  "${QWEN38_ROOT}/qwen36/ep2_dflash/df_server.py" \
  "${QWEN38_ROOT}/bestdf/src/df_server.py" \
  "${QWEN38_ROOT}/serve/df_server.py"; do
  [[ -f "$cand" ]] && { SERVER_PY="$cand"; break; }
done

CHILD_PID=""
CHILD_RC=1
STOP_SIGNALLED=0
CLEANED=0
on_signal() {
  STOP_SIGNALLED=1
  cleanup 0
  exit "$CHILD_RC"
}
cleanup() {
  local exit_rc="${1:-$?}"
  if [[ "$CLEANED" -eq 1 ]]; then return; fi
  CLEANED=1
  trap - TERM INT EXIT
  local clean=0
  if [[ "$STOP_SIGNALLED" -eq 1 ]]; then
    if [[ -n "$CHILD_PID" ]] && kill -0 "$CHILD_PID" 2>/dev/null; then
      kill -TERM "$CHILD_PID" 2>/dev/null || true
      CHILD_RC=0
      wait "$CHILD_PID" 2>/dev/null || CHILD_RC=$?
      if [[ "$CHILD_RC" -eq 0 ]]; then
        clean=1
      fi
    elif [[ "$CHILD_RC" -eq 0 ]]; then
      clean=1
    fi
  elif [[ "$exit_rc" -eq 0 && "$CHILD_RC" -eq 0 ]]; then
    clean=1
  fi
  if [[ "$clean" -eq 1 ]]; then
    echo "MOATGATE_CLOSED"
  fi
}
trap on_signal TERM INT
trap 'cleanup $?' EXIT

TT_HOME="${TT_METAL_HOME:-/home/container_app_user/tt-metal}"
CACHE_DIR="${MOATGATE_CACHE_DIR:-/data/cache/qwen38-27b}"
mkdir -p "$CACHE_DIR"

if [[ "$IN_CONTAINER" -eq 1 ]]; then
  if [[ -z "$SERVER_PY" ]]; then
    echo "Qwen 3.8 27B DFlash2 server script not found under ${QWEN38_ROOT} (set QWEN38_27B_ROOT or MOATGATE_QWEN38_CMD)" >&2
    exit 3
  fi
  unset LD_LIBRARY_PATH || true
  if [[ -f "${PYTHON_ENV_DIR:-$TT_HOME/python_env}/bin/activate" ]]; then
    # shellcheck disable=SC1091
    source "${PYTHON_ENV_DIR:-$TT_HOME/python_env}/bin/activate"
  elif [[ -f /opt/venv/bin/activate ]]; then
    # shellcheck disable=SC1091
    source /opt/venv/bin/activate
  fi
  export TT_METAL_HOME="$TT_HOME"
  export ARCH_NAME=blackhole
  export TT_VISIBLE_DEVICES="$CARDS"
  export TT_METAL_CACHE="${CACHE_DIR}/jit"
  export TT_METAL_LOGS_PATH="${CACHE_DIR}/logs"
  export QWEN38_MODEL_DIR="$MODEL_DIR"
  export QWEN38_DF2_DIR="$DF2_DIR"
  export HF_MODEL="$MODEL_DIR"
  [[ -n "$DF2_DIR" ]] && export DF_DRAFT="$DF2_DIR"
  export SERVE_HOST="127.0.0.1"
  export SERVE_PORT="$PORT"
  export DF_PORT="$PORT"
  export PYTHONPATH="${TT_HOME}:${TT_HOME}/ttnn:${QWEN38_ROOT}:${QWEN38_ROOT}/qwen36:${QWEN38_ROOT}/qwen36/ep2_dflash"
  python3 -u "$SERVER_PY" &
  CHILD_PID=$!
  CHILD_RC=0
  wait "$CHILD_PID" || CHILD_RC=$?
  CHILD_PID=""
  exit "$CHILD_RC"
fi

if [[ -z "$SERVER_PY" ]]; then
  echo "Qwen 3.8 27B DFlash2 server script not found under ${QWEN38_ROOT} (set QWEN38_27B_ROOT or MOATGATE_QWEN38_CMD)" >&2
  exit 3
fi

IMG="ghcr.io/tenstorrent/tt-inference-server/vllm-tt-metal-src-release-ubuntu-22.04-amd64:0.20.0-de59f8a-03fa3af"
Q_DIR="${TT_HOME}/models/demos/blackhole/qwen36"
podman run --rm --name "moatgate-qwen38-${PORT}" --network=host \
  --device /dev/tenstorrent --security-opt=label=disable --ipc=host \
  -v /dev/hugepages-1G:/dev/hugepages-1G \
  -v "${QWEN38_ROOT}/qwen36:${Q_DIR}:ro" \
  -v "${MODEL_DIR}:/models/qwen38-bf16:ro" \
  ${DF2_DIR:+-v "${DF2_DIR}:/models/qwen38-dflash2:ro"} \
  -v "${CACHE_DIR}:/cache" \
  -e "ARCH_NAME=blackhole" \
  -e "TT_VISIBLE_DEVICES=${CARDS}" \
  -e "HF_MODEL=/models/qwen38-bf16" \
  -e "DF_DRAFT=/models/qwen38-dflash2" \
  -e "DF_PORT=${PORT}" \
  -e "SERVE_HOST=127.0.0.1" \
  -e "SERVE_PORT=${PORT}" \
  -e "TT_METAL_CACHE=/cache/jit" \
  -w "${TT_HOME}" --entrypoint /bin/bash "$IMG" -c \
  "source \"\$PYTHON_ENV_DIR/bin/activate\" && export PYTHONPATH=${TT_HOME}:\$PYTHONPATH && exec python3 -u ${Q_DIR}/ep2_dflash/df_server.py" &
CHILD_PID=$!
CHILD_RC=0
wait "$CHILD_PID" || CHILD_RC=$?
CHILD_PID=""
exit "$CHILD_RC"
