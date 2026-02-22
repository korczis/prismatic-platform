# Discovery Module Test Suite

**Classification**: OSINT Infrastructure Testing
**Coverage Target**: 100% with Real Data
**Last Updated**: 2026-01-02

---

## Overview

Comprehensive test suite for the Discovery module providing network scanning and reconnaissance capabilities. This suite validates masscan, nmap, and HardcoreScanner integrations with **real-world targets** to ensure production reliability.

## Test Files (12 Total)

| File | Type | Description | Tags |
|------|------|-------------|------|
| `masscan_test.exs` | Unit | Masscan CLI wrapper unit tests | `:unit` |
| `nmap_test.exs` | Unit | Nmap CLI wrapper unit tests | `:unit` |
| `hardcore_scanner_test.exs` | Unit | HardcoreScanner facade unit tests | `:unit` |
| `unit_coverage_test.exs` | Unit | Additional unit test coverage | `:unit` |
| `masscan_integration_test.exs` | Integration | Real masscan CLI execution | `:integration`, `:external` |
| `nmap_integration_test.exs` | Integration | Real nmap CLI execution | `:integration`, `:external` |
| `hardcore_scanner_e2e_test.exs` | E2E | Complete scanning workflows | `:e2e`, `:external` |
| `property_tests.exs` | Property | Randomized input validation | `:property` |
| `performance_benchmarks.exs` | Performance | Speed/memory benchmarks | `:benchmark`, `:external` |
| `comprehensive_test_suite.exs` | Orchestrator | Full suite coordination | `:comprehensive` |
| `real_world_targets_test.exs` | Real-World | TOP 10 World websites | `:real_world`, `:external_network` |
| `czech_targets_test.exs` | Real-World | TOP Czech infrastructure | `:czech_targets`, `:real_world` |

---

## Real-World Targets

### TOP 10 World Websites (`real_world_targets_test.exs`)

```elixir
@real_world_targets [
  "google.com",      # World #1 - Search engine
  "youtube.com",     # World #2 - Video platform
  "facebook.com",    # World #3 - Social network
  "twitter.com",     # Now X - Social platform
  "instagram.com",   # Meta - Image sharing
  "wikipedia.org",   # Knowledge base
  "amazon.com",      # E-commerce giant
  "reddit.com",      # Forum platform
  "linkedin.com",    # Professional network
  "microsoft.com"    # Tech enterprise
]
```

**Additional External Targets**:
- `1.1.1.1` - Cloudflare DNS (known open ports)
- `8.8.8.8` - Google DNS (DNS service testing)
- `nonexistent-domain-xyz123.invalid` - Error handling validation

### TOP Czech Infrastructure (`czech_targets_test.exs`)

**Commercial Sites (10)**:
```elixir
@czech_targets [
  "seznam.cz",      # #1 Czech search engine & portal
  "novinky.cz",     # News portal
  "idnes.cz",       # News media
  "irozhlas.cz",    # Czech Radio
  "aktualne.cz",    # News
  "csfd.cz",        # Czech-Slovak Film Database
  "heureka.cz",     # Price comparison
  "alza.cz",        # E-commerce
  "mall.cz",        # E-commerce
  "lupa.cz"         # Tech news
]
```

**Government Sites (5)**:
```elixir
@czech_gov_targets [
  "gov.cz",         # Government portal
  "mvcr.cz",        # Ministry of Interior
  "justice.cz",     # Justice system
  "cuzk.cz",        # Cadastral office
  "czechpoint.cz"   # Citizen services
]
```

**Financial Institutions (5)**:
```elixir
@czech_finance_targets [
  "csob.cz",        # CSOB Bank
  "kb.cz",          # Komercni banka
  "csas.cz",        # Ceska sporitelna
  "moneta.cz",      # Moneta
  "fio.cz"          # Fio banka
]
```

---

## Running Tests

### All Discovery Tests
```bash
cd apps/prismatic_osint_network
mix test test/discovery/
```

### By Category

