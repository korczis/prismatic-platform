# Prismatic Platform - Demonstration Scripts

**Version**: 8.0.0 | **Date**: 2026-02-25

## Overview

This directory contains comprehensive demonstration scripts showcasing the full capabilities of the Prismatic Platform. These scripts provide practical, hands-on examples of how to leverage the platform's 1,090 agents, 157 OSINT tools, 20 Academy topics, and quality infrastructure.

## Available Demonstrations

### 1. Complete Platform Demonstration (`demo-platform-complete.sh`)

**Primary demonstration script** providing a comprehensive overview of all platform capabilities.

```bash
# Run complete demonstration
./scripts/demo-platform-complete.sh

# With custom URLs
WEB_URL=http://localhost:4000 API_URL=http://localhost:4004 ./scripts/demo-platform-complete.sh
```

**Features**:
- Platform statistics and architecture overview
- Core workflow demonstrations
- Real-world usage scenarios
- Performance metrics and benchmarks
- Live sub-demonstrations (OSINT + Academy)
- Next steps and access points

**Duration**: ~15 minutes comprehensive overview

### 2. OSINT Intelligence Demonstration (`demo-osint-comprehensive.sh`)

Focused demonstration of the **127 self-registering OSINT tools** with real-time execution examples.

```bash
# Run OSINT demonstration
./scripts/demo-osint-comprehensive.sh

# With custom platform URL
PLATFORM_URL=http://localhost:4004 ./scripts/demo-osint-comprehensive.sh
```

**Demonstrates**:
- Self-registering tool architecture
- Czech intelligence sources (34 adapters)
- Global intelligence sources (85 adapters)
- Real-time progress streaming
- API auto-discovery
- Security and compliance features

**Duration**: ~8 minutes focused on intelligence capabilities

### 3. Academy Interactive Learning (`demo-academy-interactive.sh`)

Showcase of the **20 interactive learning topics** with metaprogramming architecture and cross-system integration.

```bash
# Run Academy demonstration
./scripts/demo-academy-interactive.sh

# With custom URLs
PLATFORM_URL=http://localhost:4000 API_URL=http://localhost:4004 ./scripts/demo-academy-interactive.sh
```

**Demonstrates**:
- Metaprogramming topic registration
- GRACE framework interactive learning
- Cross-system integration modules
- Real-time Chart.js visualizations
- API auto-discovery
- 100% test coverage and quality metrics

**Duration**: ~10 minutes focused on learning capabilities

## Prerequisites

### Platform Requirements

1. **Elixir/OTP Environment**:
   ```bash
   # Check Elixir installation
   elixir --version  # Should be 1.19.0+
   ```

2. **Platform Dependencies**:
   ```bash
   # Install dependencies
   mix deps.get
   ```

3. **Database Setup**:
   ```bash
   # Setup PostgreSQL database
   mix ecto.setup
   ```

### Running Platform (Optional)

The demonstrations can run without the platform being active, showing example outputs. For full interactive demonstrations:

```bash
# Terminal 1: Start main web application (port 4000)
mix phx.server

# Terminal 2: Start API gateway (port 4004)
cd apps/prismatic_api && mix phx.server
```

### External Dependencies

- **curl**: For API demonstrations
- **jq**: For JSON formatting (optional, graceful fallback)
- **bash 4.0+**: For script execution

## Usage Examples

### Quick Platform Overview

```bash
# 5-minute quick overview
./scripts/demo-platform-complete.sh | head -100
```

### Focused Intelligence Demo

```bash
# Just show OSINT capabilities
./scripts/demo-osint-comprehensive.sh
```

### Learning Platform Demo

```bash
# Show Academy features
./scripts/demo-academy-interactive.sh
```

### Custom Configuration

```bash
# Use staging environment
WEB_URL=https://prismatic-staging.fly.dev \
API_URL=https://prismatic-api-staging.fly.dev \
./scripts/demo-platform-complete.sh
```

## Real-World Scenarios

### Scenario 1: Corporate Due Diligence

```bash
# Complete intelligence workflow
./scripts/demo-osint-comprehensive.sh
# → Czech business registry + global infrastructure scan
# → Academy GRACE framework analysis
# → DD pipeline entity processing
# → Comprehensive intelligence report
```

### Scenario 2: Security Assessment

```bash
# Security-focused demonstration
./scripts/demo-platform-complete.sh | grep -A 20 "Attack Surface Management"
# → External attack surface discovery
# → Compliance assessment (NIS2, ZKB, GDPR)
# → A-F security rating generation
# → Executive reporting
```

### Scenario 3: Interactive Training

```bash
# Learning-focused demonstration
./scripts/demo-academy-interactive.sh
# → 20 interactive topics across 6 categories
# → GRACE framework hands-on training
# → Real-time confidence tracking
# → Cross-system integration
```

## Output Examples

### OSINT Tool Discovery

```bash
Czech Intelligence Sources (34 adapters):
  • ARES Business Registry
  • Justice.cz Court Records
  • ISIR Insolvency Registry
  • Commercial Register
  • ... and 30 more

Global Intelligence Sources (85 adapters):
  • Shodan Infrastructure Search
  • VirusTotal Malware Analysis
  • Hunter.io Email Discovery
  • ... and 82 more
```

### Performance Metrics

```
Operation                    Performance      Improvement
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Pattern Detection           <1ms             90-250x faster
Git Tree Operations         ~80ms            ~100x faster
ETS Registry Lookups        <1ms             Sub-millisecond
OSINT Tool Discovery        <1ms             Self-registering
```

### API Endpoints

```bash
# Auto-discovered endpoints
GET    /api/v1/osint/tools              # List all OSINT tools
POST   /api/v1/osint/ares-search       # Czech business registry
POST   /api/v1/osint/shodan-search     # Global infrastructure
GET    /api/v1/academy/topics          # Learning topics
POST   /api/v1/academy/sessions        # Start learning session
```

## Troubleshooting

### Platform Not Running

If the platform is not active, demonstrations show example outputs:

```
🏥 Checking platform health...
❌ Platform is not responding
Platform not available. Starting local demonstration...
```

This is expected behavior - demonstrations are designed to work offline.

### Missing Dependencies

```bash
# Install jq for JSON formatting (optional)
brew install jq  # macOS
apt-get install jq  # Ubuntu/Debian

# Check curl availability
which curl || echo "curl is required for API demonstrations"
```

### Permission Issues

```bash
# Make scripts executable
chmod +x scripts/demo-*.sh

# Check script permissions
ls -la scripts/demo-*.sh
```

## Integration with Platform

These demonstrations integrate with the platform's quality infrastructure:

- **NO MERCY, NO DOUBTS**: All examples follow absolute quality standards
- **Quality Gates**: Scripts validated through 11-phase pre-commit protection
- **Agent System**: Can be triggered via `/orchestrate` command
- **Documentation**: Auto-indexed in Knowledge Index

## Next Steps

After running demonstrations:

1. **Explore Platform**: Visit `http://localhost:4000` for web interface
2. **Try API**: Use `http://localhost:4004/api/swaggerui` for interactive API testing
3. **Read Documentation**: Check `CLAUDE.md` for comprehensive platform guide
4. **Agent Commands**: Try `/orchestrate`, `/ghost-recon`, `/academy` commands

---

*Built with precision by [Tomáš Korcak (korczis)](https://github.com/korczis)*
*Platform Version 8.0.0 | Demonstration Scripts | 2026-02-25*