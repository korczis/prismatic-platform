# 🦅 HAWKEYE Local Testing Guide

**Complete setup guide for HAWKEYE visitor intelligence local testing**

## 📋 Quick Start Checklist

### Prerequisites ✅
- [x] Docker & Docker Compose installed
- [x] Elixir 1.17+ and Erlang/OTP 26+
- [x] PostgreSQL, Redis, Meilisearch (via Docker)
- [x] Git repository cloned

### 1. Infrastructure Setup (5 minutes)

```bash
# Start required services
docker-compose -f docker-compose.dev.yml up -d

# Verify services are healthy
docker-compose -f docker-compose.dev.yml ps
# Should show: postgres, redis, meilisearch all "Up"

# Install dependencies
mix deps.get
```

### 2. Database Setup (2 minutes)

```bash
# Create and migrate database
mix ecto.setup

# Verify database connection
mix ecto.migrate --to 0
mix ecto.migrate
```

### 3. Environment Configuration (1 minute)

```bash
# Set HAWKEYE demo mode for full local testing
export HAWKEYE_MODE=demo

# Verify configuration
echo "HAWKEYE_MODE: $HAWKEYE_MODE"
```

### 4. Demo Data Creation (2 minutes)

```bash
# Create demo account and populate mock data
mix hawkeye.demo

# Expected output:
# ✅ Demo account ready!
#    📧 Email: demo@hawkeye.app
#    🔑 Password: demo123456
#    🌐 Login at: http://localhost:4000
# ✅ Mock data populated!
```

### 5. Pipeline Verification (3 minutes)

```bash
# Run comprehensive verification
mix hawkeye.verify

# Expected score: 90%+ for healthy system
# If score < 90%, review error messages
```

### 6. Start Visitor Simulation (2 minutes)

```bash
# Start continuous visitor simulation (10 events/min)
mix hawkeye.simulate &

# Or run burst test
mix hawkeye.simulate --burst 50 --quiet
```

### 7. Start Phoenix Server (1 minute)

```bash
# Start web interface
mix phx.server

# Open browser: http://localhost:4000
# Login: demo@hawkeye.app / demo123456
```

### 8. Automated Verification (30 seconds) ✅ NEW!

```bash
# Run automated smoke test (replaces manual DevTools checking)
# Default: checks port 4001
./verify-hawkeye-local

# Override port if needed
HAWKEYE_PORT=4002 ./verify-hawkeye-local

# Expected output: 4/4 tests passed
# ✅ Register page HTTP 200
# ✅ Assets available (app.js, app.css)
# ✅ WebSocket endpoint reachable
# ✅ LiveView connectivity confirmed
```

### ⚡ Total Setup Time: ~15 minutes

---

## 🎯 Testing Scenarios

### Scenario 1: Basic Visitor Tracking

**Objective**: Verify visitor events are captured and displayed

**Steps**:
1. Login to HAWKEYE dashboard
2. Navigate to Visitor Intelligence dashboard
3. Verify mock visitor sessions are displayed
4. Check real-time updates (new events every 10s in simulation)

**Expected Results**:
- Recent company visitors panel shows 5 companies
- Visitor activity timeline shows activity
- Real-time updates occur automatically

### Scenario 2: Company Enrichment

**Objective**: Test company identification from IP addresses

**Steps**:
1. Generate events with specific company filter:
   ```bash
   mix hawkeye.simulate --company acme --burst 10
   ```
2. View dashboard for Acme Corp visitor sessions
3. Verify enrichment data (industry, size, etc.)

**Expected Results**:
- Company name: "Acme Corporation"
- Industry: "Technology"
- Size: "Enterprise (500+ employees)"
- Lead score: 85+

### Scenario 3: Lead Scoring Pipeline

**Objective**: Verify intent classification and scoring

**Steps**:
1. Check lead scores in visitor intelligence dashboard
2. Run scoring verification:
   ```bash
   mix hawkeye.verify --scoring
   ```
3. Verify intent classifications (hot/warm/cool/cold)

**Expected Results**:
- High intent visitors (pricing page visits): hot/warm classification
- Low intent visitors (blog readers): cool/cold classification
- Engagement scores correlate with page types

### Scenario 4: Email Flow (Local)

**Objective**: Test email notifications and deliverability

**Steps**:
1. Navigate to: http://localhost:4000/dev/mailbox
2. Verify Swoosh Local Adapter is configured
3. Check for demo notification emails
4. Test email preview functionality

**Expected Results**:
- Local mailbox interface accessible
- Demo emails visible in preview
- Email templates render correctly

### Scenario 5: Performance Testing

**Objective**: Verify system performance under load

