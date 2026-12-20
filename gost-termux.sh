#!/data/data/com.termux/files/usr/bin/bash
set -e

# ================= 1. 基础参数（支持环境变量覆盖） =================
GH_PROXY="${GH_PROXY:-https://gh-proxy.com/}" # 留空 "" 则直连 GitHub
PROXY_PORT="${PROXY_PORT:-10808}"

WORK_DIR="$HOME/gost"
CONF_FILE="$WORK_DIR/gost.yml"
LOG_FILE="$WORK_DIR/gost.log"
BOOT_DIR="$HOME/.termux/boot"
BOOT_SCRIPT="$BOOT_DIR/start-gost.sh"

# ================= 2. 安装依赖与 GOST v3 =================
echo "[1/4] 安装基础依赖..."
pkg update -y >/dev/null 2>&1
pkg install -y curl tar procps net-tools >/dev/null 2>&1
mkdir -p "$WORK_DIR" "$BOOT_DIR"
cd "$WORK_DIR"

echo "[2/4] 检测架构并安装 GOST v3..."
if [ ! -f "$WORK_DIR/gost" ]; then
  ARCH=$(uname -m)
  case "$ARCH" in
    aarch64) GOST_ARCH="arm64" ;;
    armv7l|armv8l) GOST_ARCH="armv7" ;;
    *) echo "不支持的架构: $ARCH" && exit 1 ;;
  esac

  DOWNLOAD_URL=$(curl -sSL --max-time 15 https://api.github.com/repos/go-gost/gost/releases/latest \
    | grep -o "https://[^\"]*linux_${GOST_ARCH}\.tar\.gz" | head -n 1)
  [ -z "$DOWNLOAD_URL" ] && echo "获取下载地址失败，请检查网络。" && exit 1

  echo "正在下载: ${GH_PROXY}${DOWNLOAD_URL}"
  if ! curl -fL --progress-bar --connect-timeout 15 "${GH_PROXY}${DOWNLOAD_URL}" -o gost.tar.gz; then
    echo "加速镜像下载失败，自动切换为 GitHub 直连..."
    curl -fL --progress-bar --connect-timeout 15 "$DOWNLOAD_URL" -o gost.tar.gz
  fi

  tar -xzf gost.tar.gz
  rm -f gost.tar.gz
  chmod +x gost
fi

# ================= 3. 生成极简局域网配置（含 IPv4 优先 DNS） =================
echo "[3/4] 生成配置文件 ${CONF_FILE}..."
cat << EOF > "$CONF_FILE"
resolvers:
  - name: dns-resolver
    nameservers:
      - addr: 8.8.8.8:53
        prefer: ipv4
      - addr: 1.1.1.1:53
        prefer: ipv4

services:
  - name: local-proxy
    addr: ":${PROXY_PORT}"
    resolver: dns-resolver
    handler:
      type: auto
    listener:
      type: tcp
EOF

# ================= 4. 配置 Termux:Boot 开机自启并启动 =================
echo "[4/4] 配置开机自启并启动 GOST..."
cat << EOF > "$BOOT_SCRIPT"
#!/data/data/com.termux/files/usr/bin/bash
termux-wake-lock
sleep 20
pkill -f "\$HOME/gost/gost" 2>/dev/null || true
nohup "\$HOME/gost/gost" -C "${CONF_FILE}" > "${LOG_FILE}" 2>&1 &
EOF
chmod +x "$BOOT_SCRIPT"

pkill -f "$WORK_DIR/gost" 2>/dev/null || true
sleep 1
termux-wake-lock 2>/dev/null || true
: > "$LOG_FILE"
nohup "$WORK_DIR/gost" -C "$CONF_FILE" > "$LOG_FILE" 2>&1 &

sleep 2
if pgrep -f "$WORK_DIR/gost" >/dev/null; then
  LAN_IP=$(ifconfig wlan0 2>/dev/null | awk '/inet /{print $2}' | head -n 1)
  echo "=================================================="
  echo "Pixel 局域网 GOST 代理已启动并配置好开机自启！"
  echo "代理协议 : HTTP / SOCKS5 (Auto，无密码)"
  echo "局域网地址: ${LAN_IP:-请执行ifconfig查看}:${PROXY_PORT}"
  echo "=================================================="
else
  echo "启动失败，日志如下："
  cat "$LOG_FILE"
  exit 1
fi
