# Pixel Google VPN 局域网共享方案（Termux + GOST v3）

通过 Android Pixel 手机上的 Termux 运行轻量级 GOST v3，将手机已开启的 **Google VPN** 出口直接共享给同一 Wi-Fi 局域网内的其他设备（Mac、Windows、iOS、`sing-box` 等）。

## 特性

- **零配置极简部署**：纯局域网直连，无需公网 VPS、无需配置加密与密码。
- **双协议自适应**：单端口（默认 `10808`）同时兼容 **HTTP** 和 **SOCKS5** 代理。
- **内置 DNS 修复**：自动配置 IPv4 优先的公共 DNS 解析器，解决 Android/Termux 缺少 `/etc/resolv.conf` 导致的域名解析报错与 IPv6 超时问题。
- **开机自启**：自动写入 `Termux:Boot` 脚本并申请唤醒锁，手机重启解锁后自动恢复服务。

---

## 前置准备

1. 在 Pixel 手机上安装 **Termux** 与 **Termux:Boot**（两者必须来自同一渠道，如 F-Droid 或 GitHub）。
2. 确保 Pixel 已开启 **Google VPN**，且与电脑处于同一局域网。
3. （推荐）在路由器后台为 Pixel 绑定静态 DHCP IP（例如 `192.168.1.119`），避免重启后 IP 变动。

---

## 一键部署

在 Pixel 的 Termux 中执行以下命令即可自动安装 GOST v3、生成配置、写入开机自启并后台运行：

```bash
bash <(curl -sSL https://gh-proxy.com/https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh)
```

如需自定义端口（默认 `10808`）或直连 GitHub，可通过环境变量覆盖：

```bash
PROXY_PORT=10809 GH_PROXY="" bash <(curl -sSL https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh)
```

---

## 配置开机自启与后台保活

1. **激活 Termux:Boot**：在手机桌面点击打开一次 `Termux:Boot`，看到说明页后直接退出即可。
2. **放行后台权限**：进入手机 **设置 → 应用**，分别将 **Termux**、**Termux:Boot**、**Google VPN** 的电池用量设为 **不受限制**；并在 **Termux** 应用信息中开启 **显示在其他应用上层**。
3. **验证自启**：重启手机并解锁桌面，等待约 30 秒，下拉通知栏看到 Termux 的 `wake lock held` 通知即表示自启成功。

---

## 客户端接入示例

假设 Pixel 的局域网 IP 为 `192.168.1.119`，端口为 `10808`：

### 1. `sing-box` 配置

在 `outbounds` 中添加以下节点，再将其加入你的策略组或路由规则即可：

```json
{
  "type": "socks",
  "tag": "pixel-google-vpn-lan",
  "server": "192.168.1.119",
  "server_port": 10808,
  "version": "5"
}
```

> **注意**：如果本机同时开启了其他代理软件（如 Clash Verge Rev）的 TUN 模式，请在 TUN 配置中将局域网网段（如 `192.168.1.0/24`）加入 `route-exclude-address`，避免局域网流量被虚拟网卡劫持导致延迟飙升。

### 2. 终端 `curl` 快速测试

```bash
# 测试 Google 连通性与耗时
curl -sS -o /dev/null -w "状态码: %{http_code} | 总耗时: %{time_total}s\n" \
  -x "socks5h://192.168.1.119:10808" [https://www.google.com/generate_204](https://www.google.com/generate_204)

# 查看当前出口 IP（应与 Pixel 本机查到的 Google VPN IP 一致）
curl -4 -sS -x "socks5h://192.168.1.119:10808" [https://api.ipify.org](https://api.ipify.org) && echo ""
```

---

## 常用维护命令（Pixel Termux）

```bash
# 查看运行状态
pgrep -af gost

# 查看实时日志
tail -n 20 ~/gost/gost.log

# 查看 Pixel 当前局域网 IP
ifconfig wlan0 | grep "inet "

# 完全卸载清理
pkill -f "$HOME/gost/gost" 2>/dev/null || true
rm -rf ~/gost ~/.termux/boot/start-gost.sh
```
