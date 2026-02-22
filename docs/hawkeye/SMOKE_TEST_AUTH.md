# HAWKEYE Authenticated Smoke Testing

## Overview

The HAWKEYE smoke test infrastructure now supports optional authenticated testing using a seeded
test user.

## Components

### 1. Mix Task: `hawkeye.seed_smoke_user`

**File**: `apps/prismatic_hawkeye/lib/mix/tasks/hawkeye.seed_smoke_user.ex`

Creates or resets a test user for smoke testing:

- **Email**: `smoke@hawkeye.test`
- **Password**: `SmokeTest123!`
- **Idempotent**: Deletes existing user before creating fresh one
- **Auto-confirmed**: User is confirmed immediately for testing

**Usage**:

```bash
mix hawkeye.seed_smoke_user
```

### 2. Enhanced Smoke Test Script

**File**: `scripts/hawkeye/smoke-4001.sh`

Now supports optional authenticated testing with `SEED=1` environment variable:

**Default Mode** (no seeding):

```bash
./scripts/hawkeye/smoke-4001.sh
```

- Tests GET / (root page)
- Tests GET /api/health
- Tests auth routes (login, register, dashboard redirect)

**Seed Mode** (with authentication):

```bash
SEED=1 ./scripts/hawkeye/smoke-4001.sh
```

- All default tests PLUS:
- Seeds smoke test user via Mix task
- Tests POST /login with smoke credentials
- Verifies redirect to /dashboard

### 3. Demo Script

**File**: `scripts/hawkeye/test-smoke-auth.sh`

Demonstrates the authenticated testing flow:

```bash
./scripts/hawkeye/test-smoke-auth.sh
```

## Testing Workflow

1. **Start the server**:
1.
```bash
mix phx.server
```
1. **Run smoke test with authentication**:
1.
```bash
SEED=1 ./scripts/hawkeye/smoke-4001.sh
```
1. **Manual testing** (if needed):
  - Seed user: `mix hawkeye.seed_smoke_user`
  - Visit: http://localhost:4001/login
  - Login with: smoke@hawkeye.test / SmokeTest123!

## Implementation Details

### Idempotency

The `seed_smoke_user` task is fully idempotent:

1. Checks for existing smoke user
1. Deletes if found
1. Creates fresh user with known credentials
1. Confirms user immediately

### Security Notes

- Test user is only for development/test environments
- Never run in production
- Credentials are hardcoded for predictable testing
- User is auto-confirmed for immediate testing

### Integration Points

The smoke test script integrates seamlessly:

- Detects `SEED=1` environment variable
- Runs Mix task from correct directory
- Tests actual authentication flow
- Verifies redirect behavior

## Benefits

1. **Automated Auth Testing**: No manual user creation needed
1. **Idempotent**: Safe to run multiple times
1. **Predictable**: Same credentials every time
1. **Isolated**: Dedicated test user won't interfere with other data
1. **Fast**: Immediate confirmation, no email verification needed

## Future Enhancements

Consider adding:

- [ ] Additional test users with different roles
- [ ] Token-based authentication testing
- [ ] Session persistence testing
- [ ] Rate limiting validation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
