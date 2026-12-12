#!/bin/bash
# 1. 修改默认后台管理 IP 为 192.168.50.1（避免与光猫 192.168.1.1 冲突）
sed -i 's/192.168.1.1/192.168.50.1/g' package/base-files/files/bin/config_generate
sed -i 's/192.168.6.1/192.168.50.1/g' package/base-files/files/bin/config_generate

# 2. 修改默认主机名
sed -i 's/ImmortalWrt/HONOR-FUR602/g' package/base-files/files/bin/config_generate
