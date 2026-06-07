# 🚀 Prismatic Platform - Quick Start Guide

**Last Updated**: 2025-10-11, 23:50 CET
**Status**: ✅ Ready for Testing (Week 1, 72% complete)

---

## ⚡ Quick Commands

### Start Server (Clean)
```bash
# Kill any existing processes
pkill -9 beam.smp

# Navigate to project
cd /Users/korczis/dev/prismatic-platform

# Start server with IEx
iex -S mix phx.server
```

### Test Endpoints
```bash
# Health check
curl http://localhost:4000/api/health | jq

# Pricing page (browser)
open http://localhost:4000/pricing

# Landing page
open http://localhost:4000/
```

### Development Workflow
```bash
# Install dependencies
mix deps.get

# Clean build
mix clean && mix compile

# Run tests
mix test

# Database operations
mix ecto.create          # Create database
mix ecto.migrate         # Run migrations
mix ecto.reset          # Drop, create, migrate
```

---

## 📊 Current State (2025-10-11)

### ✅ Working Features
- Health endpoint (`/api/health`) - Returns comprehensive system status
- Pricing page (`/pricing`) - Beautiful Flowbite UI with 3 tiers
- Payment infrastructure (database schema, billing context, LiveViews)
- Server compilation (all 2,034 lines of agent code working)
- Asset compilation (esbuild completes in 48ms)

### 🔧 Recent Fixes
- ✅ JavaScript syntax error in hooks.js (esbuild now works)
- ✅ Pricing page ArgumentError (nil Stripe price IDs handled)
- ✅ Server compilation verified (all code compiles successfully)

### 🟡 Known Issues
- Multiple background server instances (manual cleanup: `pkill -9 beam.smp`)
- 29 compilation warnings (non-blocking, deferred to Week 2)
- Stripe API keys not configured (optional, pricing page works with test values)

---

## 🎯 Week 1 Roadmap (Days 1-5)

### ✅ Completed (Days 1-2, 72%)
- [x] Server stability infrastructure (health endpoint, tests, runbook)
- [x] Payment infrastructure Phase 1-3 (database, LiveViews, config)
- [x] Bug fixes (JavaScript, pricing page, compilation)

### 🔄 In Progress (Day 2-3)
- [ ] Clean server restart and verification
- [ ] Stripe account setup (optional, ~30 min manual work)

### 📅 Upcoming (Days 3-5)
- **Day 3 (Wed)**: Stripe webhook handler implementation
- **Day 4 (Thu)**: Subscription management page
- **Day 5 (Fri)**: Feature gating (investigation limits, API access)

---

## 💰 Payment Infrastructure Overview

### Database Schema
**File**: `apps/prismatic_web/priv/repo/migrations/20251011230000_create_subscriptions.exs`

**Tables**:
- `subscriptions` - Stores user subscription data
  - `user_id` → references users
  - `stripe_customer_id`, `stripe_subscription_id`, `stripe_price_id`
  - `tier` (starter, professional, enterprise)
  - `status` (trialing, active, past_due, canceled)
  - `trial_end`, `current_period_start`, `current_period_end`
  - `investigations_limit`, `users_limit`, `api_enabled`

### Pricing Tiers
| Tier | Monthly | Annual | Features |
|------|---------|--------|----------|
| **Starter** | €299 | €2,990 | 1 user, 50 investigations/month |
| **Professional** | €999 | €9,990 | 5 users, 500 investigations/month, API |
| **Enterprise** | €4,999 | Custom | 20+ users, unlimited investigations |

### Routes
- `GET /pricing` - Public pricing page (PricingLive)
- `GET /billing/success` - Stripe checkout success callback (SuccessLive)
- `GET /api/health` - Health check endpoint (HealthController)

---

## 🗂️ Project Structure

### Key Directories
```
prismatic-platform/
├── apps/
│   ├── prismatic_web/          # Phoenix web interface
│   │   ├── lib/
│   │   │   ├── controllers/    # API controllers
│   │   │   ├── live/           # LiveView modules
│   │   │   │   └── billing/    # Payment LiveViews
│   │   │   └── components/     # Reusable UI components
│   │   ├── assets/
│   │   │   └── js/hooks.js     # LiveView JavaScript hooks
│   │   └── priv/repo/migrations/
│   ├── prismatic/              # Core business logic
│   ├── prismatic_core/         # Storage traits
│   └── prismatic_agents/       # Agent runtime (180+ agents)
├── config/
│   ├── config.exs              # Global config
│   ├── dev.exs                 # Development config
│   └── test.exs                # Test config
├── WEEK_1_ACTION_PLAN.md       # Detailed week 1 plan
├── BRUTAL_HONEST_AUDIT.md      # Reality check audit
└── QUICK_START_GUIDE.md        # This file
```

