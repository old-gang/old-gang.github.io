#!/usr/bin/env bash
#
# 把 VitePress 构建产物通过 rsync 上传到自己的服务器。
#
# 用法：
#   cp deploy.config.example.sh deploy.config.sh   # 首次使用，先填好服务器信息
#   npm run deploy                                 # 或 ./deploy.sh
#
# 环境变量可以覆盖 deploy.config.sh 里的任意配置，例如临时换服务器：
#   REMOTE_HOST=1.2.3.4 ./deploy.sh
#
# 也可以用 RSYNC_BIN=/path/to/rsync 手动指定 rsync 可执行文件，跳过自动探测。
#
# 每次运行的完整输出都会写入项目根目录的 deploy.log（覆盖上一次），
# 出问题时直接看这个文件，不用回翻终端历史。

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CONFIG_FILE="$SCRIPT_DIR/deploy.config.sh"
LOG_FILE="$SCRIPT_DIR/deploy.log"
LOCAL_BUILD_DIR="docs/.vitepress/dist"

# macOS 自带的 rsync 其实是 openrsync，处理中文路径和 --delete 时容易出错，
# 所以优先用 Homebrew 装的 GNU rsync 3.x，实在找不到才回退。
GNU_RSYNC_CANDIDATES=(
  /opt/homebrew/bin/rsync   # Apple Silicon 上的 Homebrew
  /usr/local/bin/rsync      # Intel Mac 上的 Homebrew
)

load_deploy_config() {
  if [ ! -f "$CONFIG_FILE" ]; then
    echo "❌ 找不到部署配置：$CONFIG_FILE"
    echo "   请先执行：cp deploy.config.example.sh deploy.config.sh 并填写服务器信息。"
    exit 1
  fi

  # 先记下调用时传入的环境变量，source 之后再用它们覆盖配置文件里的同名值，
  # 这样 `REMOTE_HOST=1.2.3.4 ./deploy.sh` 这种临时覆盖才生效。
  local env_remote_user="${REMOTE_USER:-}"
  local env_remote_host="${REMOTE_HOST:-}"
  local env_remote_port="${REMOTE_PORT:-}"
  local env_remote_path="${REMOTE_PATH:-}"
  local env_site_url="${SITE_URL:-}"
  local env_remote_reload_command="${REMOTE_RELOAD_COMMAND:-}"

  # shellcheck source=/dev/null
  source "$CONFIG_FILE"

  REMOTE_USER="${env_remote_user:-${REMOTE_USER:-root}}"
  REMOTE_HOST="${env_remote_host:-${REMOTE_HOST:-}}"
  REMOTE_PORT="${env_remote_port:-${REMOTE_PORT:-22}}"
  REMOTE_PATH="${env_remote_path:-${REMOTE_PATH:-/www/blog}}"
  SITE_URL="${env_site_url:-${SITE_URL:-}}"
  REMOTE_RELOAD_COMMAND="${env_remote_reload_command:-${REMOTE_RELOAD_COMMAND:-}}"

  if [ -z "$REMOTE_HOST" ]; then
    echo "❌ 没有配置 REMOTE_HOST，请在 deploy.config.sh 里填写服务器地址。"
    exit 1
  fi
}

# 判断一个 rsync 可执行文件是不是 GNU rsync 3.x 及以上。
# 系统自带的 openrsync 首行是 "openrsync: protocol version 29"，不会匹配。
is_gnu_rsync() {
  local candidate="$1"
  local version_line

  [ -x "$candidate" ] || return 1
  version_line="$("$candidate" --version 2>/dev/null | head -n 1 || true)"

  case "$version_line" in
    *"version 3."*) return 0 ;;
    *) return 1 ;;
  esac
}

select_rsync_command() {
  local candidate

  if [ -n "${RSYNC_BIN:-}" ]; then
    if is_gnu_rsync "$RSYNC_BIN"; then
      RSYNC_COMMAND="$RSYNC_BIN"
      echo "🧰 使用手动指定的 rsync：$RSYNC_COMMAND"
      return
    fi
    echo "⚠️  RSYNC_BIN 指向的 $RSYNC_BIN 不是 GNU rsync 3.x，改为自动探测。"
  fi

  for candidate in "${GNU_RSYNC_CANDIDATES[@]}"; do
    if is_gnu_rsync "$candidate"; then
      RSYNC_COMMAND="$candidate"
      echo "🧰 使用 GNU rsync：$RSYNC_COMMAND"
      return
    fi
  done

  candidate="$(command -v rsync 2>/dev/null || true)"
  if [ -z "$candidate" ]; then
    echo "❌ 找不到 rsync，请先安装：brew install rsync"
    exit 1
  fi

  RSYNC_COMMAND="$candidate"
  echo "⚠️  没有找到 GNU rsync 3.x，本次回退到系统自带的 rsync：$RSYNC_COMMAND"
  echo "   它处理中文路径（如 images/typora剪切板图片路径/）和 --delete 时可能报错，"
  echo "   建议执行一次：brew install rsync"
}