```bash
# Unit tests only (no external dependencies)
mix test test/discovery/ --only unit

# Integration tests (requires masscan + nmap)
mix test test/discovery/ --only integration

# Real-world external targets
mix test test/discovery/ --include real_world

# Czech infrastructure tests
mix test test/discovery/ --include czech_targets

# Performance benchmarks
mix test test/discovery/ --only benchmark

# Property-based tests
mix test test/discovery/ --only property

# Comprehensive full suite
mix test test/discovery/ --include comprehensive
```

### Individual Files
```bash
# Real-world targets
mix test test/discovery/real_world_targets_test.exs

# Czech targets
mix test test/discovery/czech_targets_test.exs

# E2E workflows
mix test test/discovery/hardcore_scanner_e2e_test.exs
```

---

## Test Architecture

```
Discovery Tests
├── Layer 1: Unit Tests (No External Dependencies)
│   ├── masscan_test.exs         - CLI wrapper logic
│   ├── nmap_test.exs            - XML parsing, options
│   ├── hardcore_scanner_test.exs - Facade coordination
│   └── unit_coverage_test.exs   - Edge cases
│
├── Layer 2: Integration Tests (CLI Tool Execution)
│   ├── masscan_integration_test.exs - Real masscan
│   └── nmap_integration_test.exs    - Real nmap
│
├── Layer 3: End-to-End Tests (Complete Workflows)
│   └── hardcore_scanner_e2e_test.exs - Full scanning
│
├── Layer 4: Property-Based Tests (Randomized Inputs)
│   └── property_tests.exs - StreamData generators
│
├── Layer 5: Performance Tests (Benchmarks)
│   └── performance_benchmarks.exs - Speed/memory
│
├── Layer 6: Real-World Tests (External Targets)
│   ├── real_world_targets_test.exs - TOP 10 World
│   └── czech_targets_test.exs      - TOP 20 Czech
│
└── Orchestrator
    └── comprehensive_test_suite.exs - Full coordination
```

---

## Tool Requirements

### Required CLI Tools
| Tool | Purpose | Installation |
|------|---------|--------------|
| `masscan` | High-speed port scanning | `brew install masscan` |
| `nmap` | Service detection & scripts | `brew install nmap` |

### Verification
```bash
which masscan  # Should return path
which nmap     # Should return path
masscan --version
nmap --version
```

---

## Test Results Example

```
================================================================================
REAL WORLD TARGETS TEST - TOP 10 WORLD WEBSITES
================================================================================
Tool Availability:
   Masscan: Available
   Nmap:    Available

Target List:
   * google.com
   * youtube.com
   * facebook.com
   * amazon.com
   * ...

Scanning amazon.com...
   SUCCESS (5.2s)
   Hosts: 1
   Open Ports: 2
   Services: http (80), https (443)

================================================================================
SUMMARY:
   Successful: 10/10
   Total Time: 137.7s
   Success Rate: 100%
================================================================================
```

---

## Coverage Metrics

| Category | Tests | Coverage | Status |
|----------|-------|----------|--------|
| Unit Tests | 45+ | 100% functions | PASS |
| Integration | 20+ | CLI execution | PASS |
| E2E | 15+ | Full workflows | PASS |
| Property | 10+ | Edge cases | PASS |
| Real-World | 25+ | External targets | PASS |
| Czech | 20+ | CZ infrastructure | PASS |

**Total**: 135+ tests covering all paths

---

## Notes

### Timeouts
- Real-world tests use extended timeouts (60-300 seconds)
- Network latency varies by target location
- Government/bank sites may have stricter rate limits

### Error Handling
Tests validate graceful degradation when:
- Targets are unreachable
- Tools return unexpected output
- Timeouts occur
- Services respond unexpectedly

### Rate Limiting
- Respectful timing for government servers (`:normal` speed)
- Aggressive timing allowed for commercial targets
- Banking targets use `:normal` to avoid triggering security

---

## Related Documentation

- [Discovery Module README](../../lib/prismatic_osint_network/discovery/README.md)
- [OSINT Network CLAUDE.md](../../CLAUDE.md)
- [Platform Quality Gates](../../../../.claude/KNOWLEDGE_INDEX.md)

---

**Maintained by**: Prismatic Platform
**Test Framework**: ExUnit + StreamData
**CI/CD**: GitLab with Trinity Pre-Push Hooks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
