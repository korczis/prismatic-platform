# archer_supreme/ - Supreme Coordinator CLI & Reporting

CLI bridge and structured reporting for the Archer Supreme agent -- the platform's highest-level orchestration agent.

## Modules

| Module | Purpose |
|--------|---------|
| `cli_bridge.ex` | Shell integration: `log` actions and `report-path` queries with atom-safe input parsing |
| `report_logger.ex` | Structured report generation and persistence for strategic/operational/health reports |
| `report_types.ex` | Report type definitions and schemas |
| `validator.ex` | Input validation for CLI parameters and report payloads |

## Report Types

| Type | Description |
|------|-------------|
| `strategic` | High-level platform strategic analysis |
| `operational` | Day-to-day operational status |
| `health_compliance` | Health check and compliance audit results |

## CLI Usage

```bash
# Log a strategic action
elixir -e 'PrismaticCore.ArcherSupreme.CliBridge.main(["log", "strategic", "key1=val1"])'

# Get report file path
elixir -e 'PrismaticCore.ArcherSupreme.CliBridge.main(["report-path", "operational"])'
```

## Security

Uses compile-time atom whitelisting (`@valid_report_types`) to prevent atom table exhaustion from untrusted CLI input.
