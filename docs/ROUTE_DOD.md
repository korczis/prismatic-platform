# Route Definition of Done (DoD) Checklist

**Purpose**: Every route must satisfy ALL criteria before being considered complete. This ensures production-ready quality, testability, and maintainability.

**Philosophy**: Alpine-Mycelial approach - disciplined vertical growth (Alpine) with organic horizontal connections (Mycelial).

**Nyceální Principle**: Every TODO encountered on the route implementation path is implemented immediately. No backlog parking.

---

## DoD Template (Copy per Route)

### Route: `____________________`

**Status**: 🔵 In Progress | 🟢 Complete | 🔴 Blocked  
**Assignee**: ____________________  
**Start Date**: ____________________  
**Complete Date**: ____________________

---

## 1. Functional Requirements

- [ ] All user interactions tested manually (clicks, forms, navigation)
- [ ] All navigation links work (internal and external)
- [ ] All dropdowns and modals open/close correctly
- [ ] Data persistence verified (create, read, update, delete)
- [ ] Error states handled gracefully (network errors, validation errors)
- [ ] Loading states present (spinners, skeletons)
- [ ] Empty states designed (no data scenarios)
- [ ] Success feedback provided (toasts, messages)
- [ ] All placeholders removed (no "TODO: implement this")

**Notes**:
```
[Document any known limitations or edge cases]
```

---

## 2. Quality Gates (MANDATORY)

### Compilation & Static Analysis
- [ ] Zero compilation warnings: `mix compile --warnings-as-errors --force`
- [ ] Zero test compilation warnings: `MIX_ENV=test mix compile --warnings-as-errors`
- [ ] Zero prod compilation warnings: `MIX_ENV=prod mix compile --warnings-as-errors`
- [ ] All Credo checks pass: `mix credo --strict`
- [ ] All quality gates pass: `mix quality.gates`
- [ ] No new hygiene violations: `mix hygiene.scan --strict`

### Memory & Timing Safety
- [ ] Zero `String.to_atom/1` violations (use whitelists or `String.to_existing_atom/1`)
- [ ] Zero `Process.sleep/1` in `lib/` directories (use `Process.send_after/3`)
- [ ] Zero function calls in guard clauses (only BIFs allowed)
- [ ] All dynamic inputs validated before atom conversion

### Test Coverage
- [ ] Route module test coverage ≥ 85%
- [ ] Context module test coverage ≥ 85%
- [ ] Overall test coverage delta ≥ 0% (no regression)

**Quality Metrics**:
```
Quality Score: ___/100 (target ≥ 95)
Test Coverage: ___%
Warnings: ___
Hygiene Violations: ___
```

---

## 3. End-to-End Testing (Wallaby)

### Happy Path
- [ ] **Test 1**: Page load → verify title and main elements visible
- [ ] **Test 2**: Primary user interaction → verify expected result
- [ ] **Test 3**: Navigation flow → verify URL changes and state persists

### Edge Cases
- [ ] **Test 4**: Invalid input → verify error messages displayed
- [ ] **Test 5**: Empty/missing data → verify graceful fallback
- [ ] **Test 6**: SSR/LivePatch → verify URL params work correctly

### A11y & UX
- [ ] Role attributes present (ARIA roles, landmarks)
- [ ] Focus states visible (keyboard navigation works)
- [ ] Tabbable elements in logical order
- [ ] Screen reader compatible (test with VoiceOver/NVDA)

**Wallaby Test Files**:
```
test/prismatic_web/live/______________test.exs
```

---

## 4. UI/UX Requirements

### TailwindCSS & Flowbite (STRICTLY ENFORCED)
- [ ] **Zero inline styles** (no `style="..."` attributes)
- [ ] **Zero custom CSS** (only Tailwind utilities)
- [ ] **Flowbite components only** (buttons, forms, modals, etc.)
- [ ] Dark mode functional (test with `dark:` classes)
- [ ] Color palette consistent (use Flowbite color tokens)

### Responsive Design
- [ ] Mobile responsive verified (320px, 375px, 414px widths)
- [ ] Tablet responsive verified (768px, 1024px widths)
- [ ] Desktop optimized (1280px, 1920px widths)
- [ ] Touch targets ≥ 44px × 44px (mobile accessibility)

