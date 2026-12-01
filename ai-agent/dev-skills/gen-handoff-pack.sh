#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
WORKBENCH_ROOT="$(printenv AI_SOFTWARE_WORKBENCH_ROOT || true)"
if [[ -z "$WORKBENCH_ROOT" ]]; then
  WORKBENCH_ROOT="$(dirname "$PROJECT_ROOT")/ai-software-workbench"
fi
BUILDER="$WORKBENCH_ROOT/scripts/build_handoff.py"

if [[ ! -f "$BUILDER" ]]; then
  echo "ERROR: 找不到工作台 handoff builder：$BUILDER" >&2
  echo "请设置 AI_SOFTWARE_WORKBENCH_ROOT 指向 ai-software-workbench 仓库。" >&2
  exit 2
fi

PYTHON_BIN="$(command -v python3 || command -v python || true)"
if [[ -z "$PYTHON_BIN" ]]; then
  echo "ERROR: 需要 Python 3。" >&2
  exit 2
fi

exec "$PYTHON_BIN" "$BUILDER" --project-root "$PROJECT_ROOT" "$@"