**Steps**:
1. Run performance benchmarks:
   ```bash
   mix hawkeye.verify --performance
   ```
2. Generate burst events:
   ```bash
   mix hawkeye.simulate --burst 1000 --rate 60
   ```
3. Monitor system resources

**Expected Results**:
- Event processing: <100ms average latency
- Database writes: >100 writes/sec
- Memory usage: <500MB
- Zero errors in event processing

---

## 🔧 Configuration Options

### Environment Modes

| Mode | Description | API Calls | Use Case |
|------|-------------|-----------|-----------|
| `dev` | Development with real APIs | Real (when configured) | API integration testing |
| `demo` | Full mock mode | Mocked | Local demo, no external dependencies |

```bash
# Demo mode (recommended for local testing)
export HAWKEYE_MODE=demo

# Dev mode (requires API keys)
export HAWKEYE_MODE=dev
export HUNTER_IO_API_KEY="your_key_here"
export MAXMIND_LICENSE_KEY="your_key_here"
```

### Simulation Parameters

```bash
# Continuous simulation (default: 10 events/min)
mix hawkeye.simulate --rate 30

# Burst testing
mix hawkeye.simulate --burst 500

# Company-specific simulation
mix hawkeye.simulate --company tech_solutions

# Quiet mode (minimal output)
mix hawkeye.simulate --quiet

# Stop simulation
mix hawkeye.simulate --stop
```

### Demo Data Options

```bash
# Create demo account only
mix hawkeye.demo --account-only

# Create mock data only (requires account)
mix hawkeye.demo --data-only

# Clean all demo data
mix hawkeye.demo --clean
```

---

## 📊 Dashboard Overview

### Main Dashboard (`/visitor-intelligence`)

**Panels**:
- **Recent Company Visitors** (right panel)
  - Live list of identified companies
  - Company details (name, industry, size)
  - Lead scores and intent classification
  - Click to view session details

- **Activity Timeline** (main area)
  - 24-hour visitor activity graph
  - Hourly visitor counts
  - Real-time updates

- **Live Metrics** (top cards)
  - Total sessions today
  - Identified companies
  - Average engagement score
  - Conversion rate

**Navigation**:
- Toggle company panel: Click arrow icon
- View session details: Click company name
- Refresh data: Automatic (10s) or manual button
- Export data: Export button (CSV/JSON)

### Email Preview (`/dev/mailbox`)

**Features**:
- Live email preview (Swoosh Local Adapter)
- Email template testing
- Attachment viewing
- HTML/text format toggle

---

## 🚨 Troubleshooting

### Common Issues

**1. Services Not Starting**
```bash
# Check service status
docker-compose -f docker-compose.dev.yml ps

# Restart specific service
docker-compose -f docker-compose.dev.yml restart postgres

# Check logs
docker-compose -f docker-compose.dev.yml logs postgres
```

**2. Database Connection Issues**
```bash
# Test database connection
mix ecto.migrate --to 0

# Reset database
mix ecto.reset
```

**3. Demo Account Not Created**
```bash
# Clean and recreate
mix hawkeye.demo --clean
mix hawkeye.demo
```

**4. No Visitor Events**
```bash
# Check simulation status
ps aux | grep hawkeye.simulate

# Restart simulation
mix hawkeye.simulate --stop
mix hawkeye.simulate
```

**5. Dashboard Not Updating**
```bash
# Check Phoenix server logs
# Restart Phoenix: Ctrl+C, then mix phx.server
# Clear browser cache
```

### Verification Commands

```bash
# ARCHER SUPREME: Automated smoke test (NEW!)
./verify-hawkeye-local
# Tests: HTTP 200, assets, WebSocket, LiveView tokens
# Runtime: <10 seconds
# No DevTools dependency!

# Full system health check
mix hawkeye.verify

# Specific component tests
mix hawkeye.verify --health        # Infrastructure
mix hawkeye.verify --enrichment    # API providers
mix hawkeye.verify --scoring       # Lead scoring
mix hawkeye.verify --pipeline      # Broadway pipeline
mix hawkeye.verify --performance   # Performance metrics
```

### Log Locations

```bash
# Phoenix server logs
# Displayed in terminal running mix phx.server

# Docker container logs
docker-compose -f docker-compose.dev.yml logs [service]

# ETS table inspection (for demo data)
# Access via IEx: iex -S mix phx.server
# :ets.tab2list(:hawkeye_demo_sessions)
```

---

## 🧪 Advanced Testing

### Custom Event Generation

