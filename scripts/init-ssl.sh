#!/usr/bin/env bash
set -euo pipefail

# Inicializa certificados TLS de Let's Encrypt en AWS EC2 antes de arrancar Nginx con HTTPS.
if [ ! -f ".env" ]; then
  echo "Error: copia .env.production.example a .env y completa CMS_DOMAIN, BLOG_DOMAIN, METRICS_DOMAIN y CERTBOT_EMAIL."
  exit 1
fi

source .env

echo "Solicitando certificados para $CMS_DOMAIN, $BLOG_DOMAIN y $METRICS_DOMAIN..."
docker compose run --rm --entrypoint "" -p 80:80 certbot \
  certbot certonly --standalone \
  --preferred-challenges http \
  -d "$CMS_DOMAIN" \
  -d "$BLOG_DOMAIN" \
  -d "$METRICS_DOMAIN" \
  --email "$CERTBOT_EMAIL" \
  --agree-tos \
  --no-eff-email

echo "Certificados generados. Ahora ejecuta: docker compose up -d --build"
