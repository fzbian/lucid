---
trigger: always_on
---

## Project Overview

ATM is a multi-caja cash management system with:
- **Backend:** Go REST API (Gin framework) with MySQL database
- **Frontend:** React single-page application
- **Integrations:** Odoo POS system, WhatsApp notifications
- **Purpose:** Track financial transactions across multiple cash pools (caja 1: cash, caja 2: bank account)

The project is organized in two main directories:
- `/backend` - Go API server
- `/frontend` - React UI

---

## Development Commands

### Backend (Go)

**Setup:**
```bash
cd backend
go mod download
```

**Run in development:**
```bash
# Set required environment variables (see Environment Variables section)
go run main.go
```

**Build production binary:**
```bash
CGO_ENABLED=0 GOOS=linux go build -o atm main.go
```

**Generate/update Swagger documentation:**
```bash
# Install swag CLI if not present: go install github.com/swaggo/swag/cmd/swag@latest
swag init
```

**Database:**
- Uses MySQL (configured via `DB_URI` environment variable)
- Schema defined in `atm.sql`
- Migrations handled by GORM (models in `/backend/models/`)

### Frontend (React)

**Setup:**
```bash
cd frontend
npm install
```

**Run development server (includes backend server via concurrently):**
```bash
npm run dev
```

**Run frontend only (requires backend running separately):**
```bash
npm run start:client
```

**Run backend server only:**
```bash
npm run start:server
# or from root: npm start
```

**Build for production:**
```bash
npm run build
```

**Run production (builds frontend + starts backend):**
```bash
npm run start:prod
```

---

## Environment Variables

### Backend

Required for running the API:
```
API_PORT              # Server port (default: 8080)
DB_URI                # MySQL connection: mysql://user:password@host:port/database
NOTIFY_URL            # WhatsApp notifier base URL (for /whatsapp/send-text endpoint)
ODOO_URL              # Odoo instance URL
ODOO_DB               # Odoo database name
ODOO_USER             # Odoo username
ODOO_PASSWORD         # Odoo password
MYSQL_URI             # MySQL connection for Odoo cashout operations
```

See `backend/example.env` for a template.

### Frontend

No special environment configuration needed. Frontend communicates with backend via proxy configured in `package.json` (default: `http://localhost:8081`).

---

## Architecture & Codebase

### Backend Structure

**`main.go`**
- Server initialization and routing
- Reads `API_PORT` (default 8080)
- Initializes MySQL connection
- Sets up Gin with CORS middleware (allows all origins)
- Registers route groups under `/api` prefix
- Serves Swagger UI at `/swagger/index.html`

**`controllers/init.go`**
- Central route registration hub
- Initializes route groups for:
  - Categorias (transaction categories)
  - Transacciones (CRUD operations)
  - Caja (balance queries)
  - Logs (audit trail)
  - Resumen (financial summaries)
  - Notify (notification testing)
  - Odoo (POS cashout & listing)
  - Cuenta (bank account operations)
  - Limpiar (database cleanup - development only)

**`controllers/handlers.go`** (1017 lines)
- All HTTP handlers with request validation
- Business logic for transaction balance checking
- Swagger documentation (struct comments)
- Consistent error handling with JSON responses
- Notification integration

**`models/`**
- `categoria.go` - Categories (INGRESO/EGRESO types)
- `transaccion.go` - Transactions with multi-caja support
- `caja.go` - Cash register balances (caja 1 & 2)

**`database/database.go`**
- MySQL connection via GORM ORM
- Reads `DB_URI` environment variable
- Singleton pattern for shared DB connection

**`odoo/`**
- `client.go` - Odoo RPC client (JSON-RPC 2.0)
- `cashout.go` - POS cashout operations and POS listing

**`notify/notifier.go`**
- WhatsApp notification sender
- Sends to "atm" chat (transactions) or "retiradas" chat (cashouts)

### Frontend Structure

