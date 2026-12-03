# Guía de despliegue en AWS EC2 — Proyecto CMS

## 1. Arquitectura

El ecosistema se desplegará en **una sola instancia AWS EC2 con Ubuntu 24.04 LTS**, utilizando Docker Compose para administrar los servicios y Nginx como proxy inverso con HTTPS.

### Servicios públicos

- `https://CMS_DOMAIN` → Frontend Next.js (`frontend-cms:3000`).
- `https://BLOG_DOMAIN` → Blog editorial independiente Next.js (`blog-vio:3000`).
- `https://METRICS_DOMAIN/api/v1/events` → API de métricas (`metrics-api:8002`).

### Servicios internos

- `cms-core:8000` ↔ `postgres-core:5432`.
- `builder-api:8001` ↔ `postgres-builder:5432`.
- `metrics-api:8002` ↔ `postgres-metrics:5432`.

Las bases de datos tendrán volúmenes persistentes independientes. Los servicios internos no expondrán sus puertos directamente a Internet.

## 2. Recursos recomendados de EC2

- Sistema operativo: Ubuntu Server 24.04 LTS.
- Instancia recomendada para comenzar: `t3.medium` (2 vCPU, 4 GB RAM).
- Almacenamiento: SSD EBS, recomendable 30 GB o más.
- Elastic IP: recomendable para mantener una dirección pública estable.

Una instancia `t3.small` de 2 GB puede servir para pruebas muy ligeras, pero existe riesgo de falta de memoria al construir y ejecutar todos los servicios.

## 3. Security Group

Configurar las siguientes reglas de entrada:

| Puerto | Protocolo | Origen | Uso |
|---|---|---|---|
| 22 | TCP | Tu IP pública | SSH |
| 80 | TCP | 0.0.0.0/0 | HTTP y validación Let's Encrypt |
| 443 | TCP | 0.0.0.0/0 | HTTPS |

No abrir los puertos 3000, 5432, 8000, 8001 ni 8002.

## 4. Dominios y DNS

Configurar tres registros DNS tipo A (o subdominios DuckDNS) apuntando a la Elastic IP de EC2:

1. `CMS_DOMAIN` → IP pública de EC2.
2. `BLOG_DOMAIN` → IP pública de EC2.
3. `METRICS_DOMAIN` → IP pública de EC2.

Los tres dominios deben resolver correctamente antes de solicitar los certificados TLS.

## 5. Estructura de carpetas en EC2

La estructura debe respetar las rutas utilizadas en `docker-compose.yml`:

```text
~/proyecto-cms/
├── api-cms/
├── blog-Vio/
├── Builder-API/
├── Metrics-API/
├── frontend-cms/
└── deploy/
    ├── docker-compose.yml
    ├── .env.production.example
    ├── .gitignore
    ├── AWS_DEPLOY.md
    ├── nginx/
    │   └── cms.conf.template
    └── scripts/
        ├── init-ssl.sh
        └── deploy.sh
```

El repositorio `landing-Vio` se mantiene independiente y no necesita clonarse en EC2 para construir el CMS: Builder publica los cambios en GitHub mediante su token.

## 6. Instalación de Docker en Ubuntu 24.04

Conectarse a EC2 mediante SSH y ejecutar:

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl

sudo install -m 0755 -d /etc/apt/keyrings

sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc

sudo chmod a+r /etc/apt/keyrings/docker.asc

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update

sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

sudo systemctl enable --now docker

sudo usermod -aG docker "$USER"
```

Cerrar la sesión SSH y volver a conectarse para aplicar el grupo Docker.

Comprobar:

```bash
docker --version
docker compose version
```

## 7. Clonar los repositorios

Crear la carpeta principal:

```bash
mkdir -p ~/proyecto-cms
cd ~/proyecto-cms
```

Clonar los repositorios:

```bash
git clone https://github.com/Eui18/Api_cms.git api-cms

git clone https://github.com/Eui18/blog-Vio.git blog-Vio

git clone https://github.com/Eui18/Builder-API.git Builder-API

git clone https://github.com/Eui18/Metrics-API.git Metrics-API

git clone https://github.com/Eui18/frontend-cms.git frontend-cms

