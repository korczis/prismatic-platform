# Prismatic Platform E2E Tests (Playwright)

**ARCHER SUPREME Mission**: Comprehensive E2E testing from account creation to full platform usage.

## Quick Start

```bash
# Navigate to E2E directory
cd e2e-playwright

# Install dependencies
npm install

# Install browser binaries
npx playwright install

# Run all tests
npm test

# Run with UI mode (interactive)
npm run test:ui

# Run specific test suites
npm run test:auth      # Authentication tests
npm run test:console   # Console tests
npm run test:journey   # User journey tests
```

## Test Structure

```
e2e-playwright/
├── fixtures/
│   ├── test-data.ts       # Test data and selectors
│   └── page-objects.ts    # Page object models
├── tests/
│   ├── auth/
│   │   ├── auth.setup.ts      # Authentication state setup
│   │   ├── registration.spec.ts # Registration tests
│   │   └── login.spec.ts      # Login/logout tests
│   ├── console/
│   │   └── console.spec.ts    # Code Console tests
│   └── user-journey/
│       └── complete-journey.spec.ts # Full user journey tests
├── playwright.config.ts   # Playwright configuration
├── package.json
├── tsconfig.json
└── README.md
```

## Test Categories

### 1. Authentication Tests (`tests/auth/`)
- **Registration**: Account creation, validation, error handling
- **Login**: Credential validation, session management
- **Logout**: Session clearing, redirect handling

### 2. Console Tests (`tests/console/`)
- Provider selection (OpenAI, Anthropic, Ollama, OpenRouter)
- Model configuration
- Parameter controls (temperature, max tokens)
- System prompt and file context
- Chat functionality
- Streaming responses

### 3. User Journey Tests (`tests/user-journey/`)
- Complete flow from registration to platform usage
- Navigation testing
- Responsive design validation
- Error handling scenarios

## Configuration

### Environment Variables

```bash
# Base URL (default: http://localhost:4000)
PLAYWRIGHT_BASE_URL=http://localhost:4000

# CI mode (enables retries, single worker)
CI=true
```

### Browser Configuration

Tests run on:
- Chromium (Desktop Chrome)
- Firefox
- WebKit (Safari)
- Mobile Chrome (Pixel 5)
- Mobile Safari (iPhone 12)

## Running Tests

```bash
# All tests with all browsers
npm test

# Single browser
npx playwright test --project=chromium

# Headed mode (visible browser)
npm run test:headed

# Debug mode
npm run test:debug

# Generate test report
npm run report

# Record tests (codegen)
npm run codegen
```

## Test Artifacts

Generated in `test-results/`:
- Screenshots on failure
- Videos on first retry
- Trace files for debugging
- JSON results report

## Page Objects

Tests use page object pattern for maintainability:

```typescript
import { AuthPage, ConsolePage } from '../../fixtures/page-objects';

const authPage = new AuthPage(page);
await authPage.login(email, password);

const consolePage = new ConsolePage(page);
await consolePage.selectProvider('anthropic');
await consolePage.sendMessage('Hello!');
```

## Test Data

Test data is centralized in `fixtures/test-data.ts`:

```typescript
import { testUsers, routes, selectors } from '../../fixtures/test-data';

// Use predefined test users
await page.fill(selectors.auth.emailInput, testUsers.existingUser.email);

// Navigate using route constants
await page.goto(routes.dashboard);
```

## CI Integration

Tests are configured to work with CI/CD:

```yaml
# Example GitHub Actions
- name: Run Playwright tests
  run: |
    cd e2e-playwright
    npm ci
    npx playwright install --with-deps
    npm test
  env:
    CI: true
```

## Prerequisites

1. **Phoenix Server**: Must be running on port 4000
2. **Test User**: Create test user `e2e-test@prismatic.dev` with password `E2ETestPassword123!`
3. **Node.js**: Version 18+ required

## Troubleshooting

### Server not starting
```bash
# Start Phoenix server manually first
cd .. && mix phx.server

# Then run tests in another terminal
npm test
```

### Browser installation issues
```bash
# Force reinstall browsers
npx playwright install --force

# Install system dependencies (Linux)
npx playwright install-deps
```

### Flaky tests
```bash
# Run with retries
npx playwright test --retries=3

# Run single test for debugging
npx playwright test -g "test name" --debug
```

## Contributing

1. Follow page object pattern
2. Use data-test attributes for selectors
3. Add visual regression screenshots
4. Document new test scenarios

---

**ARCHER SUPREME Mission Status**: COMPLETE
- Account registration tests: 8 tests
- Login/authentication tests: 12 tests
- User journey tests: 15 tests
- Console tests: 25+ tests
- Total: 60+ comprehensive E2E tests

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
