# CLAUDE.md - Prismatic Tracking

## Overview

`prismatic_tracking` provides passive web visitor tracking and analytics using browser fingerprinting techniques for visitor intelligence without cookies.

## Purpose

- **Passive Fingerprinting** - Identify visitors without cookies
- **Behavioral Analytics** - Track user behavior patterns
- **Session Reconstruction** - Build visitor sessions
- **Attribution** - Marketing attribution tracking
- **Privacy-Compliant** - GDPR-aware tracking

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticTracking` | Main API |
| `PrismaticTracking.Fingerprint` | Browser fingerprinting |
| `PrismaticTracking.Session` | Session management |
| `PrismaticTracking.Analytics` | Behavioral analytics |
| `PrismaticTracking.Attribution` | Attribution modeling |

## Usage

```elixir
# Generate fingerprint from request
{:ok, fingerprint} = PrismaticTracking.fingerprint(conn)

# Track event
:ok = PrismaticTracking.track_event(fingerprint, "page_view", %{
  path: "/products",
  referrer: "https://google.com"
})

# Get visitor session
{:ok, session} = PrismaticTracking.get_session(fingerprint)

# Attribution analysis
{:ok, attribution} = PrismaticTracking.analyze_attribution(conversion_id)
```

## Fingerprint Components

- Browser/UA string
- Screen resolution
- Timezone/language
- Installed fonts
- Canvas fingerprint
- WebGL renderer
- Audio context

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_visitor_intelligence` - Visitor intel

## Configuration

```elixir
config :prismatic_tracking,
  enabled: true,
  session_ttl: 1800,
  anonymize_ip: true
```

## Testing

```bash
cd apps/prismatic_tracking
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