build_site() {
  echo "🔨 开始构建 VitePress ..."
  npm run build

  if [ ! -f "$LOCAL_BUILD_DIR/index.html" ]; then
    echo "❌ 构建产物不存在：$LOCAL_BUILD_DIR/index.html"
    exit 1
  fi
}

# rsync 的退出码含义，失败时直接给出可以照着做的提示。
explain_rsync_exit_code() {
  case "$1" in
    10) echo "   10 = 连接服务器失败，检查 REMOTE_HOST / REMOTE_PORT 和服务器网络。" ;;
    11) echo "   11 = 服务器磁盘空间不足。" ;;
    12) echo "   12 = ssh 协议出错，检查 REMOTE_PORT 是否是正确的 sshd 端口。" ;;
    20) echo "   20 = 被信号中断。" ;;
    22) echo "   22 = rsync 参数不合法。" ;;
    23) echo "   23 = 部分文件传输出错，服务器上现在是新老文件混杂的状态，往上翻找 error 行。" ;;
    24) echo "   24 = 传输途中有文件消失，通常是构建产物被并发改写，重新部署一次即可。" ;;
    30) echo "   30 = 服务器上的 rsync 拒绝写入或找不到目标目录，检查 $REMOTE_PATH 是否存在及其权限。" ;;
    31) echo "   31 = 服务器上的 rsync 不支持本次改动，可能是远端 rsync 版本过旧。" ;;
    35) echo "   35 = 服务器端超时。" ;;
    255) echo "   255 = ssh 连接失败（网络不通、端口不对或密钥被拒），先手动 ssh 试一次。" ;;
    *) echo "   $1 = 详见上方 rsync 输出里的 error 行。" ;;
  esac
}

run_upload() {
  local rsync_exit_code=0

  echo "📦 上传 $LOCAL_BUILD_DIR/ → $REMOTE_USER@$REMOTE_HOST:$REMOTE_PATH/"

  # --delete 让服务器上的文件和本地构建产物完全一致，会删掉已废弃的旧页面。
  # 重复部署时 rsync 只传有变化的文件，第二次开始很快。
  "$RSYNC_COMMAND" -avz --delete \
    --human-readable \
    -e "ssh -p $REMOTE_PORT" \
    "$LOCAL_BUILD_DIR/" \
    "$REMOTE_USER@$REMOTE_HOST:$REMOTE_PATH/" || rsync_exit_code=$?

  if [ "$rsync_exit_code" -ne 0 ]; then
    echo ""
    echo "❌ 上传失败（rsync 退出码 $rsync_exit_code），文件没有完整同步到服务器。"
    explain_rsync_exit_code "$rsync_exit_code"
    echo "   已跳过后续步骤，线上仍是上一次部署的完整版本，修好后重新执行 npm run deploy。"
    exit "$rsync_exit_code"
  fi

  echo "✅ 文件上传完成"
}

reload_remote_server() {
  local reload_exit_code=0

  echo "🔄 在服务器执行：$REMOTE_RELOAD_COMMAND"
  ssh -p "$REMOTE_PORT" "$REMOTE_USER@$REMOTE_HOST" "$REMOTE_RELOAD_COMMAND" \
    || reload_exit_code=$?

  if [ "$reload_exit_code" -ne 0 ]; then
    echo ""
    echo "❌ 远程命令执行失败（退出码 $reload_exit_code）。"
    echo "   文件其实已经同步完成，只是服务器上没有执行成功，线上可能还是旧状态。"
    echo "   手动补一次：ssh -p $REMOTE_PORT $REMOTE_USER@$REMOTE_HOST '$REMOTE_RELOAD_COMMAND'"
    exit "$reload_exit_code"
  fi
}

main() {
  echo "===== 部署开始 $(date '+%Y-%m-%d %H:%M:%S') ====="
  echo ""

  load_deploy_config
  select_rsync_command
  build_site
  run_upload

  if [ -n "$REMOTE_RELOAD_COMMAND" ]; then
    reload_remote_server
  fi

  if [ -n "$SITE_URL" ]; then
    echo "🎉 部署完成：$SITE_URL"
  else
    echo "🎉 部署完成"
  fi

  echo "===== 部署结束 $(date '+%Y-%m-%d %H:%M:%S') ====="
}

# 所有输出同时写终端和 deploy.log（每次覆盖）。用管道 + tee，
# 这样即使走到 exit，日志也已经落盘，不会丢掉最后几行。
set +e
main "$@" 2>&1 | tee "$LOG_FILE"
DEPLOY_EXIT_CODE="${PIPESTATUS[0]}"
set -e

if [ "$DEPLOY_EXIT_CODE" -ne 0 ]; then
  echo ""
  echo "📄 本次失败（退出码 $DEPLOY_EXIT_CODE）的完整日志：$LOG_FILE"
fi

exit "$DEPLOY_EXIT_CODE"
