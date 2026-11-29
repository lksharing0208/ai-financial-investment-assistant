#!/usr/bin/env bash
# 将 skills/* 打成「内含顶层同名文件夹」的 zip，供 ChatGPT / Claude 上传
# Windows Git Bash 常无 zip 命令：自动回退 PowerShell 或 Python
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
DIST="$ROOT/dist"
mkdir -p "$DIST"

pack_one() {
  local name="$1"
  local out="$DIST/${name}.zip"
  rm -f "$out"

  if command -v zip >/dev/null 2>&1; then
    ( cd "$ROOT/skills" && zip -r "$out" "$name" -x "*.DS_Store" -x "*/__pycache__/*" )
    return
  fi

  # PowerShell Compress-Archive（Windows）
  if command -v powershell.exe >/dev/null 2>&1; then
    local skills_win dist_win
    skills_win="$(cygpath -w "$ROOT/skills" 2>/dev/null || echo "$ROOT/skills")"
    dist_win="$(cygpath -w "$out" 2>/dev/null || echo "$out")"
    # Compress-Archive 压缩的是 folder 内容时结构可能不对；改为压缩整个 name 目录
    powershell.exe -NoProfile -Command \
      "Compress-Archive -Path (Join-Path '$skills_win' '$name') -DestinationPath '$dist_win' -Force" \
      && return
  fi

  # Python 标准库
  if command -v python >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1; then
    local py
    py="$(command -v python3 2>/dev/null || command -v python)"
    "$py" - <<PY
import os, zipfile
root = r'''$ROOT/skills'''
name = r'''$name'''
out = r'''$out'''
base = os.path.join(root, name)
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for dirpath, _, files in os.walk(base):
        for f in files:
            if f == '.DS_Store' or '__pycache__' in dirpath:
                continue
            full = os.path.join(dirpath, f)
            rel = os.path.relpath(full, root)
            z.write(full, rel.replace('\\\\', '/'))
print('python packed', out)
PY
    return
  fi

  echo "ERROR: 未找到 zip / powershell / python，请安装其一后重试。" >&2
  echo "  建议: 安装 Python 后执行本脚本，或在资源管理器中手动压缩 skills/$name 文件夹。" >&2
  exit 1
}

for dir in "$ROOT"/skills/*/; do
  [ -d "$dir" ] || continue
  name="$(basename "$dir")"
  if [ ! -f "$dir/SKILL.md" ]; then
    echo "skip $name (no SKILL.md)"
    continue
  fi
  pack_one "$name"
  echo "packed $DIST/${name}.zip"
done

echo "Done. Upload each zip under dist/ (zip 内顶层必须是与 skill 同名的文件夹)。"
