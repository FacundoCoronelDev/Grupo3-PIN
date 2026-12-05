#!/usr/bin/env bash
# Instala Docker Engine + plugin de Compose desde el repositorio oficial de Docker.
set -euo pipefail

echo "Esperando a que termine cloud-init..."
cloud-init status --wait >/dev/null || true

export DEBIAN_FRONTEND=noninteractive

# Evita choques con apt automático durante el primer arranque.
while fuser /var/lib/dpkg/lock-frontend /var/lib/apt/lists/lock >/dev/null 2>&1; do
  echo "apt está ocupado, esperando..."
  sleep 5
done

if ! command -v docker >/dev/null 2>&1; then
  apt-get update
  apt-get install -y ca-certificates curl
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc

  . /etc/os-release
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list

  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi

systemctl enable --now docker
usermod -aG docker vagrant

docker version
docker compose version
echo "Docker instalado."
