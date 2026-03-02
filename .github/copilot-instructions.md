# ATM Project - Copilot Instructions

## Build, Test, and Run Commands

### Development

**Full stack (recommended)**:
```bash
cd frontend
npm run dev              # React dev server (3000) + Go backend (8080)
npm run dev:fast         # Skip DB migrations for faster startup
```

**Individual services**:
```bash
cd frontend
npm run dev:frontend     # React only (port 3000)
npm run dev:backend      # Go backend only (port 8080)
```

**Production**:
```bash
cd frontend
npm run build            # Build React app
npm run start:prod       # Serve production build with backend

# Or build backend binary directly:
cd backend
go build -o atm main.go
./atm
```

### Testing

Tests are currently disabled:
```bash
cd frontend
npm test                 # Returns success without running tests
```

No Go tests exist in the backend.

### Swagger Documentation

The backend auto-generates Swagger docs. After modifying handler comments:
```bash
cd backend
swag init                # Regenerate docs/swagger.json
```

View documentation at: `http://localhost:8080/swagger/index.html`

## Architecture Overview

### Backend (Go)

**Stack**: Gin framework + MySQL (GORM) + Swagger

**Key packages**:
- `main.go` - Entry point, router setup, CORS, Swagger config
- `controllers/` - HTTP handlers organized by domain
- `models/` - GORM data models
- `database/` - MySQL connection and auto-migration
- `odoo/` - JSON-RPC client for Odoo POS integration
- `notify/` - Chat notification system (routes to "atm" or "gastos" channels)

**Domain concepts**:
- **Multi-caja (Box)**: Two cash boxes tracked separately
  - `caja_id = 1` → Efectivo (Cash)
  - `caja_id = 2` → Cuenta bancaria (Bank Account)
- **Transaccion**: Every transaction **requires** `caja_id` field
  - INGRESO (Income) - adds to box balance
  - EGRESO (Expense) - validates sufficient balance in specific box
- **Cashout**: Odoo POS withdrawal
  - If `categoria_id == 16`, creates local INGRESO transaction + notifies "atm" chat
  - Otherwise, only notifies "gastos" chat
- **Balance validation**: EGRESO transactions are validated per box - each box tracks its own balance independently

**Route registration pattern**:
All routes are registered in `controllers/init.go` via `RegisterXxxRoutes(api)` functions, then called from `main.go`.

**Database migrations**:
Run automatically on startup unless `DB_SKIP_MIGRATIONS=1` environment variable is set.

### Frontend (React)

**Stack**: Create React App + React Router + Tailwind CSS

**Key structure**:
- `views/` - Page-level components (Dashboard, Movements, Wallet, Reports, Admin, etc.)
- `components/` - Reusable UI (Header, Sidebar, BottomNav, Layout)
- `context/RoleContext.js` - Role-based access control (RBAC)
- `api.js` - Centralized API client with configurable base URL
- `auth.js` - Authentication helpers (token management)

**API configuration**:
The frontend loads API base URL from `public/config.json`:
```json
{ "apiBase": "http://remote-api.com" }
```
- If not found or empty, defaults to same-origin (`''`)
- Special routes (`/usuarios`, `/login`) always use local origin
- Uses `apiFetch()` wrapper for all HTTP requests

**Routing patterns**:
- `<RequireAuth>` - Protected routes requiring authentication
- `<RequireAdmin>` - Admin-only routes
- `<DesktopOnlyGuard>` - Multi-device support

### Integrations

**Odoo (POS)**:
- Cashout operations: `POST /api/odoo/cashout`
- List POS terminals: `GET /api/odoo/pos`
- Get billing data: `GET /api/odoo/billing`
- Integration via JSON-RPC in `backend/odoo/` package

**Notifications**:
- Backend-managed chat messaging system
- Routes to two channels: "atm" (transactions) and "gastos" (cashouts)
- Frontend never calls notify endpoints directly

## Key Conventions

### Backend

**Controller pattern**:
```go
// Handler with Swagger comments
// @Summary Get cash balance
// @Tags caja
// @Produce json
// @Param solo_caja query bool false "Local balance only"
// @Success 200 {object} models.CajaResponse
// @Router /api/caja [get]
func GetCaja(c *gin.Context) { ... }
```

**Error responses**:
```go
c.JSON(409, gin.H{
    "error": "Saldo insuficiente en la caja",
    "saldo_actual": balance,
    "monto_solicitado": amount,
    "caja_id": cajaID,
})
```