git clone https://github.com/Eui18/proyecto-cms-deploy.git deploy
```

Si alguno de los repositorios es privado, configurar previamente la autenticación de GitHub en EC2.

Comprobar que todos los directorios existan:

```bash
ls -la ~/proyecto-cms
```

## 8. Configurar variables de producción

Entrar en la carpeta de despliegue:

```bash
cd ~/proyecto-cms/deploy
```

Crear el archivo privado de variables:

```bash
cp .env.production.example .env
chmod 600 .env
nano .env
```

Completar los siguientes valores:

- `CMS_DOMAIN`
- `METRICS_DOMAIN`
- `CERTBOT_EMAIL`
- `POSTGRES_CORE_PASSWORD`
- `POSTGRES_BUILDER_PASSWORD`
- `POSTGRES_METRICS_PASSWORD`
- `AUTH_SECRET_KEY`
- `ADMIN_BOOTSTRAP_USERNAME`
- `ADMIN_BOOTSTRAP_PASSWORD`
- `BUILDER_API_KEY`
- `METRICS_ADMIN_API_KEY`
- `GITHUB_TOKEN`
- `GITHUB_REPO`
- `GITHUB_BRANCH`
- `METRICS_INGEST_URL`
- `ALLOWED_ORIGINS`

Generar contraseñas y claves fuertes, únicas y privadas.

Importante: las contraseñas de PostgreSQL se utilizan dentro de las URL de conexión. Para evitar errores de codificación, utilizar contraseñas compatibles con URL o codificar correctamente los caracteres especiales.

Nunca subir el archivo `.env` a GitHub.

## 9. Comprobación de rutas y configuración

Antes de construir las imágenes:

```bash
docker compose config --quiet
```

Si no devuelve errores, comprobar que Docker pueda localizar los proyectos:

```bash
ls ../api-cms
ls ../Builder-API
ls ../Metrics-API
ls ../frontend-cms
```

También comprobar que los endpoints de healthcheck configurados en Compose existan en cada aplicación.

## 10. Certificados HTTPS

Los dominios deben resolver a la IP de EC2 y el puerto 80 debe estar accesible desde Internet.

Después, generar los certificados:

```bash
chmod +x scripts/init-ssl.sh scripts/deploy.sh

./scripts/init-ssl.sh
```

El script utiliza Certbot en modo standalone, por lo que el puerto 80 debe estar libre durante la solicitud inicial.

Después de generar los certificados, ejecutar:

```bash
./scripts/deploy.sh
```

**Nota sobre renovación:** la configuración actual del servicio Certbot no garantiza la renovación mientras Nginx ocupa el puerto 80. Antes de considerar el despliegue listo para producción, configurar la renovación con webroot o un procedimiento que detenga temporalmente Nginx, ejecute Certbot y lo vuelva a iniciar. No asumir que la renovación automática ya funciona.

## 11. Comprobar los servicios

Verificar los contenedores:

```bash
docker compose ps
```

Consultar logs:

```bash
docker compose logs -f cms-core builder-api metrics-api frontend-cms nginx
```

Verificar que todos los healthchecks estén correctos.

Probar desde el navegador:

- `https://CMS_DOMAIN`
- `https://METRICS_DOMAIN/api/health`

## 12. Actualizar el sistema

Cuando se publiquen cambios en alguno de los repositorios:

```bash
cd ~/proyecto-cms/api-cms
git pull

cd ~/proyecto-cms/deploy
./scripts/deploy.sh
```

Si se actualiza otro servicio, ejecutar `git pull` en su carpeta correspondiente antes de reconstruir.

## 13. Respaldos de bases de datos

Crear respaldos individuales:

```bash
docker compose exec -T postgres-core \
  pg_dump -U cms_user cms_db > backup_core.sql

docker compose exec -T postgres-builder \
  pg_dump -U builder_user builder_db > backup_builder.sql

docker compose exec -T postgres-metrics \
  pg_dump -U metrics_user metrics_db > backup_metrics.sql
```

Guardar los respaldos fuera de la instancia o en almacenamiento seguro de AWS.

Los volúmenes persistentes ayudan a conservar los datos al recrear contenedores, pero no sustituyen los respaldos.