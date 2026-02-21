# CLAUDE.md - PrismaticHawkeyeWeb

## Overview

Dedicated Phoenix web application for Hawkeye Visitor Intelligence. Provides the web layer including landing pages, real-time analytics dashboards, session replay UI, and privacy-compliant visitor intelligence interface. Deliberately isolated from PrismaticWeb for independent deployment and scaling.

**Status**: Active
**Architecture**: Phoenix 1.8 + LiveView 1.1

## Key Modules

- `PrismaticHawkeyeWeb` - Module foundation with `use` macros for controllers, live views, HTML
- `PrismaticHawkeyeWeb.Endpoint` - HTTP endpoint configuration
- `PrismaticHawkeyeWeb.Router` - Route definitions
- `PrismaticHawkeyeWeb.CoreComponents` - Shared UI components
- `PrismaticHawkeyeWeb.Layouts` - Layout templates

## Architecture Notes

- Isolated from `PrismaticWeb` for independent deployment and scaling
- Dedicated endpoint and router configuration
- Separate session and authentication namespace
- Static assets served from: `assets`, `fonts`, `images`, `favicon.ico`, `robots.txt`

## Dependencies

- `prismatic_hawkeye` - Domain logic for visitor intelligence
- `phoenix` ~> 1.8.1, `phoenix_live_view` ~> 1.1.0

## Testing

```bash
mix test --app prismatic_hawkeye_web
```

## Related

- [Main Project](../../CLAUDE.md)
- [Prismatic Hawkeye](../prismatic_hawkeye/CLAUDE.md)
- [Prismatic Web](../prismatic_web/CLAUDE.md)
