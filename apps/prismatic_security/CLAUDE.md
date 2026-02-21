# CLAUDE.md - PrismaticSecurity

## Overview

Comprehensive IP protection system for selective open source releases. Provides multi-layer pattern detection for IP leakage prevention, 24/7 continuous repository monitoring, safe extraction pipelines, and compliance reporting with full audit trails.

**Status**: Active
**Architecture**: Elixir/OTP (GenServer monitoring + pattern scanning)

## Key Modules

- `PrismaticSecurity` - Public facade (scan, monitor, alert, compliance)
- `PrismaticSecurity.IPLeakageScanner` - Multi-layer pattern detection for credentials, URLs, secrets
- `PrismaticSecurity.ContinuousValidator` - 24/7 repository monitoring with configurable frequency
- `PrismaticSecurity.AlertManager` - Real-time security incident alerting (GenServer)
- `PrismaticSecurity.ComplianceReporter` - Audit trail export (JSON/CSV/XML) and period reporting

## Usage

```elixir
{:ok, result} = PrismaticSecurity.scan_repository("/path/to/repo")
{:ok, _pid} = PrismaticSecurity.start_monitoring()
:ok = PrismaticSecurity.monitor_repository(%{name: "my-repo", path: "/path"})
{:ok, report} = PrismaticSecurity.generate_compliance_report(start_date, end_date)
```

## Testing

```bash
mix test --app prismatic_security
```

## Related

- [Main Project](../../CLAUDE.md)
- [IP Leakage Prevention Policy](../../.aiad/policies/ip-leakage-prevention.policy.md)
