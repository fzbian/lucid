---
trigger: always_on
---

Arquitectura del Proyecto
La siguiente estructura es una guía de referencia para organizar el proyecto. No todos los directorios y archivos son obligatorios — utiliza únicamente lo que sea necesario según las necesidades específicas del proyecto.

Frontend (ts o js) es solo un ejemplo, depende de que lenguajes este usando el proyecto

my-app-frontend/
├── package.json
├── README.md
├── .gitignore
├── public/
│   ├── index.html
│   └── favicon.ico
├── node_modules/
└── src/
    ├── assets/          # Imágenes, fuentes, íconos
    ├── components/      # Componentes reutilizables de UI
    │   ├── Button.tsx
    │   ├── Header.tsx
    │   └── common/
    ├── pages/           # Vistas específicas de rutas
    │   ├── Home.tsx
    │   ├── About.tsx
    │   └── Dashboard.tsx
    ├── hooks/           # Custom hooks
    │   └── useAuth.ts
    ├── utils/           # Funciones utilitarias
    │   ├── formatDate.ts
    │   └── formatDec.ts
    ├── services/        # Lógica de integración con APIs
    │   └── api.ts
    ├── store/           # Estado global (Redux, Zustand, etc.)
    │   ├── authSlice.ts
    │   └── store.ts
    ├── App.tsx
    ├── index.tsx
    └── styles.css

Backend (varia dependiendo del lenguaje de programacion) solo manten la arquitectura de organizacion de archivos

my-app-backend/
├── package.json
├── .env
├── .gitignore
├── node_modules/
├── README.md
├── server.ts           # (o app.ts) Punto de entrada
└── src/
    ├── config/         # Configuración (DB, variables)
    │   ├── db.ts
    │   └── default.ts
    ├── models/         # Esquemas de base de datos
    │   ├── User.ts
    │   └── Product.ts
    ├── routes/         # Definición de rutas
    │   ├── index.ts
    │   ├── userRoutes.ts
    │   └── productRoutes.ts
    ├── controllers/    # Manejo de requests
    │   ├── userController.ts
    │   └── productController.ts
    ├── services/       # Lógica de negocio
    │   ├── userService.ts
    │   └── productService.ts
    ├── middleware/     # Middlewares (auth, logging)
    │   ├── auth.ts
    │   └── logger.ts
    └── utils/          # Utilidades
        └── emailSender.ts

Notas

- Esta estructura sigue el patrón de separación de responsabilidades
- Adapta los directorios según el stack tecnológico utilizado
- Para proyectos pequeños, puedes simplificar eliminando carpetas innecesarias
- Para proyectos grandes, puedes expandir agregando más subdirectorios según sea necesario