**Multi-caja handling**:
- **Always** require `caja_id` in transaction creation/update
- Validate EGRESO against specific box balance
- Use GORM's `Where("caja_id = ?", cajaID)` for filtered queries

**GORM model pattern**:
```go
type Transaccion struct {
    ID          uint      `gorm:"primaryKey" json:"id"`
    CategoriaID uint      `gorm:"not null" json:"categoria_id"`
    CajaID      uint      `gorm:"not null;default:1" json:"caja_id"`
    Monto       float64   `gorm:"not null" json:"monto"`
    Fecha       time.Time `gorm:"autoCreateTime" json:"fecha"`
}
```

### Frontend

**API calls**:
```javascript
import { apiFetch } from './api';

// Always use apiFetch for HTTP requests
const res = await apiFetch('/api/transacciones', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ caja_id: 1, monto: 50000, ... })
});
```

**Caja ID display mapping**:
```javascript
const cajaLabel = caja_id === 1 ? 'Efectivo' : 'Cuenta bancaria';
```

**Role-based rendering**:
```javascript
import { useRole } from './context/RoleContext';

function AdminPanel() {
    const { role } = useRole();
    if (role !== 'admin') return <Navigate to="/" />;
    // ... admin UI
}
```

**Money formatting**:
Use `formatMoney.js` for consistent currency display (thousands with `.`, decimals with `,`).

## Environment Variables

Create `backend/.env` from `backend/example.env`:

```env
DB_URI=mysql://user:pass@host:port/database
API_PORT=8080
ODOO_URL=http://odoo-server:8069/
ODOO_DB=database_name
ODOO_USER=email@example.com
ODOO_PASSWORD=password
NOTIFY_URL=http://notification-service
NOTIFY_APIKEY=api-key
NOTIFY_NUMBER=phone-number
```

**Frontend**: No `.env` needed. Configuration comes from `public/config.json`.

## Important Gotchas

### Multi-caja Balance Validation

**CRITICAL**: When creating or updating EGRESO transactions:
1. The validation checks balance of the **specific** `caja_id` provided
2. Each box has independent balance tracking
3. Frontend must always send `caja_id` with transactions
4. Never assume box 1 when processing transactions

Example validation flow:
```go
// Get balance for specific box
var balance float64
DB.Model(&models.Transaccion{}).
    Where("caja_id = ?", cajaID).
    Select("COALESCE(SUM(CASE WHEN categoria.tipo = 'INGRESO' THEN monto ELSE -monto END), 0)").
    Joins("JOIN categorias ON transacciones.categoria_id = categorias.id").
    Scan(&balance)

if balance < amount {
    return c.JSON(409, gin.H{"error": "Saldo insuficiente", ...})
}
```

### Cashout Category 16 Special Handling

When `categoria_id == 16` in cashout:
1. Backend creates local INGRESO transaction with `caja_id = 1`
2. Sends notification to "atm" chat (like regular transaction)
3. Also sends notification to "gastos" chat

Any other `categoria_id`: only notifies "gastos" chat.

### Frontend API Routing

Routes to local origin (ignore `apiBase`):
- `/usuarios` - User management (served by frontend's Express server)
- `/login` - Authentication
- `/config.json` - Config file

All other API routes use `apiBase` from config.

### CORS

Backend has CORS enabled for all origins - no special handling needed in development.

## Adding Features

### New API Endpoint

1. Add handler in `backend/controllers/{domain}_controller.go`
2. Add Swagger documentation comments above handler
3. Register route in `controllers/init.go` (in appropriate `RegisterXxxRoutes()`)
4. Add frontend API call using `apiFetch()`
5. Create/update view component

### New Transaction Type

1. Add category to database via admin UI or direct DB insert
2. Set `tipo` (INGRESO/EGRESO) in `categorias` table
3. Frontend automatically picks up new categories from `GET /api/categorias`
4. No code changes needed unless special validation required

### Modifying Balance Logic

1. Review transaction controller EGRESO validation (`controllers/handlers.go`)
2. Update caja endpoint if balance calculation changes (`controllers/handlers.go`)
3. Test with both `caja_id = 1` and `caja_id = 2`
4. Update frontend to display correct `saldo_caja` vs `saldo_caja2` labels

## Useful References

- **Backend API Docs**: `backend/README.md` (comprehensive API reference in Spanish)
- **Swagger UI**: http://localhost:8080/swagger/index.html
- **Package structure**: See `go list ./...` output for all packages
- **Frontend proxy**: Dev server proxies to `http://localhost:8080` (see `package.json`)
