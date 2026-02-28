# CLAUDE.md - Prismatic Dark

## Overview

`prismatic_dark` provides capabilities for monitoring and analyzing dark web and deep web sources for OSINT and threat intelligence purposes.

## Purpose

- **Tor Network Access** - Connect via Tor for .onion sites
- **Dark Web Monitoring** - Track threat actors and markets
- **Leak Detection** - Monitor for credential leaks
- **Threat Intelligence** - Gather adversary information
- **Safe Browsing** - Isolated, anonymous access

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticDark` | Main API |
| `PrismaticDark.Tor` | Tor network management |
| `PrismaticDark.Monitor` | Continuous monitoring |
| `PrismaticDark.Parser` | Content extraction |

## Usage

```elixir
# Access .onion site
{:ok, content} = PrismaticDark.fetch("http://example.onion/path")

# Monitor for keywords
{:ok, monitor} = PrismaticDark.start_monitor(
  keywords: ["company_name", "email@domain.com"],
  callback: &handle_match/1
)

# Check for leaks
{:ok, results} = PrismaticDark.check_leaks("email@example.com")
```

## Security Features

- Tor circuit isolation
- No logging of sensitive data
- Automatic identity rotation
- Rate limiting to avoid detection

## Dependencies

- `prismatic_core` - Core utilities
- Tor service (external)

## Configuration

```elixir
config :prismatic_dark,
  tor_socks_port: 9050,
  tor_control_port: 9051,
  circuit_rotation: 600,
  max_concurrent: 3
```

## Testing

```bash
cd apps/prismatic_dark
mix test
```

**Note**: Requires Tor service running locally.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
