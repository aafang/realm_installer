#!/bin/bash

# Check if running as root
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or with sudo."
  exit 1
fi

# Detect architecture
ARCH=""
case "$(uname -m)" in
  x86_64)
    ARCH="x86_64-unknown-linux-musl"
    ;;
  aarch64)
    ARCH="aarch64-unknown-linux-musl"
    ;;
  *)
    echo "Unsupported architecture: $(uname -m)"
    exit 1
    ;;
esac

# Get latest version from GitHub API
VERSION=$(curl --silent "https://api.github.com/repos/zhboner/realm/releases/latest" | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')
if [ -z "$VERSION" ]; then
  echo "Failed to fetch latest version. Check your internet connection or GitHub API."
  exit 1
fi

# Download the binary
DOWNLOAD_URL="https://github.com/zhboner/realm/releases/download/$VERSION/realm-$ARCH"
curl -L "$DOWNLOAD_URL" -o realm
if [ $? -ne 0 ]; then
  echo "Failed to download binary from $DOWNLOAD_URL"
  exit 1
fi

# Install binary
chmod +x realm
mv realm /usr/local/bin/realm

# Create config directory and file
mkdir -p /etc/realm
cat <<EOF > /etc/realm/config.toml
[network]
no_tcp = false
use_udp = true
EOF

# Create systemd service file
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

# Reload systemd, enable, start, and check service
systemctl daemon-reload
systemctl enable realm
systemctl start realm
systemctl status realm

echo "Installation complete. Edit /etc/realm/config.toml as needed and restart the service with 'sudo systemctl restart realm'."