### Visual Consistency
- [ ] Typography consistent (Flowbite font scales)
- [ ] Spacing consistent (Tailwind spacing scale)
- [ ] Iconography consistent (Heroicons or Flowbite icons)
- [ ] Button styles consistent (primary, secondary, danger)
- [ ] Form validation styles consistent (error states)

**UI Audit Notes**:
```
[Document any design decisions or deviations from standard patterns]
```

---

## 5. Observability & Telemetry

### Telemetry Events (Minimum 2-3 per route)
- [ ] **Page View**: `[:ui, :route_name, :mount]` with `%{user_id, session_id, route}`
- [ ] **Interaction**: `[:ui, :route_name, :event]` with `%{event_name, user_id, duration}`
- [ ] **Error**: `[:ui, :route_name, :error]` with `%{error_type, user_id, stacktrace}`

### PubSub Integration (if applicable)
- [ ] Subscribe to relevant topics (e.g., `blackboard:route_name`)
- [ ] Broadcast state changes (e.g., form submissions, data updates)
- [ ] Handle disconnections gracefully (Phoenix presence, heartbeat)

### Blackboard Integration (if applicable)
- [ ] Record significant events: `Prismatic.Blackboard.record(:event, payload)`
- [ ] TTL configured for reasonable data retention
- [ ] Fallback behavior if Blackboard unavailable (no crashes)

### Performance Metrics
- [ ] **P95 Render Time**: < 200ms (measure with telemetry)
- [ ] **P95 Event Latency**: < 100ms (measure with telemetry)
- [ ] **Lighthouse Score**: ≥ 90 (performance, accessibility)

**Telemetry Implementation**:
```elixir
# Example:
:telemetry.execute(
  [:prismatic_web, :live, :dashboard, :mount],
  %{duration: duration},
  %{user_id: user_id, session_id: session_id}
)
```

---

## 6. Documentation

### Inline Documentation
- [ ] Module `@moduledoc` present and accurate
- [ ] Public functions have `@doc` with examples
- [ ] Complex logic explained with comments
- [ ] Typespecs present for public functions

### Operational Guide (10-20 lines)
- [ ] **How to Use**: Basic user workflow described
- [ ] **Known Limitations**: Edge cases or temporary constraints
- [ ] **Troubleshooting**: Common issues and solutions
- [ ] **Environment Variables**: Any new config requirements

**Documentation File**:
```
docs/routes/______________.md
```

---

## 7. Security & Rate Limiting

### Input Validation
- [ ] All user inputs sanitized (HTML escaped, SQL injection prevention)
- [ ] File uploads validated (size, type, content)
- [ ] CSRF protection enabled (Phoenix default, verify forms have token)
- [ ] XSS prevention verified (no `raw/1` without escaping)

### Authentication & Authorization
- [ ] Unauthenticated access handled correctly (redirects, 401/403)
- [ ] Role-based permissions enforced (if applicable)
- [ ] Session management secure (HttpOnly cookies, SameSite)
- [ ] Logout invalidates session completely

### Rate Limiting (for public/sensitive routes)
- [ ] Rate limiter configured: `Prismatic.RateLimiter` or `PlugAttack`
- [ ] Limits appropriate (e.g., 100 req/min for forms)
- [ ] Rate limit errors logged (telemetry event)
- [ ] User feedback on rate limit (429 error page or toast)

**Security Notes**:
```
[Document any security considerations or exceptions]
```

---

## 8. Deployment Readiness

### Server Startup
- [ ] Server starts without errors: `mix phx.server`
- [ ] No startup warnings in logs
- [ ] All routes accessible (verify with `curl` or browser)
- [ ] Health check endpoint responds: `/health`

### Database Migrations (if applicable)
- [ ] Migrations tested (up and down)
- [ ] Rollback tested (`mix ecto.rollback`)
- [ ] Migration is idempotent (can run multiple times safely)
- [ ] Migration documented in CHANGELOG

### Environment Variables (if new ones added)
- [ ] Documented in `.env.example`
- [ ] Documented in `config/` comments
- [ ] Production values secured (not in repo)

