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


## NO Runtime Impact

**IMPORTANT**: This app currently serves NO HTTP requests and binds to NO ports. It exists solely to establish the OTP application boundary. All existing Hawkeye functionality continues through `prismatic_web`.

## Dependencies

Minimal Phoenix dependencies consistent with umbrella:
- `phoenix` ~> 1.8.1
- `phoenix_live_view` ~> 1.1.0
- `phoenix_html` ~> 4.1
- `jason` ~> 1.2
- `prismatic_hawkeye` (domain app dependency)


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


## Related Apps

- `prismatic_hawkeye` - Domain logic (created previously)
- `prismatic_web` - Main web application (currently serves Hawkeye routes)
- `prismatic` - Main application (contains Hawkeye business logic)

## Labels

hawkeye, web, architecture, safe