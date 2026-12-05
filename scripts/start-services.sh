#!/usr/bin/env bash
# 一键启动金融助手全部/指定服务（基于 macOS launchd）
# 包含服务：mcp (8765) -> backend (8770) -> front (5173) -> nginx (8080) -> ngrok (4040->8080)
#
# 用法：
#   ./scripts/start-services.sh                        # 按依赖顺序启动全部 5 个服务
#   ./scripts/start-services.sh mcp backend            # 仅启动指定服务
#   ./scripts/start-services.sh --build-front          # 先构建前端 dist，再启动全部服务
#   ./scripts/start-services.sh -h | --help            # 查看帮助

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./_services_common.sh
source "${SCRIPT_DIR}/_services_common.sh"

BUILD_FRONT="false"
TARGET_SERVICES=()

usage() {
  cat <<'EOF'
用法: start-services.sh [选项] [服务名...]

服务名（可多选，默认按依赖顺序启动全部）：
  mcp       MCP 金融数据服务 (dev.local.finance-mcp, 127.0.0.1:8765)
  backend   业务后端 FastAPI (dev.local.finance-backend, 127.0.0.1:8770)
  front     前端 Vite 开发服 (dev.local.finance-front, 127.0.0.1:5173)
  nginx     Nginx 反向代理   (dev.local.finance-nginx, 127.0.0.1:8080)
  ngrok     ngrok 公网隧道   (dev.local.finance-ngrok, 4040 -> 8080)

选项：
  --build-front   启动前执行前端 npm run build（更新 nginx 8080 服务的 dist/）
  -h, --help      显示帮助信息

环境变量：
  WAIT_TIMEOUT_SEC  单个服务等待就绪超时秒数（默认 20）
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --build-front)
      BUILD_FRONT="true"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      log_error "未知参数: $1"
      usage
      exit 2
      ;;
    *)
      TARGET_SERVICES+=("$(normalize_service_name "$1")")
      shift
      ;;
  esac
done

if [ ${#TARGET_SERVICES[@]} -eq 0 ]; then
  TARGET_SERVICES=("${ALL_SERVICES[@]}")
fi

if [ "$BUILD_FRONT" = "true" ]; then
  build_frontend_dist
fi

FAILED=0
for svc in "${TARGET_SERVICES[@]}"; do
  if ! start_one_service "$svc"; then
    FAILED=1
  fi
done

print_summary "${TARGET_SERVICES[@]}"
exit "$FAILED"
