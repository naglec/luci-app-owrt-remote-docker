#!/usr/bin/env bash
set -euo pipefail

SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REGISTRY="${REGISTRY:-docker.lan:5000}"
IMAGE_NAME="${IMAGE_NAME:-owrt-remote-hub}"
TAG="${1:-latest}"
PLATFORM="${PLATFORM:-linux/amd64}"
REGISTRY_USER="${REGISTRY_USER:-mac}"
REGISTRY_PASS="${REGISTRY_PASS:-z5kAzaP1okZEwG}"

if [[ -t 0 ]]; then
  echo "Образ: ${REGISTRY}/${IMAGE_NAME}:${TAG}"
  echo "Платформа: ${PLATFORM}"
  read -rp "Собрать и отправить образ? [y/N]: " CONFIRM
  if [[ ! "${CONFIRM}" =~ ^[YyДд]$ ]]; then
    echo "Отменено."
    exit 0
  fi
fi

if [[ -n "${REGISTRY_PASS}" ]]; then
  printf '%s' "${REGISTRY_PASS}" | docker login "${REGISTRY}" \
    --username "${REGISTRY_USER}" \
    --password-stdin
elif [[ -t 0 ]]; then
  read -rsp "Пароль registry для ${REGISTRY_USER}: " REGISTRY_PASS </dev/tty
  printf '\n'
  if [[ -z "${REGISTRY_PASS}" ]]; then
    echo "Пароль registry не задан." >&2
    exit 1
  fi
  printf '%s' "${REGISTRY_PASS}" | docker login "${REGISTRY}" \
    --username "${REGISTRY_USER}" \
    --password-stdin
else
  echo "Использую сохранённые Docker credentials для ${REGISTRY}."
fi

IMAGE="${REGISTRY}/${IMAGE_NAME}:${TAG}"
docker buildx build \
  --platform "${PLATFORM}" \
  --tag "${IMAGE}" \
  --push \
  "${SOURCE_DIR}"

echo "Готово: ${IMAGE}"
