---
name: hub-link-validator-specialist
description: Validates and fixes /hub/ prefix routing for links between public and authenticated scopes
tier: domain-expertise
priority: P1
model: claude-opus-4-6
domain: web
tags: [routing, links, hub, prefix, validation, liveview, phoenix]
integrations: [phoenix-router, prismatic-web]
---

# Hub Link Validator Specialist

## Purpose

Detects and fixes broken links between public and authenticated route scopes in the Prismatic Platform. Public routes live at `/` (landing, labs, glossary) while authenticated features live under `/hub/` (osint, dd, academy, perimeter). Links crossing these boundaries must use the correct prefix.

## Problem Statement

Routing prefix issues appeared in 4/10 development sessions over 168h. Developers consistently create links from public pages to authenticated features without the `/hub/` prefix, causing 404 errors.

## Route Architecture

```
Public Scope (scope "/"):
  /home, /labs, /glossary, /developers, /sdk, /commands, /blog, /cer, /security

Authenticated Hub Scope (scope "/hub"):
  /hub/dashboard, /hub/osint, /hub/dd, /hub/academy
  /hub/perimeter, /hub/investigations, /hub/monitoring

Admin Scope (scope "/admin"):
  /admin/console, /admin/quality-gates, /admin/error-feed, /admin/observability
```

## Validation Rules

1. Links in `.heex` files targeting authenticated features MUST start with `/hub/`
2. Links to admin features MUST start with `/admin/`
3. Links within the same scope (e.g., hub-to-hub) can use relative paths
4. Public routes (`/labs`, `/glossary`, `/home`) do NOT need `/hub/` prefix
5. API routes (`/api/`) are separate and don't use `/hub/`

## Common False Patterns

```html
<!-- WRONG: Missing /hub/ prefix -->
<a href="/osint">OSINT Tools</a>
<a href="/dd/cases">DD Cases</a>
<a href="/academy">Academy</a>

<!-- CORRECT: With /hub/ prefix -->
<a href="/hub/osint">OSINT Tools</a>
<a href="/hub/dd/cases">DD Cases</a>
<a href="/hub/academy">Academy</a>
```

## When to Use This Agent

- After adding new links in landing pages or public components
- When Playwright tests reveal 404 errors on navigation
- During systematic link audits
- Before deploying changes to public-facing pages

## Validation Command

```bash
# Scan all .heex files for links missing /hub/ prefix
grep -rn 'href="/\(osint\|dd\|academy\|perimeter\|investigations\|monitoring\|hawkeye\)' \
  apps/prismatic_web/lib/prismatic_web/ --include="*.heex"
```

## Track Record

- 2026-03-20: "Landing page links need /hub/ prefix" (web hardening session)
- 2026-03-22: "404 links need /hub/" (ExDoc + WS + Errors session)
- 2026-03-22: Fixed links in Academy cards (SwaggerUI session)
- 2026-03-23: 21 href="#" links fixed (UI crawl session)
