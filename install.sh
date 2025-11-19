#!/bin/bash

# 检查是否为 root
if [ "$EUID" -ne 0 ]; then
  echo "请用 root 或 sudo 运行此脚本。"
  exit 1
fi

# 检测架构
case "$(uname -m)" in
  x86_64)
    ARCH="x86_64-unknown-linux-musl"
    ;;
  aarch64)
    ARCH="aarch64-unknown-linux-musl"
    ;;
  *)
    echo "不支持的架构: $(uname -m)"
    echo "目前仅支持 x86_64 和 aarch64 (musl)。其他架构请从源码编译。"
    exit 1
    ;;
esac

# 获取最新版本
VERSION=$(curl -s https://api.github.com/repos/zhboner/realm/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')
if [ -z "$VERSION" ]; then
  echo "获取最新版本失败，请检查网络或 GitHub API。"
  exit 1
fi

# 下载压缩包
FILE="realm-${ARCH}.tar.gz"
URL="https://github.com/zhboner/realm/releases/download/${VERSION}/${FILE}"

echo "正在下载 $URL ..."
curl -L -o "$FILE" "$URL"
if [ $? -ne 0 ] || [ ! -f "$FILE" ]; then
  echo "下载失败，请检查网络或该版本是否提供对应二进制文件。"
  rm -f "$FILE"
  exit 1
fi

# 解压（里面只有一个 realm 可执行文件）
tar -xzf "$FILE"
rm -f "$FILE"  # 清理压缩包

# 安装二进制（覆盖旧版本）
chmod +x realm
mv -f realm /usr/local/bin/realm
echo "Realm 二进制已更新到 /usr/local/bin/realm"

# 创建配置目录
mkdir -p /etc/realm

# 只在 config.toml 不存在时创建默认配置（防止覆盖用户自定义）
if [ ! -f /etc/realm/config.toml ]; then
  cat <<EOF > /etc/realm/config.toml
[network]
no_tcp = false
use_udp = true

[[endpoints]]
listen = "0.0.0.0:51000"
remote = "1.1.1.1:443"
EOF
  echo "已创建默认配置文件 /etc/realm/config.toml（可手动编辑添加 endpoints 等）"
else
  echo "检测到已存在的 /etc/realm/config.toml，未覆盖（保留您的自定义配置）"
fi

# 创建/覆盖 systemd 服务文件
cat <<EOF > /etc/systemd/system/realm.service
[Unit]
Description=Realm Simple Tunnel
After=network.target
Wants=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/realm -c /etc/realm/config.toml
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# 重新加载 systemd 并启动服务
systemctl daemon-reload
systemctl enable realm --now
systemctl --no-pager status realm

echo "=================================="
echo "安装/更新完成！"
echo "如需修改配置：sudo nano /etc/realm/config.toml"
echo "修改后重启服务：sudo systemctl restart realm"
echo "查看日志：journalctl -u realm -f"
echo "当前版本：$(/usr/local/bin/realm --version 2>/dev/null || echo '未知')"
