# Prismatic Perimeter - Standalone Swagger UI Server

## 🎯 Účel

**Minimální Phoenix server JEN pro Swagger UI dokumentaci**

- ✅ ŽÁDNÁ business logika
- ✅ ŽÁDNÉ databáze
- ✅ ŽÁDNÉ external services
- ✅ Jen 4 dependencies (Phoenix, Bandit, OpenAPI Spex, Jason)
- ✅ Kompiluje se 15 souborů (místo 80+)
- ✅ Startuje <5 sekund

## 🚀 Spuštění

### Metoda 1: Shell script (doporučeno)
```bash
cd apps/prismatic_perimeter_web
./start_swagger.sh
```

### Metoda 2: Ruční spuštění
```bash
cd apps/prismatic_perimeter_web
export STANDALONE=true
export MIX_ENV=dev
iex -S mix phx.server
```

### Metoda 3: Background daemon
```bash
cd apps/prismatic_perimeter_web
STANDALONE=true MIX_ENV=dev mix phx.server &
```

## 📖 Dostupné Endpointy

Po startu serveru:

| Endpoint | URL | Popis |
|----------|-----|-------|
| **Swagger UI** | http://localhost:4001/api/perimeter/swagger | Interaktivní API dokumentace |
| **Health Check** | http://localhost:4001/health | Jednoduchý health check |
| **OpenAPI Spec** | http://localhost:4001/api/perimeter/openapi.json | JSON specifikace |

## 🔧 Jak to funguje

### Standalone Mode
- Nastavit env variable: `STANDALONE=true`
- Startuje `ApplicationStandalone` místo `Application`
- Kompiluje JEN:
  - Phoenix Endpoint
  - Router
  - Health Controller
  - OpenAPI Controller
  - Schemas (pro OpenAPI spec)

### Full Mode (s business logikou)
- Bez `STANDALONE=true`
- Startuje `Application` s 18 GenServers
- Kompiluje všech 80+ souborů
- Vyžaduje všechny umbrella dependencies

## 📦 Dependencies

### Standalone Mode (4 deps)
```elixir
{:phoenix, "~> 1.8.3"}
{:bandit, "~> 1.5"}
{:open_api_spex, "~> 3.12"}
{:jason, "~> 1.4"}
```

### Full Mode (+18 deps)
Všechny umbrella dependencies + security + PDF + atd.

## 🛠️ Konfigurace

### Port (dev)
`apps/prismatic_perimeter_web/config/dev.exs`:
```elixir
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4001]
```

### Standalone vs Full
`mix.exs` automaticky detekuje:
```elixir
# Standalone
export STANDALONE=true

# Full
unset STANDALONE
```

## ⚠️ Omezení Standalone Módu

❌ **NEFUNGUJE**:
- API endpointy (`/api/v1/*`) - vrací 404
- Business logika (Security Rating, Asset Discovery, atd.)
- Databázové operace
- PDF generování
- Authentication/Authorization

✅ **FUNGUJE**:
- Swagger UI (kompletní API dokumentace)
- OpenAPI spec
- Health check
- Router (vidíš všechny routes, ale nemusí fungovat)

## 🎨 Use Cases

### 1. API Documentation Development
Pracuješ na API schemat bez nutnosti spouštět celý backend:
```bash
STANDALONE=true iex -S mix phx.server
# Edituj schemas v lib/perimeter_web/schemas/
# Hot reload v browseru
```

### 2. Frontend Development
Frontend vývojář potřebuje API spec bez backendu:
```bash
./start_swagger.sh
# Sdílíš http://localhost:4001/api/perimeter/openapi.json
```

### 3. Quick Demo
Rychlá prezentace API bez setup:
```bash
STANDALONE=true mix phx.server &
open http://localhost:4001/api/perimeter/swagger
```

## 📝 Poznámky

- **Warnings při startu**: Normální - controller moduly neexistují ve standalone módu
- **404 na API routes**: Očekávané - business logika není zkompilovaná
- **Performance**: Velmi rychlý start (~3s) díky minimálním deps

## 🔄 Přepnutí z Standalone na Full

```bash
# Zastavit standalone
pkill -f "beam.*prismatic_perimeter"

# Spustit full mode (z root umbrella)
cd /path/to/prismatic-platform
iex -S mix phx.server  # Spustí celou umbrella
```

## 🏗️ Architektura

```
ApplicationStandalone
└── PrismaticPerimeterWeb.Endpoint
    └── Router
        ├── /health → HealthController
        ├── /api/perimeter/swagger → SwaggerUI
        └── /api/perimeter/openapi.json → OpenAPIController
```

vs Full Mode:

```
Application
├── Endpoint
├── Telemetry
├── Security.Authentication
├── Security.RateLimiter
├── Monitoring.MetricsCollector
├── Monitoring.HealthCheck
├── AttackSurface.MonitorSupervisor
├── ThreatIntelligence.Aggregator
├── Compliance.Assessor
├── Risk.UnifiedScorer
└── ... (18+ services celkem)
```

---

**Created**: 2026-01-30
**Author**: Claude + Prismatic Team
**Status**: Production Ready
**License**: Proprietary

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
