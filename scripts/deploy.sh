#!/usr/bin/env bash
set -euo pipefail

# Script de actualización y redespliegue limpio en AWS EC2.
echo "1. Reconstruyendo imágenes..."
docker compose build --pull

echo "2. Levantando servicios actualizados..."
docker compose up -d --remove-orphans

echo "3. Estado actual de contenedores:"
docker compose ps
