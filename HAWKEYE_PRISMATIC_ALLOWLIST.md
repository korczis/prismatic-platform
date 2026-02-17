# HAWKEYE PRISMATIC ALLOWLIST

**Version**: 1.0.0 (FROZEN - NO ADDITIONS)
**Created**: 2025-12-28
**Authority**: BRAVO SQUAD - GitLab Issue #1187
**Status**: FINAL - Maximum 5 components allowed

---

## EXECUTIVE SUMMARY

This document defines the MINIMAL set of Prismatic components approved for reuse in the Hawkeye backend productionization effort. These components were selected based on strict criteria of isolation, utility, and safety.

**TOTAL APPROVED COMPONENTS**: 3 of 5 maximum allowed

---

## APPROVED COMPONENTS

### 1. Deterministic UUID Generator

**Source**: `apps/prismatic/lib/prismatic/utils/deterministic_uuid.ex`
**Lines**: 508
**Dependencies**: NONE (uses only Erlang :crypto)
**Risk Level**: MINIMAL

#### Value Proposition
- Generates consistent UUIDs from strings (critical for data deduplication)
- SHA-256 based collision resistance
- Zero external dependencies
- Battle-tested in production

#### Extraction Strategy
```bash
# Copy as standalone module
cp apps/prismatic/lib/prismatic/utils/deterministic_uuid.ex \
   apps/prismatic_hawkeye/lib/prismatic_hawkeye/utils/uuid.ex

# Rename module
sed -i 's/Prismatic.Utils.DeterministicUUID/PrismaticHawkeye.Utils.UUID/g' \
   apps/prismatic_hawkeye/lib/prismatic_hawkeye/utils/uuid.ex
```

#### Integration Path
```elixir
defmodule PrismaticHawkeye.Utils.UUID do
  # Exact copy of DeterministicUUID
  # No modifications needed
end
```

#### Risk Mitigation
- No Ecto.UUID dependency (validation function can be reimplemented)
- No callbacks or GenServer state
- Pure functional implementation

---

### 2. Retry Helper with Exponential Backoff

**Source**: `apps/prismatic/lib/prismatic/retry_helper.ex`
**Lines**: 335
**Dependencies**: Logger, :telemetry (both in stdlib/minimal)
**Risk Level**: LOW

#### Value Proposition
- Essential for API resilience (Hunter.io, Mailgun, etc.)
- Configurable exponential backoff with jitter
- Production-tested retry logic
- Circuit breaker pattern support

#### Extraction Strategy
```bash
# Copy as standalone module
cp apps/prismatic/lib/prismatic/retry_helper.ex \
   apps/prismatic_hawkeye/lib/prismatic_hawkeye/utils/retry.ex

# Rename module and simplify
sed -i 's/Prismatic.RetryHelper/PrismaticHawkeye.Utils.Retry/g' \
   apps/prismatic_hawkeye/lib/prismatic_hawkeye/utils/retry.ex
```

#### Integration Path
```elixir
defmodule PrismaticHawkeye.Utils.Retry do
  # Remove telemetry calls if not needed
  # Keep core retry logic intact
end
```

#### Risk Mitigation
- Remove telemetry integration if not using
- Simplify configuration lookup
- Keep only essential retry logic

---

### 3. CSV Parser Wrapper

**Source**: `apps/prismatic/lib/prismatic/util/csv.ex`
**Lines**: 345
**Dependencies**: NimbleCSV (must be added to Hawkeye)
**Risk Level**: LOW

#### Value Proposition
- Essential for data import/export
- Stream-capable for large datasets
- Map-based transformations
- Well-tested wrapper around NimbleCSV

#### Extraction Strategy
```bash
# Copy as standalone module
cp apps/prismatic/lib/prismatic/util/csv.ex \
   apps/prismatic_hawkeye/lib/prismatic_hawkeye/utils/csv.ex

# Update module name
sed -i 's/Prismatic.Util.CSV/PrismaticHawkeye.Utils.CSV/g' \
   apps/prismatic_hawkeye/lib/prismatic_hawkeye/utils/csv.ex

# Add NimbleCSV to deps
# In apps/prismatic_hawkeye/mix.exs:
# {:nimble_csv, "~> 1.2"}
```

