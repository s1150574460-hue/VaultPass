#!/usr/bin/env bash
set -euo pipefail

exec > >(tee -a /var/log/vaultpass-startup.log) 2>&1
echo "=== vaultpass-dev startup $(date -u +%Y-%m-%dT%H:%M:%SZ) ==="

# 1. Always-refresh auto-shutdown guards
cat <<'EOF' > /usr/local/sbin/vaultpass-idle-shutdown.sh
#!/usr/bin/env bash
set -euo pipefail

COUNT_FILE="/run/vaultpass-idle-count"
OVERRIDE_FILE="/etc/vaultpass-no-autoshutdown"

if [ -f "$OVERRIDE_FILE" ]; then
  echo 0 > "$COUNT_FILE"
  exit 0
fi

UPTIME_SECS="$(awk '{printf "%d", $1}' /proc/uptime)"
if [ "$UPTIME_SECS" -lt 1200 ]; then
  echo 0 > "$COUNT_FILE"
  exit 0
fi

BUSY=0
if [ -n "$(who)" ]; then
  BUSY=1
elif [ -n "$(ss -tnH state established '( sport = :22 )' 2>/dev/null || true)" ]; then
  BUSY=1
elif command -v docker >/dev/null 2>&1 && docker ps --format '{{.Image}}' 2>/dev/null | grep -q 'vaultpass-builder'; then
  BUSY=1
elif awk '{exit !($1 >= 0.50)}' /proc/loadavg; then
  BUSY=1
fi

if [ "$BUSY" -eq 1 ]; then
  echo 0 > "$COUNT_FILE"
  exit 0
fi

COUNT=0
if [ -f "$COUNT_FILE" ]; then
  COUNT="$(cat "$COUNT_FILE" 2>/dev/null || echo 0)"
fi
if ! [[ "$COUNT" =~ ^[0-9]+$ ]]; then
  COUNT=0
fi

COUNT=$((COUNT + 1))
echo "$COUNT" > "$COUNT_FILE"

if [ "$COUNT" -ge 6 ]; then
  logger -t vaultpass-idle-shutdown "VM idle for 30+ minutes (count=$COUNT); powering off."
  /bin/systemctl poweroff
fi
EOF
chmod 0755 /usr/local/sbin/vaultpass-idle-shutdown.sh

cat <<'EOF' > /etc/systemd/system/vaultpass-idle-shutdown.service
[Unit]
Description=VaultPass VM Idle Auto-Shutdown Check

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/vaultpass-idle-shutdown.sh
EOF

cat <<'EOF' > /etc/systemd/system/vaultpass-idle-shutdown.timer
[Unit]
Description=Run VaultPass VM Idle Auto-Shutdown Check every 5 minutes

[Timer]
OnBootSec=5min
OnUnitActiveSec=5min
Unit=vaultpass-idle-shutdown.service

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now vaultpass-idle-shutdown.timer

cat <<'EOF' > /etc/cron.d/vaultpass-daily-stop
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
0 19 * * * root [ ! -f /etc/vaultpass-no-autoshutdown ] && /bin/systemctl poweroff
EOF
chmod 0644 /etc/cron.d/vaultpass-daily-stop

# 2. Always-refresh /opt/vp-cache and /usr/local/bin/vp-builder helper
CACHE_ROOT="/opt/vp-cache"
mkdir -p \
  "$CACHE_ROOT/pub-cache" \
  "$CACHE_ROOT/gradle" \
  "$CACHE_ROOT/cargo-registry" \
  "$CACHE_ROOT/cargo-git"
chmod 0777 \
  "$CACHE_ROOT" \
  "$CACHE_ROOT/pub-cache" \
  "$CACHE_ROOT/gradle" \
  "$CACHE_ROOT/cargo-registry" \
  "$CACHE_ROOT/cargo-git"

cat <<'EOF' > /usr/local/bin/vp-builder
#!/usr/bin/env bash
set -euo pipefail

CACHE_ROOT="/opt/vp-cache"
if [ ! -d "$CACHE_ROOT/pub-cache" ] || [ ! -d "$CACHE_ROOT/gradle" ] || [ ! -d "$CACHE_ROOT/cargo-registry" ] || [ ! -d "$CACHE_ROOT/cargo-git" ]; then
  if [ -w "$CACHE_ROOT" ] || [ -w /opt ]; then
    mkdir -p "$CACHE_ROOT/pub-cache" "$CACHE_ROOT/gradle" "$CACHE_ROOT/cargo-registry" "$CACHE_ROOT/cargo-git"
    chmod 0777 "$CACHE_ROOT" "$CACHE_ROOT/pub-cache" "$CACHE_ROOT/gradle" "$CACHE_ROOT/cargo-registry" "$CACHE_ROOT/cargo-git" 2>/dev/null || true
  else
    sudo mkdir -p "$CACHE_ROOT/pub-cache" "$CACHE_ROOT/gradle" "$CACHE_ROOT/cargo-registry" "$CACHE_ROOT/cargo-git"
    sudo chmod 0777 "$CACHE_ROOT" "$CACHE_ROOT/pub-cache" "$CACHE_ROOT/gradle" "$CACHE_ROOT/cargo-registry" "$CACHE_ROOT/cargo-git"
  fi
fi

if [ -w /var/run/docker.sock ]; then
  DOCKER_BIN=(docker)
else
  DOCKER_BIN=(sudo docker)
fi

TTY_FLAGS=(-i)
if [ -t 0 ] && [ -t 1 ]; then
  TTY_FLAGS=(-it)
fi

if [ "$#" -eq 0 ]; then
  set -- bash
fi

exec "${DOCKER_BIN[@]}" run --rm "${TTY_FLAGS[@]}" \
  -v "$(pwd):/workspace" \
  -v "$CACHE_ROOT/pub-cache:/opt/pub-cache" \
  -v "$CACHE_ROOT/gradle:/root/.gradle" \
  -v "$CACHE_ROOT/cargo-registry:/opt/rust/cargo/registry" \
  -v "$CACHE_ROOT/cargo-git:/opt/rust/cargo/git" \
  -w /workspace \
  vaultpass-builder:latest "$@"
EOF
chmod 0755 /usr/local/bin/vp-builder

# 3. One-time package & Docker image setup
if [ ! -f /var/lib/vaultpass-dev-initialized ]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  apt-get install -y --no-install-recommends \
    docker.io \
    git \
    tmux \
    htop \
    ripgrep \
    jq \
    curl \
    unzip \
    rsync \
    build-essential \
    ca-certificates

  systemctl enable --now docker

  for home_dir in /home/*; do
    if [ -d "$home_dir" ]; then
      user_name="$(basename "$home_dir")"
      if id "$user_name" >/dev/null 2>&1; then
        usermod -aG docker "$user_name" || true
      fi
    fi
  done

  gcloud auth configure-docker us-central1-docker.pkg.dev --quiet

  BUILDER_IMAGE="us-central1-docker.pkg.dev/ceshi-517007/vaultpass/vaultpass-builder:flutter-3.50.1-ndk28"
  docker pull "$BUILDER_IMAGE"
  docker tag "$BUILDER_IMAGE" vaultpass-builder:latest

  touch /var/lib/vaultpass-dev-initialized
  echo "=== vaultpass-dev first-boot initialization complete $(date -u +%Y-%m-%dT%H:%M:%SZ) ==="
else
  echo "=== vaultpass-dev already initialized ==="
fi
