#!/usr/bin/env bash
set -e

# 自动加载当前目录或家目录下的 .env.vps
for env_file in "./.env.vps" "$HOME/.env.vps"; do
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
TUNNEL_PORT="${TUNNEL_PORT:-28080}"
TUNNEL_USER="${TUNNEL_USER:-tunnel_user}"
TUNNEL_PASS="${TUNNEL_PASS:?错误：请通过环境变量传入 TUNNEL_PASS 隧道密码}"
CONF_DIR="/etc/gost"
CONF_FILE="${CONF_DIR}/gost.yml"

echo "[1/4] 检查并安装 GOST v3..."
if ! command -v gost >/dev/null 2>&1; then
  bash <(curl -fsSL https://github.com/go-gost/gost/raw/master/install.sh) --install
fi

echo "[2/4] 生成配置文件 ${CONF_FILE}..."
sudo mkdir -p "$CONF_DIR"
sudo tee "$CONF_FILE" > /dev/null << EOF
services:
  - name: tunnel-server
    addr: ":${TUNNEL_PORT}"
    handler:
      type: relay
      auth:
        username: "${TUNNEL_USER}"
        password: "${TUNNEL_PASS}"
      metadata:
        bind: true
    listener:
      type: tcp
EOF

echo "[3/4] 配置 systemd 服务并设为开机自启..."
sudo tee /etc/systemd/system/gost.service > /dev/null << EOF
[Unit]
Description=GOST v3 Relay Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=$(command -v gost) -C ${CONF_FILE}
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now gost
sudo systemctl restart gost

echo "[4/4] 检查运行状态..."
sleep 2
if sudo systemctl is-active --quiet gost; then
  echo "=================================================="
  echo "VPS 端 GOST 已启动并设为开机自启！"
  echo "隧道监听端口 : ${TUNNEL_PORT} (请确保防火墙已放行)"
  echo "隧道鉴权用户 : ${TUNNEL_USER}"
  echo "提示：请同时放行代理出口端口（默认 10808/tcp）"
  echo "=================================================="
else
  echo "启动失败，请执行 journalctl -u gost -n 20 查看日志"
  exit 1
fi