```elixir
# Connect to IEx
iex -S mix phx.server

# Generate custom event
event = %{
  session_id: "custom_123",
  event_type: "page_view",
  page_url: "https://demo.hawkeye.app/pricing",
  company_domain: "custom.com",
  timestamp: DateTime.utc_now(),
  metadata: %{test: true}
}

# Store in simulation events
:ets.insert(:hawkeye_simulation_events, {"custom_123", event})
```

### Performance Profiling

```bash
# Memory profiling
:observer.start()

# Performance monitoring
mix phx.server
# Navigate to http://localhost:4000/dashboard/home
# Check "Live Dashboard" for real-time metrics
```

### Database Inspection

```bash
# Connect to PostgreSQL
docker exec -it prismatic-postgres psql -U postgres -d prismatic_dev

# Check demo user
\dt
SELECT email, confirmed_at FROM users WHERE email = 'demo@hawkeye.app';
```

---

## 📋 Testing Checklist

### Pre-Testing Setup ✅

- [ ] Docker services running (postgres, redis, meilisearch)
- [ ] Database migrated successfully
- [ ] HAWKEYE_MODE environment variable set
- [ ] Demo account created (demo@hawkeye.app)
- [ ] Mock data populated
- [ ] Visitor simulation running

### Core Functionality ✅

- [ ] Dashboard loads without errors
- [ ] Recent company visitors panel displays 5 companies
- [ ] Activity timeline shows visitor activity
- [ ] Real-time updates occur (new events every 10s)
- [ ] Company enrichment data displays correctly
- [ ] Lead scores calculate properly (45-96 range)
- [ ] Intent classifications work (hot/warm/cool/cold)

### User Experience ✅

- [ ] Demo login successful (demo@hawkeye.app / demo123456)
- [ ] Navigation between dashboard sections works
- [ ] Company panel toggle functions
- [ ] Session detail views load correctly
- [ ] Email preview accessible (/dev/mailbox)
- [ ] Performance is acceptable (<2s page loads)

### Performance & Reliability ✅

- [ ] Verification score ≥90% (mix hawkeye.verify)
- [ ] Event processing <100ms average
- [ ] No memory leaks during extended use
- [ ] Error handling works properly
- [ ] System stable under load (1000+ events)

### Data Quality ✅

- [ ] IP geolocation accurate for test IPs
- [ ] Company data enrichment realistic
- [ ] Scoring algorithms produce expected results
- [ ] Data persistence across restarts
- [ ] Demo data cleanup works properly

---

## 🚀 Next Steps

### After Local Testing

1. **API Integration Testing**
   ```bash
   # Switch to dev mode with real APIs
   export HAWKEYE_MODE=dev
   export HUNTER_IO_API_KEY="your_api_key"
   export MAXMIND_LICENSE_KEY="your_license_key"

   # Re-run verification
   mix hawkeye.verify --enrichment
   ```

2. **Production Deployment Prep**
   - Review production configuration in `config/runtime.exs`
   - Set up environment variables for Fly.io
   - Configure email delivery (Mailgun)
   - Set up monitoring and alerting

3. **Custom Integration**
   - Implement custom enrichment providers
   - Add custom scoring algorithms
   - Integrate with CRM systems
   - Add custom dashboard panels

### Development Workflow

```bash
# Daily development routine
docker-compose -f docker-compose.dev.yml up -d
export HAWKEYE_MODE=demo
mix hawkeye.demo
mix hawkeye.simulate &
mix phx.server

# Testing routine
mix hawkeye.verify
mix test
mix credo --strict
```

---

## 📞 Support

### Resources

- **Documentation**: `/docs` directory
- **Code Examples**: `/lib/mix/tasks/hawkeye.*`
- **LiveView Components**: `/apps/prismatic_web/lib/prismatic_web/live/visitor_intelligence/`
- **Schema Definitions**: `/apps/prismatic/lib/prismatic/visitor_intelligence/`

### Common Commands Reference

```bash
# Essential commands
mix hawkeye.demo                 # Setup demo account + data
mix hawkeye.simulate            # Start visitor simulation
mix hawkeye.verify              # Verify system health
mix phx.server                  # Start web interface

# NEW: Automated verification (ARCHER SUPREME)
./verify-hawkeye-local          # Automated smoke test (HTTP, assets, WebSocket, LiveView)

# Troubleshooting
mix hawkeye.demo --clean        # Clean demo data
mix hawkeye.simulate --stop     # Stop simulation
mix ecto.reset                  # Reset database
docker-compose -f docker-compose.dev.yml restart

# Development
mix deps.get                    # Install dependencies
mix test                        # Run tests
mix credo --strict             # Code quality
mix dialyzer                   # Static analysis
```

---

**🎯 Ready to test HAWKEYE! Follow the Quick Start Checklist above for the fastest path to a working local environment.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
