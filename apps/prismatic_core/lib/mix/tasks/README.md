# mix/tasks/ - Core Mix Tasks

Mix tasks provided by `prismatic_core` for development, testing, and forensic analysis.

## Tasks

| Task | Purpose |
|------|---------|
| `git_forensics.ex` | Git repository forensic analysis -- commit archaeology, blame chains, change frequency |
| `monte_carlo.benchmark.ex` | `mix monte_carlo.benchmark` -- performance benchmarking for Monte Carlo engine |
| `test.coverage.check.ex` | `mix test.coverage.check` -- enforces minimum test coverage thresholds |

## Usage

```bash
# Git forensics analysis
mix git_forensics --since "2026-01-01" --path apps/prismatic_core/

# Monte Carlo performance benchmark
mix monte_carlo.benchmark --iterations 100000 --distributions all

# Coverage enforcement (CI gate)
mix test.coverage.check --min 95
```