**`src/`**
- `index.js` - React app entry point
- `api.js` - Core API client for ATM transactions
- `usersApi.js` - User-related API calls
- `carteraApi.js` - Portfolio/cartera API integration
- `auth.js` - Authentication logic
- `mutations.js` - API mutation operations
- `theme.js` - Styling configuration
- `formatMoney.js` - Currency formatting utility
- `dateFormat.js` - Date formatting utility
- `useTimeout.js` - Custom hook for timeout handling

**`src/components/`**
- `Header.js` - App header
- `BottomNav.js` - Bottom navigation
- `Button.js` - Reusable button component
- `Notifications.js` - Notification display
- `Preloader.js` - Loading spinner
- `ServerDown.js` - Server unavailable view

**`src/views/`**
- Various page views/screens

---

## Key Business Logic

### Multi-Caja System
- **Caja 1 (ID: 1)** - "Efectivo" (cash)
- **Caja 2 (ID: 2)** - "Cuenta bancaria" (bank account)
- All transactions must specify a `caja_id`
- Balances are tracked separately per caja

### Transaction Validation
- When creating/updating EGRESO (withdrawal) transactions: validates balance in the specified caja
- Returns 409 Conflict with balance details if insufficient funds
- INGRESO (deposit) transactions have no balance restrictions

### Balance Query Modes
- `GET /api/caja?solo_caja=true` - Returns only local caja balances (caja 1 + 2)
- `GET /api/caja` - Returns local balances + Odoo POS aggregated balances by location

### Odoo Cashout Integration
- `POST /api/odoo/cashout` - Performs POS cash-out
- Always sends notification to "retiradas" chat
- If `categoria_id == 16` (Efectivos Puntos de Venta):
  - Creates local INGRESO transaction in caja_id=1
  - Sends additional notification to "atm" chat
- If `categoria_id != 16`:
  - No local transaction created
  - Only "retiradas" notification sent

### Audit Trail
- All transaction changes recorded in database via triggers
- Tracks which user made each change

---

## API Endpoints Summary

**Balance:**
- `GET /api/caja` - Balance (local + Odoo)
- `GET /api/caja?solo_caja=true` - Local balances only

**Transactions:**
- `GET /api/transacciones` - List with filters (limit, from, to, tipo, descripcion, usuario, caja_id)
- `POST /api/transacciones` - Create transaction
- `GET /api/transacciones/{id}` - Get by ID
- `PUT /api/transacciones/{id}` - Update transaction
- `DELETE /api/transacciones/{id}` - Delete transaction

**Categories:**
- `GET /api/categorias` - List all
- `POST /api/categorias` - Create
- `GET /api/categorias/{id}` - Get by ID
- `PUT /api/categorias/{id}` - Update
- `DELETE /api/categorias/{id}` - Delete

**Odoo Integration:**
- `GET /api/odoo/pos` - List available POS terminals
- `POST /api/odoo/cashout` - Perform POS cash-out

**Other:**
- `GET /api/logs` - Transaction audit logs
- `GET /api/resumen` - Financial summary
- `POST /api/cuenta` - Bank account withdrawal
- `GET /swagger/index.html` - Swagger API documentation

---

## Testing & Debugging

**API Documentation:**
- Swagger UI available at `http://localhost:8080/swagger/index.html`
- Auto-generated from Go handler comments

**Database:**
- Connect via MySQL client: `mysql -u <user> -p <database>`
- Schema in `atm.sql`

**Common Issues:**
- **Backend won't start:** Check all environment variables are set
- **Frontend can't connect to backend:** Verify proxy in `frontend/package.json` and backend `API_PORT`
- **MySQL connection fails:** Verify `DB_URI` format and MySQL is running
- **Odoo integration errors:** Check `ODOO_*` env vars and Odoo instance is accessible

---

## Important Notes

- Frontend and backend communicate via REST API (proxy in development)
- Money formatting follows Colombian convention: thousands with `.`, decimals with `,`
- Timestamps use RFC3339 format with timezone
- All transaction amounts in integer units (no floating point)
- CORS is open (`*`) - suitable for development/internal use
- Swagger docs auto-generated from handler comments in `controllers/handlers.go`
