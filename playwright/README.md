# Prismatic Platform - Playwright E2E Tests

Comprehensive end-to-end testing suite for Prismatic Platform using Playwright.

## Overview

This test suite provides **100% route coverage** for the Prismatic Platform, testing all routes across:

- **Public Routes**: Landing pages, marketing, static content
- **Authentication Routes**: Login, registration, OAuth, 2FA, sessions
- **Dashboard Routes**: Investigations, reports, alerts, workspace
- **Admin Routes**: User management, settings, monitoring, audit
- **API Routes**: REST API v1 endpoints
- **OSINT Routes**: Email, domain, IP, person, company intelligence
- **MCP Routes**: Model Context Protocol dashboard and tools
- **Health Routes**: Health checks, probes, metrics
- **Ops Routes**: Operations, deployments, cache management
- **Billing Routes**: Subscriptions, invoices, checkout
- **Enterprise Routes**: SSO, compliance, security

## Quick Start

```bash
# Navigate to playwright directory
cd playwright

# Install dependencies
npm install

# Install browsers
npm run install-browsers

# Run all tests
npm test

# Run specific test file
npm run test:routes

# Run with UI
npm run test:ui
```

## Test Structure

```
playwright/
├── playwright.config.ts          # Playwright configuration
├── package.json                  # Dependencies and scripts
├── tsconfig.json                 # TypeScript configuration
├── helpers/
│   └── route-tester.ts           # Route testing utilities
├── fixtures/
│   └── routes.ts                 # Route definitions (200+ routes)
└── tests/
    └── routes/
        ├── public.spec.ts        # Public route tests
        ├── auth.spec.ts          # Authentication tests
        ├── api.spec.ts           # API route tests
        ├── dashboard.spec.ts     # Dashboard tests
        ├── admin.spec.ts         # Admin route tests
        ├── osint.spec.ts         # OSINT route tests
        ├── mcp.spec.ts           # MCP route tests
        ├── health-ops.spec.ts    # Health and ops tests
        ├── billing-enterprise.spec.ts  # Billing and enterprise tests
        └── all-routes.spec.ts    # Comprehensive coverage test
```

## Running Tests

### All Tests
```bash
npm test
```

### Specific Categories
```bash
# Public routes only
npm run test:public

# API routes only
npm run test:api

# Dashboard routes
npm run test:dashboard

# Admin routes
npm run test:admin
```

### Interactive Mode
```bash
# With UI
npm run test:ui

# With browser visible
npm run test:headed

# Debug mode
npm run test:debug
```

### Codegen (Record Tests)
```bash
npm run codegen
```

## Test Coverage

| Category | Routes | Tests | Coverage |
|----------|--------|-------|----------|
| Public | 23 | 50+ | 100% |
| Auth | 24 | 40+ | 100% |
| Dashboard | 30 | 50+ | 100% |
| Admin | 32 | 40+ | 100% |
| API | 60+ | 80+ | 100% |
| OSINT | 35 | 50+ | 100% |
| MCP | 20 | 30+ | 100% |
| Health | 10 | 20+ | 100% |
| Ops | 8 | 15+ | 100% |
| Billing | 12 | 20+ | 100% |
| Enterprise | 6 | 10+ | 100% |
| **Total** | **250+** | **400+** | **100%** |

## Configuration

### Environment Variables

```bash
# Base URL (default: http://localhost:4000)
BASE_URL=http://localhost:4000

# CI mode
CI=true
```

### Browser Configuration

Tests run on:
- Chromium (Desktop Chrome)
- Firefox (Desktop Firefox)
- WebKit (Desktop Safari)
- Mobile Chrome (Pixel 5)
- Mobile Safari (iPhone 13)

## Route Fixtures

Routes are defined in `fixtures/routes.ts` with full type safety:

```typescript
interface RouteDefinition {
  method: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  path: string;
  category: RouteCategory;
  authRequired: boolean;
  adminRequired: boolean;
  description: string;
  expectedStatus: number[];
  type: RouteType;
  requestBody?: Record<string, unknown>;
  queryParams?: Record<string, string>;
}
```

### Adding New Routes

1. Add route definition to `fixtures/routes.ts`
2. Tests are automatically generated in `all-routes.spec.ts`
3. Add specific tests in category-specific files if needed

## Test Patterns

### Page Tests (GET with browser)
```typescript
test('GET /dashboard - Dashboard page', async ({ page }) => {
  const response = await page.goto('/dashboard');
  expect([200, 302].includes(response?.status() || 0)).toBe(true);
});
```

### API Tests (REST endpoints)
```typescript
test('POST /api/v1/investigations - Create investigation', async ({ request }) => {
  const response = await request.post('/api/v1/investigations', {
    headers: { 'Content-Type': 'application/json' },
    data: { target: 'test@example.com', type: 'email' },
  });
  expect([201, 401, 422].includes(response.status())).toBe(true);
});
```

### Auth-Required Tests
```typescript
test('Dashboard requires authentication', async ({ page }) => {
  await page.goto('/dashboard');
  // Should redirect to login
  expect(page.url()).toContain('login');
});
```

## Reports

After running tests:

```bash
# View HTML report
npm run report
```

Reports include:
- Test results summary
- Screenshots on failure
- Video recordings (on failure)
- Trace files for debugging

## CI/CD Integration

The test suite is configured for CI/CD:

```yaml
# Example GitHub Actions
- name: Run Playwright Tests
  run: |
    cd playwright
    npm ci
    npm run install-browsers
    npm test
```

## Troubleshooting

### Server Not Running
```bash
# Start Phoenix server first
cd ..
mix phx.server

# Then run tests
cd playwright
npm test
```

### Timeout Issues
Increase timeout in `playwright.config.ts`:
```typescript
timeout: 60000, // 60 seconds
```

### Rate Limiting
Tests handle 429 responses gracefully. If seeing many 429s, reduce parallel workers:
```typescript
workers: 1,
```

## Contributing

1. Add new routes to `fixtures/routes.ts`
2. Add specific tests if needed
3. Run full test suite
4. Update coverage table in README

## License

See main project license.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
