# ATM Monorepo (Frontend + Backend)

Este repositorio queda dockerizado como monorepo con dos servicios para producción:

- `frontend` (React build + servidor Node/Express)
- `backend` (API Go + GORM)

La base de datos MySQL se asume externa (por ejemplo, otro proyecto en Coolify).

El archivo de entorno único es `example.env`.

## Conexiones (configuración única)

- Frontend (browser) -> Frontend server: rutas locales (`/api`, `/uploads`, `/external/upload`)
- Frontend server -> Backend API: `API_BASE`
- Frontend server -> API externa de imágenes: `IMAGE_UPLOAD_BASE`
- Backend API -> MySQL externo: `DB_URI` / `MYSQL_URI`
- Backend API -> APIs externas (Odoo/Notify): `ODOO_*`, `NOTIFY_*`

## Estructura

- `frontend/`
- `backend/`
- `docker-compose.yml`
- `example.env`

## Levantar local con Docker

1. Crear `.env` desde `example.env`:

```bash
cp example.env .env
```

2. Ajustar credenciales en `.env` (DB externa, Odoo, Notify).

3. Construir y levantar:

```bash
docker compose -f docker-compose.yml -f docker-compose.local.yml --env-file .env up -d --build
```

4. URLs:

- Frontend: `http://localhost:8082`
- Backend: `http://localhost:8080`
- Swagger: `http://localhost:8080/swagger/index.html`

5. Detener:

```bash
docker compose -f docker-compose.yml -f docker-compose.local.yml down
```

Para borrar también volúmenes:

```bash
docker compose -f docker-compose.yml -f docker-compose.local.yml down -v
```

## Despliegue en Coolify (desde GitHub)

1. Sube este repo a GitHub.
2. En Coolify, crea un recurso tipo **Docker Compose** desde ese repositorio.
3. Usa `docker-compose.yml` de la raíz.
4. Copia variables de `example.env` en el panel de Environment de Coolify.
5. Marca `frontend` como servicio público (puerto interno `8082`).
6. Deja `backend` interno (sin exposición pública, salvo que la necesites).

Notas:

- `API_BASE` debe quedar en `http://backend:8080` para comunicación interna entre contenedores.
- `DB_URI` y `MYSQL_URI` deben apuntar a tu MySQL ya existente.
- `IMAGE_UPLOAD_BASE` define el proveedor externo de subida de imágenes, sin hardcodearlo en React.
