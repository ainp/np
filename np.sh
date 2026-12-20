cat << 'EOF' > ~/setup_nodepass.sh
#!/data/data/com.termux/files/usr/bin/bash
set -e

WORK_DIR="$HOME/nodepass"
DOMAIN="pixel.ainp.uk"
PORT="1500"
PREFIX="pixel"
TLS_MODE="1"
LOG_FILE="$WORK_DIR/nodepass.log"

echo "[1/4] 安装基础依赖并准备目录..."
pkg update -y >/dev/null 2>&1
pkg install -y curl tar procps >/dev/null 2>&1
mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

echo "[2/4] 检测架构并下载最新版 NodePass..."
ARCH=$(uname -m)
case "$ARCH" in
  aarch64) NP_ARCH="arm64" ;;
  armv7l|armv8l) NP_ARCH="arm" ;;
  *) echo "不支持的架构: $ARCH" && exit 1 ;;
esac

if [ ! -f "$WORK_DIR/nodepass" ]; then
  DOWNLOAD_URL=$(curl -sSL https://api.github.com/repos/NodePassProject/nodepass/releases/latest \
    | grep -o "https://[^\"]*linux_${NP_ARCH}\.tar\.gz" | head -n 1)
  if [ -z "$DOWNLOAD_URL" ]; then
    echo "获取下载地址失败，请检查网络连接（可能需要代理访问 GitHub）。"
    exit 1
  fi
  curl -sSL "$DOWNLOAD_URL" -o nodepass.tar.gz
  tar -xzf nodepass.tar.gz
  rm -f nodepass.tar.gz
  chmod +x nodepass
fi

echo "[3/4] 启动 NodePass Master 服务 (端口: $PORT, TLS: $TLS_MODE)..."
# 停止可能正在运行的旧进程
pkill -f "$WORK_DIR/nodepass" 2>/dev/null || true
sleep 1

# 申请唤醒锁防止 Android 后台休眠杀进程
termux-wake-lock 2>/dev/null || true

# 清空旧日志并后台启动（nodepass.gob 会自动保存在当前目录持久化 API Key）
: > "$LOG_FILE"
nohup "$WORK_DIR/nodepass" "master://0.0.0.0:${PORT}/${PREFIX}?tls=${TLS_MODE}&log=info" > "$LOG_FILE" 2>&1 &

sleep 3

echo "[4/4] 检查运行状态与凭据..."
if ! pgrep -f "$WORK_DIR/nodepass" >/dev/null; then
  echo "启动失败，日志如下："
  cat "$LOG_FILE"
  exit 1
fi

API_KEY=$(grep -iE "api.?key" "$LOG_FILE" | head -n 1 | awk '{print $NF}')

echo "=================================================="
echo "NodePass Master 已成功在后台运行！"
echo "API URI : https://${DOMAIN}:${PORT}/${PREFIX}/v1"
if [ -n "$API_KEY" ]; then
  echo "API KEY : ${API_KEY}"
else
  echo "API KEY : 请执行 cat ~/nodepass/nodepass.log 查看（若非首次启动，Key 已持久化在 nodepass.gob 中）"
fi
echo "=================================================="
EOF

chmod +x ~/setup_nodepass.sh
bash ~/setup_nodepass.sh
