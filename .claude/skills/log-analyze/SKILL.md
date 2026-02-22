---
name: log-analyze
description: Log analysis - parse errors, crashes, performance issues, pattern detection across application logs
argument-hint: [--errors] [--crashes] [--slow-queries] [--app=name] [--timeframe=1h|24h|7d]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: infrastructure
---

## Log Analysis for Prismatic Platform

Intelligent log parsing for error diagnosis, crash analysis, and performance issue detection.

## Core Operations

### Error Analysis
```bash
# Find all errors in recent logs
/log-analyze --errors

# Crashes only
/log-analyze --crashes

# Slow queries
/log-analyze --slow-queries

# Specific app
/log-analyze --app=prismatic_web --errors

# Time-bounded
/log-analyze --errors --timeframe=1h
```

### Fly.io Log Access
```bash
# Live logs
fly logs --app prismatic

# Staging logs
fly logs --app prismatic-staging

# Filter by instance
fly logs --app prismatic --instance <id>
```

### Local Development Logs
```bash
# Phoenix server logs (stdout during mix phx.server)
# Mix test output
# Compilation warnings/errors
```

### Error Categories

| Category | Pattern | Severity |
|----------|---------|----------|
| **Crash** | `** (EXIT)`, `GenServer terminating` | Critical |
| **DB Error** | `Postgrex.Error`, `DBConnection.ConnectionError` | High |
| **Timeout** | `timeout`, `Task.await/2` | High |
| **HTTP Error** | `500`, `502`, `503` | High |
| **Warning** | `[warning]`, `[warn]` | Medium |
| **Deprecation** | `deprecated`, `will be removed` | Low |

### Analysis Output

For each error found:
1. **Error type** and message
2. **Stack trace** with file:line references
3. **Frequency** - how often this error occurs
4. **First/last occurrence** timestamps
5. **Affected module** and function
6. **Suggested fix** based on error pattern

### Pattern Detection

- **Recurring errors**: Same error > 3 times in timeframe
- **Error storms**: Error rate spike above baseline
- **Memory leaks**: Gradually increasing memory in logs
- **Connection exhaustion**: DB pool timeout patterns
- **N+1 queries**: Repeated similar queries in sequence

## Key Paths

- **Logger config**: `config/config.exs` (Logger section)
- **Telemetry**: `apps/prismatic_telemetry/`
- **Error tracking**: Application-level error handlers

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