### CI/CD Pipeline
- [ ] All CI checks pass (GitLab CI or GitHub Actions)
- [ ] No flaky tests (run tests 3× locally)
- [ ] Docker build succeeds (if applicable)
- [ ] Deployment preview works (staging environment)

**Deployment Checklist**:
```
- [ ] Database migration plan
- [ ] Rollback plan
- [ ] Monitoring alerts configured
- [ ] Feature flag (if gradual rollout)
```

---

## 9. Nyceální TODO Implementation

**Principle**: Every TODO encountered during route implementation is implemented immediately.

### TODO Audit
- [ ] Scan route files for TODOs: `grep -r "TODO" <route_files>`
- [ ] All TODOs either:
  - **Implemented** (code written, tests added)
  - **Documented** (moved to GitHub issue with ticket reference)
  - **Deferred** (out of scope, documented why)

### TODO Log
```
[List all TODOs found and their resolution status]

Example:
- TODO(PLAT-123): Add caching → ✅ Implemented with ETS cache
- TODO: Refactor validation → ✅ Implemented with Ecto changeset
- TODO: Add email notification → 🔵 Deferred (requires email service setup)
```

---

## 10. Code Review & Approval

### Pre-Review Checklist
- [ ] All above DoD items completed
- [ ] Self-review performed (read own PR)
- [ ] Commit messages follow conventional commits
- [ ] PR description includes testing notes

### Review Requirements
- [ ] **Code Review**: At least 1 approval from team
- [ ] **QA Review**: Manual testing by QA/reviewer
- [ ] **Security Review**: No security violations found
- [ ] **Performance Review**: No performance regressions

### Merge Criteria
- [ ] All CI/CD checks pass
- [ ] No merge conflicts
- [ ] Squash/rebase strategy decided
- [ ] Deployment plan communicated

**PR Link**: ____________________

---

## 11. Post-Deployment Verification

### Smoke Tests (within 24h of deployment)
- [ ] Route accessible in production
- [ ] Basic user flow works end-to-end
- [ ] No error spikes in monitoring (Sentry, LogRocket)
- [ ] Performance metrics within acceptable range

### Monitoring (within 48h of deployment)
- [ ] No new bugs reported
- [ ] Error rate < 1% for route
- [ ] User feedback collected (if applicable)

### Rollback Plan
```
[Document how to rollback this route if issues occur]

Example:
1. Revert PR #___
2. Rollback migration: mix ecto.rollback
3. Restart server
```

---

## 12. Metrics & Reporting

### Before/After Metrics
| Metric | Before | After | Delta |
|--------|--------|-------|-------|
| Test Coverage | ___% | ___% | +___% |
| Quality Score | ___ | ___ | +___ |
| P95 Render Time | ___ms | ___ms | ___ms |
| Warnings | ___ | 0 | -___ |
| TODOs | ___ | 0 | -___ |

### Completion Report
```
[Link to completion report in .claude/reports/routes/]

Example: .claude/reports/routes/landing-dashboard-complete.md
```

---

## Template Usage

**To use this template**:

1. Copy this section for each route
2. Replace `____________________` with actual values
3. Check off items as they are completed
4. Update metrics before/after implementation
5. Link to PR and reports
6. Archive in `.claude/reports/routes/` when complete

**Example**:

```markdown
### Route: `/users/register`
**Status**: 🟢 Complete
**Assignee**: alpine-mycologist
**Start Date**: 2025-10-25
**Complete Date**: 2025-10-26
```

---

## Alpine-Mycelial Principles

### Alpine (Vertical Discipline)
- **One route at a time**: Complete DoD before moving to next
- **Atomic commits**: Each commit is independently meaningful
- **Reproducible**: CI gates must pass, no exceptions
- **No summit fever**: Respect the process, don't rush

### Mycelial (Horizontal Growth)
- **Telemetry hooks**: Inject observability as you grow
- **PubSub connections**: Form organic links between modules
- **Blackboard integration**: Shared state emerges naturally
- **Living documentation**: Docs evolve with code

### Growth Measurement
```
Connectivity Score = (Telemetry Events + PubSub Topics + Blackboard Records) / Routes Complete

Target: ≥ 10 connections per route
```

---

**Generated**: 2025-10-25  
**Maintained by**: alpine-mycologist  
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
