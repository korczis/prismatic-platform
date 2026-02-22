# 🎯 HAWKEYE - Visitor Intelligence Platform

**Version**: MVP 2.0
**Status**: ✅ Production Ready | **⚠️ FEATURE FREEZE ACTIVE**
**App**: `prismatic_visitor_intelligence`
**Author**: Prismatic Platform Team
**Last Updated**: 2025-12-28

---

## ⚠️ CRITICAL NOTICE: FEATURE FREEZE

**As of 2025-12-28, Hawkeye is under MANDATORY FEATURE FREEZE for backend productionization.**

- **NO new features permitted**
- **NO UI changes allowed**
- **ONLY bug fixes and stability improvements**
- See [HAWKEYE_SCOPE.md](/HAWKEYE_SCOPE.md) for complete governance

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Documentation Index](#documentation-index)
4. [Quick Start](#quick-start)
5. [Development](#development)
6. [Testing](#testing)
7. [Deployment](#deployment)

---

## 🎯 Overview

**HAWKEYE** is an advanced visitor intelligence system that identifies and analyzes website visitors using multi-source OSINT enrichment, behavioral analysis, and epistemic guardrails for privacy-safe identification.

### Key Features

✅ **Progressive Enrichment** - 4-phase identification (gray → yellow → green)
✅ **Epistemic Engine** - Confidence-based PII redaction
✅ **25 Behavioral Features** - Deep visitor behavior analysis
✅ **15+ OSINT Sources** - Multi-source intelligence fusion
✅ **Multi-Region Testing** - Extensible testing framework
✅ **Real-time Analytics** - Session tracking and match scoring

---

## 🏗️ Architecture

### Core Components

```
HAWKEYE Platform
├── Context - Session management, visitor tracking
├── FeatureExtractor - 25 behavioral signals
├── RoleInference - 5 role categories (C-Level, Manager, Engineer, etc.)
├── CandidateScorer - Match algorithm with confidence scoring
├── SafeCandidate - PII protection with epistemic guardrails
└── EpistemicGuard - Confidence-based redaction
```

### Data Flow

```
1. Visitor arrives → Session created
2. Page views tracked → Features extracted
3. IP enrichment → Company identification
4. Role inference → Job title/seniority prediction
5. Candidate scoring → Person matching
6. Epistemic filtering → PII redaction
```

---

## 📚 Documentation Index

### Core Documentation

| Document | Description |
|----------|-------------|
| **[Epistemic Engine Overview](EPISTEMIC-ENGINE-OVERVIEW.md)** | How HAWKEYE identifies visitors using all Prismatic platform features |
| **[Testing Framework](TESTING-FRAMEWORK.md)** | Multi-region testing framework with realistic scenarios |
| **[Region Testing Guide](TESTING-REGIONS.md)** | How to add new regions to testing framework |

### App-Specific

| Document | Location |
|----------|----------|
| **App README** | `apps/prismatic_visitor_intelligence/README.md` |
| **Test Support** | `apps/prismatic_visitor_intelligence/test/support/hawkeye_test/` |
| **E2E Tests** | `apps/prismatic_visitor_intelligence/test/hawkeye_test_e2e_example_test.exs` |

---

## ⚡ Quick Start

### Start HAWKEYE Backend

```bash
# Start Phoenix server
mix phx.server
```

### Generate Test Scenario

```elixir
# Start IEx
iex -S mix

# Generate test visitor
alias HawkeyeTest.ScenarioBuilder
scenario = ScenarioBuilder.avast_cto_high_intent()

# Inspect scenario
scenario.company.name        # => "Avast Software"
scenario.person.title        # => "Chief Technology Officer"
scenario.expected_confidence # => 0.90
scenario.expected_status     # => :green
```

### Run E2E Tests

```bash
# All HAWKEYE tests
mix test --only hawkeye

# E2E tests only
mix test --only e2e

# Specific scenario
mix test test/hawkeye_test_e2e_example_test.exs:49
```

---

## 🛠️ Development

### Project Structure

```
apps/prismatic_visitor_intelligence/
├── lib/
│   └── prismatic_visitor_intelligence/
│       ├── context.ex                    # Session management
│       ├── feature_extractor.ex          # 25 behavioral features
│       ├── role_inference.ex             # 5 role categories
│       ├── candidate_scorer.ex           # Match algorithm
│       ├── safe_candidate.ex             # PII protection
│       └── epistemic_guard.ex            # Confidence-based redaction
│
├── test/
│   ├── support/
│   │   └── hawkeye_test/
│   │       ├── region_provider.ex        # Behaviour (18 callbacks)
│   │       ├── region_registry.ex        # Auto-discovery
│   │       ├── types.ex                  # 6 core types
│   │       ├── scenario_builder.ex       # Scenario composition
│   │       ├── regions/
│   │       │   └── czech_republic.ex     # Czech provider (6 companies)
│   │       └── generators/
│   │           ├── visitor_journey_generator.ex
│   │           └── ip_simulator.ex
│   │
│   └── hawkeye_test_e2e_example_test.exs # E2E tests
│
└── priv/
    └── repo/
        └── migrations/                   # Database schema
```

### Database Schema

**Core Tables:**
- `visitor_sessions` - Visitor session tracking
- `behavioral_features` - 25 extracted features per session
- `inferred_roles` - Role predictions (5 categories)
- `match_candidates` - Person matching with confidence scores

---

## 🧪 Testing

### Testing Framework

HAWKEYE includes a comprehensive **Multi-Region Testing Framework** for realistic visitor simulation.

**Features:**
- ✅ **6 Journey Types** - high_intent, evaluation, technical_research, casual_browse, job_seeker, quick_check
- ✅ **5 Location Types** - corporate_office, home_office, mobile, vpn, datacenter
- ✅ **Role-Based Patterns** - C-level execs browse differently than junior devs
- ✅ **Expected Outcomes** - Pre-calculated confidence for validation
- ✅ **Mock IP Enrichment** - IPInfo/MaxMind compatible test fixtures

**Documentation:**
- **[Testing Framework Guide](TESTING-FRAMEWORK.md)** - Complete usage guide
- **[Region Addition Guide](TESTING-REGIONS.md)** - How to add new regions

### Test Commands

```bash
# Run all HAWKEYE tests
mix test --only hawkeye

# E2E tests only
mix test --only e2e

# Critical scenarios only
mix test --only critical

# With detailed trace
mix test test/hawkeye_test_e2e_example_test.exs --trace
```

---

## 🚀 Deployment

### Production URLs

- **Main Platform**: https://prismatic-prod.fly.dev

### Deploy to Fly.io

```bash
# Deploy main platform
fly deploy --app prismatic-prod
```

---

## 🔗 Related Documentation

- **[CLAUDE.md](../../CLAUDE.md)** - Main platform documentation
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - 285 AIAD agents
- **[Knowledge Index](../../.claude/KNOWLEDGE_INDEX.md)** - Document cross-reference

---

**Built with precision. Designed for excellence. Ready for production.** 🚀

*HAWKEYE MVP 2.0 - Production Ready*
*Last Updated: 2025-12-17*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