### Important Files (Modified This Session)
1. `apps/prismatic_web/assets/js/hooks.js` (line 2667-2671)
2. `apps/prismatic_web/lib/prismatic_web/live/billing/pricing_live.ex` (line 22-26)

---

## 🔐 Configuration

### Stripe (Development Mode)
**File**: `config/dev.exs` (lines 376-396)

**Environment Variables** (optional):
```bash
export STRIPE_SECRET_KEY="sk_test_YOUR_KEY"
export STRIPE_PUBLIC_KEY="pk_test_YOUR_KEY"
export STRIPE_WEBHOOK_SECRET="whsec_YOUR_SECRET"
export STRIPE_PRICE_STARTER_MONTHLY="price_abc123"
# ... etc
```

**Fallback Values**: Test price IDs (`price_starter_monthly_test`, etc.) used if not set

### Database
**File**: `config/dev.exs` (lines 68-96)

```elixir
config :prismatic, Prismatic.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_dev"
```

---

## 🧪 Testing

### Health Check
```bash
curl http://localhost:4000/api/health | jq
```

**Expected Response**:
```json
{
  "status": "healthy",
  "timestamp": "2025-10-11T...",
  "version": "0.1.0",
  "components": {
    "database": {"status": "healthy"},
    "ets_tables": {"status": "degraded", "tables": {...}},
    "supervisors": {"status": "healthy"},
    "pubsub": {"status": "healthy"}
  }
}
```

### Pricing Page
```bash
open http://localhost:4000/pricing
```

**Expected**: Beautiful Flowbite card-based pricing page with:
- 3 pricing tiers (Starter, Professional, Enterprise)
- Monthly/Annual toggle
- "Start Free Trial" buttons
- Responsive design (mobile, tablet, desktop)
- Dark mode support

---

## 📚 Documentation

### Week 1 Documents
- **[WEEK_1_ACTION_PLAN.md](WEEK_1_ACTION_PLAN.md)** - Detailed execution plan (updated with progress)
- **[BRUTAL_HONEST_AUDIT.md](../reports/BRUTAL_HONEST_AUDIT.md)** - Reality check of current state
- **[Session Report](.claude/todos/2025/10/11/2025-10-11-23-50-week1-bug-fixes-session.md)** - This session's detailed report

### Technical Documentation
- **[CLAUDE.md](../../CLAUDE.md)** - Project overview and architecture
- **[Agent Registry](.claude/AGENT_REGISTRY.md)** - 180+ available agents
- **[MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md)** - Multi-instance coordination

---

## 🆘 Troubleshooting

### Server Won't Start
```bash
# Check for existing processes
lsof -ti:4000

# Kill all BEAM processes
pkill -9 beam.smp

# Restart
iex -S mix phx.server
```

### Port Already in Use
```bash
# Find process on port 4000
lsof -ti:4000 | xargs kill -9

# Or kill all BEAM
pkill -9 beam.smp
```

### Compilation Errors
```bash
# Clean rebuild
mix clean
mix deps.get
mix compile
```

### Asset Build Fails
```bash
cd apps/prismatic_web/assets
npm install
npx esbuild js/app.js --bundle --outdir=../priv/static/assets
```

---

## 🎯 Next Session Checklist

Before starting next coding session:

1. ✅ Kill all background processes: `pkill -9 beam.smp`
2. ✅ Start clean server: `iex -S mix phx.server`
3. ✅ Verify health: `curl http://localhost:4000/api/health | jq`
4. ✅ Test pricing: `open http://localhost:4000/pricing`
5. ✅ Review WEEK_1_ACTION_PLAN.md for current status
6. 🟡 (Optional) Setup Stripe account for Day 3 webhook work

**Expected Completion**: All steps complete in <5 minutes

---

**Status**: 🟢 **READY FOR TESTING**
**Progress**: Week 1 Foundation - 72% Complete
**Next Milestone**: Stripe Webhook Handler (Day 3)

---

_Last verified: 2025-10-11, 23:50 CET_
_All code compiles successfully, health endpoint working, pricing page functional_

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
