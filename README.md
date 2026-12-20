# 利用Google VPN 中转出来给其他设备来科学上网
##1. 中转 VPS 端脚本：gost-vps.sh
上传到仓库为 gost-vps.sh（自动安装 GOST v3、生成带 Auth 的配置、注册 systemd 开机自启）：
VPS 一键执行方式
'''
TUNNEL_PASS="你的隧道强密码" \
bash <(curl -sSL https://raw.githubusercontent.com/ainp/np/main/gost-vps.sh)
'''
##2.  Pixel 手机端脚本：gost-termux.sh
上传到仓库为 gost-termux.sh（自动识别 ARM 架构下载 GOST、写入带 Auth 的双场景配置、自动生成 Termux:Boot 开机自启脚本并后台运行）：
Pixel Termux 一键执行方式
###a. 同时开启局域网 + VPS 跨公网中转：
'''
VPS_ADDR="你的VPS公网IP" \
TUNNEL_PASS="你的隧道强密码" \
PROXY_PASS="你的代理强密码" \
bash <(curl -sSL https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh)
'''
###b. 仅开启同 Wi-Fi 局域网代理（不连 VPS）：
'''
PROXY_PASS="你的代理强密码" \
bash <(curl -sSL https://raw.githubusercontent.com/ainp/np/main/gost-termux.sh)
'''