#### Integration Path
```elixir
defmodule PrismaticHawkeye.Utils.CSV do
  NimbleCSV.define(Parser, separator: ",", escape: "\"")
  # Rest of implementation unchanged
end
```

#### Risk Mitigation
- Single external dependency (NimbleCSV)
- No Prismatic internals referenced
- Pure functional transformations

---

## REJECTED COMPONENTS (Notable Mentions)

### ❌ PrismaticCore.Utils.UUID
- **Reason**: Depends on Ecto.UUID for validation
- **Alternative**: Use simplified DeterministicUUID instead

### ❌ Quality Validators
- **Reason**: Too tightly coupled with domain logic
- **Alternative**: Implement Hawkeye-specific validation

### ❌ Storage Adapters
- **Reason**: Complex trait system, heavy coupling
- **Alternative**: Direct Ecto/ETS usage

### ❌ OSINT Modules
- **Reason**: Domain-specific, complex dependencies
- **Alternative**: Hawkeye has its own enrichment

### ❌ Monte Carlo Engine
- **Reason**: Large surface area, ML dependencies
- **Alternative**: Not needed for MVP

---

## INTEGRATION GUIDELINES

### 1. Namespace Isolation
```elixir
# All extracted components MUST use Hawkeye namespace
PrismaticHawkeye.Utils.UUID
PrismaticHawkeye.Utils.Retry
PrismaticHawkeye.Utils.CSV
```

### 2. Dependency Management
```elixir
# apps/prismatic_hawkeye/mix.exs
defp deps do
  [
    # Only for CSV module
    {:nimble_csv, "~> 1.2"},
    # NO other Prismatic dependencies
  ]
end
```

### 3. Testing Requirements
- Each extracted component must have its own test file
- Tests must pass in isolation
- No integration tests with Prismatic

### 4. Documentation
- Update module docs to reference Hawkeye
- Remove Prismatic-specific examples
- Add Hawkeye usage examples

---

## ENFORCEMENT

### Allowed Operations
✅ Copy these 3 exact files
✅ Rename modules to Hawkeye namespace
✅ Simplify by removing unused features
✅ Add minimal required dependencies

### Forbidden Operations
❌ Add any other Prismatic components
❌ Create dependencies on Prismatic apps
❌ Import Prismatic behaviours or protocols
❌ Reference Prismatic configuration

---

## USAGE EXAMPLES

### UUID Generation
```elixir
# Generate deterministic visitor UUID
visitor_id = PrismaticHawkeye.Utils.UUID.from_string("#{ip}:#{user_agent}")

# Generate session UUID
session_id = PrismaticHawkeye.Utils.UUID.from_string("#{visitor_id}:#{timestamp}")
```

### API Retry
```elixir
# Retry Hunter.io API call
PrismaticHawkeye.Utils.Retry.retry(fn ->
  HunterClient.verify_email(email)
end, max_attempts: 3, base_delay: 1000)
```

### CSV Export
```elixir
# Export visitor data
visitors = Repo.all(Visitor)
csv_data = PrismaticHawkeye.Utils.CSV.dump_maps!(
  visitors,
  ["id", "email", "created_at", "risk_score"]
)
File.write!("exports/visitors.csv", csv_data)
```

---

## CONCLUSION

This allowlist is **FINAL AND FROZEN**. Only 3 components are approved for extraction:

1. **Deterministic UUID** - Zero dependencies, pure functional
2. **Retry Helper** - Minimal dependencies, essential for API resilience
3. **CSV Parser** - Single dependency, needed for data import/export

These components provide maximum value with minimal coupling. Any additional needs should be met by implementing Hawkeye-specific solutions rather than extracting from Prismatic.

**NO ADDITIONS ALLOWED** - This list is complete and frozen.

---

*Approved by BRAVO SQUAD for GitLab Issue #1187*
*Document Status: FINAL - No modifications permitted*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
