#!/data/data/com.termux/files/usr/bin/bash
set -e

# 自动加载当前目录或家目录下的 .env.termux
for env_file in "./.env.termux" "$HOME/.env.termux"; do
  if [ -f "$env_file" ]; then
    echo "正在加载环境变量文件: $env_file"
    set -a
    # shellcheck disable=SC1090
    source "$env_file"
    set +a
    break
  fi
done

# ================= 参数配置（支持环境变量覆盖） =================
VPS_ADDR="${VPS_ADDR:-}" # 留空则仅开启局域网代理，不连 VPS
TUNNEL_PORT="${TUNNEL_PORT:-28080}"
TUNNEL_USER="${TUNNEL_USER:-tunnel_user}"
TUNNEL_PASS="${TUNNEL_PASS:-}"

PROXY_PORT="${PROXY_PORT:-10808}"
PROXY_USER="${PROXY_USER:-proxy_user}"
PROXY_PASS="${PROXY_PASS:?错误：请通过环境变量传入 PROXY_PASS 代理密码}"

WORK_DIR="$HOME/gost"
CONF_FILE="$WORK_DIR/gost.yml"
LOG_FILE="$WORK_DIR/gost.log"
BOOT_DIR="$HOME/.termux/boot"
BOOT_SCRIPT="$BOOT_DIR/start-gost.sh"

echo "[1/5] 安装基础依赖..."
pkg update -y >/dev/null 2>&1
pkg install -y curl tar procps net-tools >/dev/null 2>&1
mkdir -p "$WORK_DIR" "$BOOT_DIR"
cd "$WORK_DIR"

echo "[2/5] 检测架构并安装 GOST v3..."
if [ ! -f "$WORK_DIR/gost" ]; then
  ARCH=$(uname -m)
  case "$ARCH" in
    aarch64) GOST_ARCH="arm64" ;;
    armv7l|armv8l) GOST_ARCH="armv7" ;;
    *) echo "不支持的架构: $ARCH" && exit 1 ;;
  esac

  DOWNLOAD_URL=$(curl -sSL https://api.github.com/repos/go-gost/gost/releases/latest \
    | grep -o "https://[^\"]*linux_${GOST_ARCH}\.tar\.gz" | head -n 1)
  [ -z "$DOWNLOAD_URL" ] && echo "获取下载地址失败，请检查网络。" && exit 1

  curl -sSL "$DOWNLOAD_URL" -o gost.tar.gz
  tar -xzf gost.tar.gz
  rm -f gost.tar.gz
  chmod +x gost
fi

echo "[3/5] 生成配置文件 ${CONF_FILE}..."
cat << EOF > "$CONF_FILE"
services:
  - name: local-proxy
    addr: ":${PROXY_PORT}"
    handler:
      type: auto
      auth:
        username: "${PROXY_USER}"
        password: "${PROXY_PASS}"
    listener:
      type: tcp
EOF

if [ -n "$VPS_ADDR" ]; then
  [ -z "$TUNNEL_PASS" ] && echo "错误：已指定 VPS_ADDR，请同时传入 TUNNEL_PASS" && exit 1
  cat << EOF >> "$CONF_FILE"

  - name: reverse-tcp
    addr: ":${PROXY_PORT}"
    handler:
      type: rtcp
    listener:
      type: rtcp
      chain: vps-chain
    forwarder:
      nodes:
        - name: local-proxy-node
          addr: "127.0.0.1:${PROXY_PORT}"

chains:
  - name: vps-chain
    hops:
      - name: vps-hop
        nodes:
          - name: vps-node
            addr: "${VPS_ADDR}:${TUNNEL_PORT}"
            connector:
              type: relay
              auth:
                username: "${TUNNEL_USER}"
                password: "${TUNNEL_PASS}"
            dialer:
              type: tcp
EOF
fi

echo "[4/5] 写入 Termux:Boot 开机自启脚本..."
cat << EOF > "$BOOT_SCRIPT"
#!/data/data/com.termux/files/usr/bin/bash
termux-wake-lock
sleep 20
pkill -f "\$HOME/gost/gost" 2>/dev/null || true
nohup "\$HOME/gost/gost" -C "${CONF_FILE}" > "${LOG_FILE}" 2>&1 &
EOF
chmod +x "$BOOT_SCRIPT"

echo "[5/5] 后台启动 GOST..."
pkill -f "$WORK_DIR/gost" 2>/dev/null || true
sleep 1
termux-wake-lock 2>/dev/null || true
: > "$LOG_FILE"
nohup "$WORK_DIR/gost" -C "$CONF_FILE" > "$LOG_FILE" 2>&1 &

sleep 2
if pgrep -f "$WORK_DIR/gost" >/dev/null; then
  LAN_IP=$(ifconfig wlan0 2>/dev/null | awk '/inet /{print $2}' | head -n 1)
  echo "=================================================="
  echo "Pixel 端 GOST 已启动并配置好开机自启！"
  echo "代理协议 : HTTP / SOCKS5 (Auto)"
  echo "账号密码 : ${PROXY_USER} / ${PROXY_PASS}"
  echo "局域网连接: ${LAN_IP:-请执行ifconfig查看}:${PROXY_PORT}"
  if [ -n "$VPS_ADDR" ]; then
    echo "公网中转 : ${VPS_ADDR}:${PROXY_PORT}"
  else
    echo "公网中转 : 未启用（未传入 VPS_ADDR）"
  fi
  echo "=================================================="
else
  echo "启动失败，日志如下："
  cat "$LOG_FILE"
  exit 1
fi
