#!/usr/bin/env bash
# 公共服务配置与 launchd 控制函数库（由 start-services.sh / restart-services.sh 加载）
# 托管服务：mcp / backend / front / nginx / ngrok

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
UID_NUM="$(id -u)"
LAUNCH_AGENTS_DIR="${HOME}/Library/LaunchAgents"

# 默认按依赖顺序操作：底层数据 -> 业务后端 -> 前端开发服 -> 反向代理 -> 公网隧道
ALL_SERVICES=(mcp backend front nginx ngrok)

NGINX_PREFIX="${ROOT_DIR}/specs/infra/nginx"
FRONT_DIR="${ROOT_DIR}/ai-finance-frontend"

WAIT_TIMEOUT_SEC="${WAIT_TIMEOUT_SEC:-20}"

log_info()  { printf '\033[34m[INFO]\033[0m  %s\n' "$*"; }
log_ok()    { printf '\033[32m[OK]\033[0m    %s\n' "$*"; }
log_warn()  { printf '\033[33m[WARN]\033[0m  %s\n' "$*"; }
log_error() { printf '\033[31m[ERROR]\033[0m %s\n' "$*" >&2; }

normalize_service_name() {
  local raw="$1"
  case "$raw" in
    mcp|finance-mcp)             echo "mcp" ;;
    backend|finance-backend)     echo "backend" ;;
    front|frontend|finance-front) echo "front" ;;
    nginx|finance-nginx)         echo "nginx" ;;
    ngrok|ngork|finance-ngrok)   echo "ngrok" ;;
    *)
      log_error "未知服务名: ${raw}（可选: mcp, backend, front, nginx, ngrok）"
      return 1
      ;;
  esac
}

service_label() {
  case "$1" in
    mcp)     echo "dev.local.finance-mcp" ;;
    backend) echo "dev.local.finance-backend" ;;
    front)   echo "dev.local.finance-front" ;;
    nginx)   echo "dev.local.finance-nginx" ;;
    ngrok)   echo "dev.local.finance-ngrok" ;;
  esac
}

service_source_plist() {
  case "$1" in
    mcp)     echo "${ROOT_DIR}/mcp-server-finance-data/infra/dev.local.finance-mcp.plist" ;;
    backend) echo "${ROOT_DIR}/ai-finance-backend/infra/dev.local.finance-backend.plist" ;;
    front)   echo "${ROOT_DIR}/specs/infra/dev.local.finance-front.plist" ;;
    nginx)   echo "${ROOT_DIR}/specs/infra/nginx/dev.local.finance-nginx.plist" ;;
    ngrok)   echo "${ROOT_DIR}/specs/infra/nginx/dev.local.finance-ngrok.plist" ;;
  esac
}

service_port() {
  case "$1" in
    mcp)     echo "8765" ;;
    backend) echo "8770" ;;
    front)   echo "5173" ;;
    nginx)   echo "8080" ;;
    ngrok)   echo "4040" ;;
  esac
}

service_health_url() {
  case "$1" in
    mcp)     echo "http://127.0.0.1:8765/healthz" ;;
    backend) echo "http://127.0.0.1:8770/api/v1/healthz" ;;
    front)   echo "http://127.0.0.1:5173/" ;;
    nginx)   echo "http://127.0.0.1:8080/healthz" ;;
    ngrok)   echo "http://127.0.0.1:4040/api/tunnels" ;;
  esac
}

service_log_hint() {
  case "$1" in
    mcp)     echo "${HOME}/Library/Logs/finance-data.err.log" ;;
    backend) echo "/tmp/finance-backend.err" ;;
    front)   echo "/tmp/finance-front.err" ;;
    nginx)   echo "/tmp/finance-nginx.err 或 ${NGINX_PREFIX}/logs/error.log" ;;
    ngrok)   echo "/tmp/finance-ngrok.err" ;;
  esac
}

find_nginx_bin() {
  if command -v nginx >/dev/null 2>&1; then
    command -v nginx
  elif [ -x /usr/local/opt/nginx/bin/nginx ]; then
    echo "/usr/local/opt/nginx/bin/nginx"
  elif [ -x /opt/homebrew/bin/nginx ]; then
    echo "/opt/homebrew/bin/nginx"
  else
    return 1
  fi
}

check_nginx_config() {
  local nginx_bin
  if ! nginx_bin="$(find_nginx_bin)"; then
    log_error "未找到 nginx 可执行文件，请先确认已安装 nginx"
    return 1
  fi
  mkdir -p "${NGINX_PREFIX}/logs" "${NGINX_PREFIX}/temp"
  log_info "校验 nginx 配置语法..."
  if ! "$nginx_bin" -p "${NGINX_PREFIX}" -c nginx.conf -t >/dev/null 2>&1; then
    log_error "nginx 配置校验失败，已中止操作，请检查详细报错："
    "$nginx_bin" -p "${NGINX_PREFIX}" -c nginx.conf -t || true
    return 1
  fi
  log_ok "nginx 配置校验通过"
}

build_frontend_dist() {
  log_info "构建前端静态产物 (npm run build)..."
  (cd "${FRONT_DIR}" && npm run build)
  log_ok "前端 dist 构建完成"
}

is_launchd_loaded() {
  local label="$1"
  launchctl print "gui/${UID_NUM}/${label}" >/dev/null 2>&1
}

is_port_listening() {
  local port="$1"
  lsof -nP -iTCP:"${port}" -sTCP:LISTEN >/dev/null 2>&1
}

