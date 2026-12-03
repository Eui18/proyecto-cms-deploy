# Guía de Despliegue en AWS EC2 — Ecosistema Violeta CMS

## 1. Arquitectura en AWS EC2

Todo el ecosistema corre en una instancia **AWS EC2 (Ubuntu 24.04 LTS, mínimo `t3.small` con 2 GB RAM)** mediante Docker Compose y Nginx como proxy inverso con TLS (Let's Encrypt):

- **Red pública (Nginx, puertos `80` y `443`):**
  - `https://<CMS_DOMAIN>` → `frontend-cms:3000` (panel administrativo + BFF).
  - `https://<METRICS_DOMAIN>/api/v1/events` → `metrics-api:8002` (ingesta pública desde `landing-Vio`).
- **Red privada interna (`cms_internal`, sin puertos expuestos a internet):**
  - `cms-core:8000` ↔ `postgres-core:5432` (`pg_core_data`)
  - `builder-api:8001` ↔ `postgres-builder:5432` (`pg_builder_data`)
  - `metrics-api:8002` ↔ `postgres-metrics:5432` (`pg_metrics_data`)

---

## 2. Seguridad en AWS EC2 (Security Group)

Configura el Security Group de la instancia EC2 permitiendo **únicamente**:
- **TCP `22` (SSH):** restringido a **tu IP pública** (no `0.0.0.0/0`).
- **TCP `80` (HTTP):** `0.0.0.0/0` (requerido para validación HTTP-01 de Let's Encrypt y redirección a HTTPS).
- **TCP `443` (HTTPS):** `0.0.0.0/0`.
- **No abras** los puertos `3000`, `5432`, `8000`, `8001` ni `8002` en el Security Group.

---

## 3. Dominios y DNS requeridos

Crea dos registros **A** en tu proveedor DNS apuntando a la **IP elástica (Elastic IP)** de tu instancia EC2:
1. `<CMS_DOMAIN>` (ej. `cms.tudominio.com`) → `<IP_EC2>`
2. `<METRICS_DOMAIN>` (ej. `metrics.tudominio.com`) → `<IP_EC2>`

---

## 4. Instalación y primer arranque en EC2

```bash
# 1. Instalar Docker y Docker Compose plugin en Ubuntu
sudo apt-get update && sudo apt-get install -y docker.io docker-compose-plugin
sudo usermod -aG docker $USER
# (Cierra y vuelve a abrir tu sesión SSH)

# 2. Clonar los repositorios en la misma carpeta padre:
#    ~/violeta-cms/Api_cms
#    ~/violeta-cms/Builder-API
#    ~/violeta-cms/Metrics-API
#    ~/violeta-cms/frontend-cms
#    ~/violeta-cms/deploy  (carpeta con docker-compose.yml, nginx/, scripts/)

# 3. Configurar variables de producción
cd ~/violeta-cms/deploy
cp .env.production.example .env
nano .env   # Completa dominios, contraseñas de Postgres, AUTH_SECRET_KEY, GITHUB_TOKEN, etc.

# 4. Generar certificados HTTPS (Let's Encrypt)
chmod +x scripts/init-ssl.sh scripts/deploy.sh
./scripts/init-ssl.sh

# 5. Levantar todo el ecosistema en producción
./scripts/deploy.sh
```

---

## 5. Operación, logs y respaldos

- **Ver estado y healthchecks:** `docker compose ps`
- **Ver logs en tiempo real:** `docker compose logs -f cms-core builder-api metrics-api frontend-cms nginx`
- **Actualizar tras cambios en repositorios:** ejecutar `git pull` en el repo actualizado y luego `./scripts/deploy.sh`.
- **Respaldo de PostgreSQL:** cada base tiene su volumen persistente (`pg_core_data`, `pg_builder_data`, `pg_metrics_data`). Puedes respaldarlos con `docker compose exec postgres-core pg_dump -U cms_user cms_db > backup_core.sql` (análogo para `builder_db` y `metrics_db`).
