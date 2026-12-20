# Pixel Google VPN 代理共享方案（Termux + GOST v3）

本项目提供一套基于 **Android Termux（无需 Root）** 与 **GOST v3** 的自动化部署脚本，用于将 Google Pixel 手机自带的 **Google VPN** 网络出口共享给其他终端设备（macOS / Windows / iOS / Linux）。

通过一套统一配置，同时支持以下两种使用场景：
1. **同 Wi-Fi 局域网直连**：同一局域网下的设备直接连接 Pixel 手机上网。
2. **跨公网 VPS 反向穿透**：通过一台公网 VPS 建立反向隧道，让外部网络的设备也能远程借道 Pixel 的 Google VPN 出口上网。

---

## 一、核心原理与架构

### 1. 为什么不能直接连接 Google VPN 的 IP？
在 Termux 中执行 `curl ip.sb` 获取到的 Google VPN IP 属于 Google 侧的多用户共享 NAT 地址，仅支持手机主动出站，不提供公网入站端口映射，外部设备无法直接连入。

### 2. 如何实现共享？
Pixel 开启 Google VPN 后，未加入“绕过列表”的 App（包括 Termux）发出的所有出站流量都会自动走 Google VPN 隧道。因此，在 Termux 中运行 GOST 作为代理服务端，即可把其他设备的请求经由 Google VPN 转发出去。

### 3. 数据流向
* **场景一（同 Wi-Fi 局域网）**：
  `终端设备` ──(HTTP/SOCKS5 + Auth)──▶ `Pixel 局域网 IP:10808 (Termux GOST)` ──▶ `Google VPN 隧道` ──▶ `目标网站`

* **场景二（跨公网 VPS 中转）**：
  `终端设备` ──(HTTP/SOCKS5 + Auth)──▶ `公网 VPS:10808` ══(TCP 反向隧道 + Auth)══▶ `Pixel:10808 (Termux GOST)` ──▶ `Google VPN 隧道` ──▶ `目标网站`

### 4. 中转 VPS 选址说明（重要）
如果 Pixel 位于中国大陆，**不要选择国内 VPS**。由于 Google VPN 会接管 Termux 的所有流量，反向隧道连接国内 VPS 时会先经 Google VPN 出国再绕回国内，造成双重延迟叠加且受限于国内小带宽。
**推荐选择**：靠近 Google VPN 出口地区且回国内线路优秀的海外 VPS（如香港、日本、新加坡或美西优化线路）。可在 Pixel Termux 执行 `curl https://api.ip.sb/geoip` 查看当前 VPN 出口地区。

---

## 二、仓库文件说明

| 文件名 | 用途 |
| :--- | :--- |
| `gost-vps.sh` | 中转 VPS 端一键部署脚本（自动读取 `.env.vps`、安装 GOST v3、注册 `systemd` 开机自启） |
| `gost-termux.sh` | Pixel Termux 端一键部署脚本（自动读取 `.env.termux`、匹配 ARM 架构、配置 `Termux:Boot` 自启） |
| `.env.vps.example` | VPS 端环境变量配置样板 |
| `.env.termux.example` | Pixel Termux 端环境变量配置样板 |

> **环境变量自动加载机制**：运行脚本时，会自动按顺序查找并加载 **当前目录（`./`）** 或 **用户主目录（`$HOME`）** 下的 `.env.vps` / `.env.termux` 文件，无需手动 `source`。

---

## 三、部署前准备

1. **Pixel 手机端**：
   * 从 **F-Droid** 或 **GitHub Releases** 安装 **Termux** 和 **Termux:Boot**（两者必须来自同一渠道，否则签名不一致无法协同工作）。
   * 手机桌面点击打开一次 **Termux:Boot** 完成激活，随后关闭即可。
   * 开启 Pixel 自带的 **Google VPN**，确认 **Termux** 不在“绕过 VPN”列表中。
2. **中转 VPS 端（仅跨公网场景需要）**：
   * 拥有一台 Linux VPS，并在云厂商安全组/系统防火墙中放行：
     * `28080/tcp`（反向隧道通信端口）
     * `10808/tcp`（终端设备代理接入端口）

---

