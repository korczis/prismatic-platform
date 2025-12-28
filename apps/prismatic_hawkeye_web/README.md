# PrismaticHawkeyeWeb

**Hawkeye Visitor Intelligence Web Application**

## Overview

`prismatic_hawkeye_web` is the dedicated OTP web application for Hawkeye's user interface and HTTP endpoints. This application is deliberately isolated from `prismatic_web` to enable independent deployment, scaling, and product-focused web architecture.

## Purpose

This application provides:
- Landing page and authentication interface
- Real-time visitor analytics dashboards
- Session replay and visitor tracking UI
- Privacy-compliant visitor intelligence interface
- Billing and subscription management web UI
- Dedicated HTTP endpoint with separate session namespace

## Architecture

**Status**: Skeleton/Placeholder (v0.1.0)

This is a minimal OTP web application skeleton created as the foundation for Hawkeye web isolation. It establishes clear architectural boundaries without affecting existing functionality.

### Current Components (All Placeholders)

- `PrismaticHawkeyeWeb` - Main web module with Phoenix helpers
- `PrismaticHawkeyeWeb.Application` - Supervision tree (empty children)
- `PrismaticHawkeyeWeb.Endpoint` - Placeholder endpoint (no port binding yet)
- `PrismaticHawkeyeWeb.Router` - Placeholder router (no routes migrated yet)
- `PrismaticHawkeyeWeb.CoreComponents` - Placeholder UI components
- `PrismaticHawkeyeWeb.Layouts` - Placeholder HTML layouts

### Future Implementation (Separate Issues)

- **Endpoint Configuration**: Port binding (likely 4002), session management with `_hawkeye_session` cookie
- **Route Migration**: Move Hawkeye routes from `PrismaticWeb.Router`:
  - `GET /` (Landing page)
  - `GET /hawkeye/register` (Registration)
  - `live "/hawkeye/*"` (Analytics dashboards)
  - Session replay routes
- **Authentication**: Dedicated auth pipeline and user management
- **UI Components**: TailwindCSS + Flowbite components
- **Assets**: CSS/JS build pipeline

## NO Runtime Impact

**IMPORTANT**: This app currently serves NO HTTP requests and binds to NO ports. It exists solely to establish the OTP application boundary. All existing Hawkeye functionality continues through `prismatic_web`.

## Dependencies

Minimal Phoenix dependencies consistent with umbrella:
- `phoenix` ~> 1.8.1
- `phoenix_live_view` ~> 1.1.0
- `phoenix_html` ~> 4.1
- `jason` ~> 1.2
- `prismatic_hawkeye` (domain app dependency)

To be added in future issues:
- `plug_cowboy` (when endpoint implemented)
- `phoenix_ecto` (when database integration needed)
- `gettext` (when internationalization needed)

## Usage

This app starts automatically as part of the umbrella application but performs no HTTP operations. No manual interaction required.

## Testing

Basic test suite validates placeholder modules:

```bash
cd apps/prismatic_hawkeye_web && mix test
```

Tests verify:
- Module compilation
- Placeholder function responses
- Basic application structure

## Future Migration Plan

1. **Issue 2**: Implement endpoint with port binding and session config
2. **Issue 3**: Migrate router and routes from `prismatic_web`
3. **Issue 4**: Move authentication and user management
4. **Issue 5**: Implement UI components and layouts
5. **Issue 6**: Set up assets pipeline and build tools

## Related Apps

- `prismatic_hawkeye` - Domain logic (created previously)
- `prismatic_web` - Main web application (currently serves Hawkeye routes)
- `prismatic` - Main application (contains Hawkeye business logic)

## Labels

hawkeye, web, architecture, safe