ensure_plist_installed() {
  local svc="$1"
  local label src_plist dst_plist
  label="$(service_label "$svc")"
  src_plist="$(service_source_plist "$svc")"
  dst_plist="${LAUNCH_AGENTS_DIR}/${label}.plist"

  if [ ! -f "$src_plist" ]; then
    log_error "找不到服务 ${svc} 的源 plist: ${src_plist}"
    return 1
  fi

  mkdir -p "${LAUNCH_AGENTS_DIR}"
  if [ ! -f "$dst_plist" ] || ! cmp -s "$src_plist" "$dst_plist"; then
    cp "$src_plist" "$dst_plist"
    log_info "已同步 plist -> ${dst_plist}"
  fi
}

wait_service_ready() {
  local svc="$1"
  local port url deadline
  port="$(service_port "$svc")"
  url="$(service_health_url "$svc")"
  deadline=$(( $(date +%s) + WAIT_TIMEOUT_SEC ))

  while [ "$(date +%s)" -le "$deadline" ]; do
    if is_port_listening "$port"; then
      if [ "$svc" = "front" ]; then
        return 0
      fi
      if curl -fsS --max-time 2 "$url" >/dev/null 2>&1; then
        return 0
      fi
    fi
    sleep 1
  done

  return 1
}

start_one_service() {
  local svc="$1"
  local label dst_plist port
  label="$(service_label "$svc")"
  dst_plist="${LAUNCH_AGENTS_DIR}/${label}.plist"
  port="$(service_port "$svc")"

  if [ "$svc" = "nginx" ]; then
    check_nginx_config
  fi

  ensure_plist_installed "$svc"

  if is_launchd_loaded "$label"; then
    if is_port_listening "$port"; then
      log_ok "${svc} (${label}) 已在运行，端口 ${port} 正常监听"
      return 0
    fi
    log_info "拉起已加载的服务 ${svc} (${label})..."
    launchctl kickstart "gui/${UID_NUM}/${label}"
  else
    log_info "加载并启动服务 ${svc} (${label})..."
    launchctl bootstrap "gui/${UID_NUM}" "$dst_plist"
  fi

  if wait_service_ready "$svc"; then
    log_ok "${svc} 启动就绪 (127.0.0.1:${port})"
  else
    log_error "${svc} 启动超时（端口 ${port} 或健康检查未就绪），请查看日志: $(service_log_hint "$svc")"
    return 1
  fi
}

restart_one_service() {
  local svc="$1"
  local reload_nginx="${2:-false}"
  local label src_plist dst_plist port nginx_bin
  label="$(service_label "$svc")"
  src_plist="$(service_source_plist "$svc")"
  dst_plist="${LAUNCH_AGENTS_DIR}/${label}.plist"
  port="$(service_port "$svc")"

  if [ "$svc" = "nginx" ]; then
    check_nginx_config
    if [ "$reload_nginx" = "true" ] && is_port_listening "$port"; then
      nginx_bin="$(find_nginx_bin)"
      log_info "热重载 nginx 配置 (不断开现有连接)..."
      "$nginx_bin" -p "${NGINX_PREFIX}" -c nginx.conf -s reload
      log_ok "nginx 已热重载 (127.0.0.1:${port})"
      return 0
    fi
  fi

  if [ ! -f "$src_plist" ]; then
    log_error "找不到服务 ${svc} 的源 plist: ${src_plist}"
    return 1
  fi

  mkdir -p "${LAUNCH_AGENTS_DIR}"
  local plist_changed="false"
  if [ ! -f "$dst_plist" ] || ! cmp -s "$src_plist" "$dst_plist"; then
    cp "$src_plist" "$dst_plist"
    plist_changed="true"
    log_info "检测到 plist 变更，已同步 -> ${dst_plist}"
  fi

  if is_launchd_loaded "$label"; then
    if [ "$plist_changed" = "true" ]; then
      log_info "重新加载 plist 并重启 ${svc} (${label})..."
      launchctl bootout "gui/${UID_NUM}/${label}" 2>/dev/null || true
      sleep 1
      launchctl bootstrap "gui/${UID_NUM}" "$dst_plist"
    else
      log_info "重启服务 ${svc} (${label})..."
      launchctl kickstart -k "gui/${UID_NUM}/${label}"
    fi
  else
    log_info "服务未加载，执行 bootstrap 启动 ${svc} (${label})..."
    launchctl bootstrap "gui/${UID_NUM}" "$dst_plist"
  fi

  if wait_service_ready "$svc"; then
    log_ok "${svc} 重启就绪 (127.0.0.1:${port})"
  else
    log_error "${svc} 重启超时（端口 ${port} 或健康检查未就绪），请查看日志: $(service_log_hint "$svc")"
    return 1
  fi
}

print_summary() {
  local services=("$@")
  echo ""
  echo "================ 服务运行状态汇总 ================"
  printf "%-10s %-28s %-8s %s\n" "SERVICE" "LAUNCHD LABEL" "PORT" "STATUS"
  for svc in "${services[@]}"; do
    local label port status
    label="$(service_label "$svc")"
    port="$(service_port "$svc")"
    if is_port_listening "$port"; then
      status="RUNNING"
    else
      status="DOWN"
    fi
    printf "%-10s %-28s %-8s %s\n" "$svc" "$label" "$port" "$status"
  done

  if is_port_listening "4040"; then
    local ngrok_url
    ngrok_url="$(curl -fsS --max-time 2 http://127.0.0.1:4040/api/tunnels 2>/dev/null \
      | sed -n 's/.*"public_url":"\([^"]*\)".*/\1/p' | head -n 1 || true)"
    if [ -n "$ngrok_url" ]; then
      echo "--------------------------------------------------"
      echo "ngrok 公网地址: ${ngrok_url}"
    fi
  fi
  echo "=================================================="
}