## 四、详细操作步骤

### 步骤 1：部署中转 VPS（仅局域网使用可跳过）

**方式 A：使用 `.env.vps` 自动读取（推荐）**
1. 下载样板并填入真实密码：
   ```bash
   curl -sSL [https://raw.githubusercontent.com/ainp/np/main/.env.vps.example](https://raw.githubusercontent.com/ainp/np/main/.env.vps.example) -o ~/.env.vps
   nano ~/.env.vps   # 修改 TUNNEL_PASS 为强密码
   ```
2. 直接执行部署脚本（会自动读取 `~/.env.vps` 或当前目录的 `./.env.vps`）：
   ```bash
   bash <(curl -sSL [https://raw.githubusercontent.com/ainp/np/main/gost-vps.sh](https://raw.githubusercontent.com/ainp/np/main/gost-vps.sh))
   ```

**方式 B：不建文件，命令行直接传参**
```bash
TUNNEL_PASS="你的隧道强密码" \
bash <(curl -sSL [https://raw.githubusercontent.com/ainp/np/main/gost-vps.sh](https://raw.githubusercontent.com/ainp/np/main/gost-vps.sh))
```

---

### 步骤 2：部署 Pixel 手机端（Termux）

**方式 A：使用 `.env.termux` 自动读取（推荐）**
1. 下载样板并填入真实配置：
   ```bash
   curl -sSL [https://raw.githubusercontent.com/ainp/np/main/.env.termux.example](https://raw.githubusercontent.com/ainp/np/main/.env.termux.example) -o ~/.env.termux
   nano ~/.env.termux   # 填入 PROXY_PASS；若需公网中转，同时填入 VPS_ADDR 和 TUNNEL_PASS（仅局域网则留空 VPS_ADDR）
   ```
2. 直接执行部署脚本（会自动读取 `~/.env.termux` 或当前目录的 `./.env.termux`）：
   ```bash
   bash <(curl -sSL [https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh](https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh))
   ```

**方式 B：不建文件，命令行直接传参**
* **同时开启局域网 + VPS 跨公网中转**：
  ```bash
  VPS_ADDR="你的VPS公网IP" \
  TUNNEL_PASS="你的隧道强密码" \
  PROXY_PASS="你的代理强密码" \
  bash <(curl -sSL [https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh](https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh))
  ```
* **仅开启同 Wi-Fi 局域网代理（不连 VPS）**：
  ```bash
  PROXY_PASS="你的代理强密码" \
  bash <(curl -sSL [https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh](https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh))
  ```

---

### 步骤 3：配置手机防休眠与开机自启

脚本已自动在 `~/.termux/boot/start-gost.sh` 写入开机自启逻辑（重启后延迟 20 秒等待网络与 Google VPN 就绪，再自动拉起 GOST）。为确保生效，请在 Pixel 系统设置中完成以下操作：
1. 进入 **设置 → 应用**，分别找到 **Termux**、**Termux:Boot** 和 **Google VPN**。
2. 将三者的 **应用电池用量** 均设置为 **“不受限制”**。

---

## 五、终端设备连接方式

手机端启用了 GOST 的 `auto` 混合协议，单个端口同时兼容 **SOCKS5** 和 **HTTP** 协议。在 Clash Verge Rev、Shadowrocket、浏览器插件或系统代理中按以下参数填写即可：

| 使用场景 | 代理协议 | 服务器地址 | 端口 | 用户名 | 密码 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **同 Wi-Fi 局域网** | `SOCKS5` 或 `HTTP` | Pixel 局域网 IP（Termux 执行 `ifconfig wlan0` 查看） | `10808` | `proxy_user` | 你设置的 `PROXY_PASS` |
| **跨公网走 VPS** | `SOCKS5` 或 `HTTP` | 你的 VPS 公网 IP / 域名 | `10808` | `proxy_user` | 你设置的 `PROXY_PASS` |

---

## 六、验证脚本与排查方法

### 1. 各节点状态自检
* **Pixel Termux 端**：
  ```bash
  pgrep -af gost                 # 确认进程存活
  curl -s [https://ip.sb](https://ip.sb)          # 记录当前 Google VPN
