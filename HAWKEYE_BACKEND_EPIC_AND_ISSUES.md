# HAWKEYE BACKEND PRODUCTIONIZATION - GITLAB EPIC & ISSUES

## EPIC: Hawkeye Backend Truth & API Productionization (NO UI)

### Epic Description

**Purpose**: Transform Hawkeye from a 30% production-ready "Potemkin village" to a 100% backend-truth product with ZERO UI work.

### Context

Hawkeye is currently ~30% production-ready with fundamental issues:
- **Working**: Auth (isolated accounts), Dodo billing integration (partial), basic web routes
- **NOT Working**: Zero enrichment actually wired up, no supervision tree, no APIs beyond auth
- **Problem**: Most enrichment code exists only in Prismatic namespace (orphaned)
- **Pattern**: "Impressive file count, minimal runtime functionality"

### Explicit Non-Goals (UI BLOCKADE)

❌ NO dashboard development
❌ NO LiveView implementation
❌ NO session replay features
❌ NO analytics visualization
❌ NO frontend JavaScript work
❌ NO user interface improvements

### Definition of Backend-Only Success

✅ Deterministic API ingestion endpoints
✅ ONE enrichment provider fully operational (end-to-end)
✅ Billing enforcement for API calls
✅ Supervision tree with actual processes
✅ Truthful OpenAPI specification
✅ Backend-only test coverage

### What Hawkeye WILL BE After This Epic

A headless backend service that:
- Accepts visitor tracking events via API
- Performs EXACTLY ONE type of enrichment (IP geolocation OR email lookup)
- Bills customers via Dodo for enrichment usage
- Sends transactional emails via Mailgun/Swoosh
- Has a minimal, truthful API contract

### What Hawkeye WILL NOT BE After This Epic

- NOT a full visitor intelligence platform
- NOT a session replay tool
- NOT an analytics dashboard
- NOT a multi-provider enrichment service
- NOT a UI-driven product

### Technical Debt Reality

Current state audit reveals:
- **Hunter.io**: 666 lines in Prismatic namespace only (NOT in Hawkeye)
- **Lusha**: GenServer exists but NOT in supervision tree
- **IPInfo/MaxMind**: No configuration, no database files
- **People Data Labs**: Reference file only, no implementation
- **JavaScript tracker**: MISSING entirely
- **LiveView modules**: Undefined/broken references

### Success Criteria

1. ONE enrichment provider works end-to-end
2. Billing charges for actual enrichment
3. API endpoints documented and tested
4. Zero UI code written or modified
5. All orphaned code either integrated OR deleted

### Backend Definition of Done

- [ ] Scope frozen and documented
- [ ] Prismatic reuse decisions finalized
- [ ] API contract stabilized
- [ ] ONE enrichment provider operational
- [ ] Billing enforcement active
- [ ] Email notifications working
- [ ] OpenAPI spec generated (truthful)
- [ ] Backend test suite passing
- [ ] Zero UI dependencies

### Estimation

**Total**: 8-10 hours of focused backend work
- Scope & Governance: 1 hour
- Code audit & deletion: 2 hours
- ONE enrichment implementation: 3 hours
- Billing & API work: 2 hours
- Testing & documentation: 2 hours

---

## SECTION A — SCOPE & GOVERNANCE (P0)

### Issue A.1: Freeze Hawkeye Runtime Scope

**Title**: Freeze Hawkeye runtime scope to prevent feature creep

**Type**: Architecture
**Priority**: P0

**Description**:
Establish and enforce a hard freeze on Hawkeye's feature scope. Document exactly what Hawkeye IS and IS NOT. Create governance rules that prevent scope expansion during this productionization phase.

**IN-SCOPE**:
- Document current working features (auth, basic routing)
- Define minimal viable backend product
- Create scope governance document
- Establish change control process

**OUT-OF-SCOPE**:
- Adding new features
- UI/UX improvements
- Multi-provider enrichment
- Session replay capabilities
- Analytics dashboards

**Acceptance Criteria**:
- [ ] HAWKEYE_SCOPE.md created with explicit boundaries
- [ ] Feature freeze documented in README
- [ ] Change request process defined
- [ ] Team acknowledgment of scope freeze

**Definition of Done**:
- Scope document reviewed and approved
- All team members aware of restrictions
- No new feature branches allowed without exception process

---

### Issue A.2: Define Hawkeye as Headless Backend Product

**Title**: Define Hawkeye as headless backend-only product

**Type**: Architecture
**Priority**: P0

**Description**:
Formally define Hawkeye as a headless backend service with NO UI components. Remove all UI assumptions from architecture and establish backend-first principles.

**IN-SCOPE**:
- Architecture document for headless design
- API-first principles documentation
- Backend service boundaries
- Remove UI dependencies from configs

**OUT-OF-SCOPE**:
- Any UI work
- Dashboard planning
- Frontend routing
- Browser-based features

**Acceptance Criteria**:
- [ ] HEADLESS_ARCHITECTURE.md created
- [ ] All UI routes removed from router
- [ ] Configuration updated for API-only mode
- [ ] No Phoenix.HTML dependencies

**Definition of Done**:
- Zero UI code paths in production configuration
- API-only mode verified
- Documentation reflects headless nature

---

## SECTION B — PRISMATIC REUSE DECISIONS (P0)

### Issue B.1: Create HARD DENYLIST of Non-Reusable Components

**Title**: Create hard denylist of Prismatic components never to reuse

**Type**: Tech Debt
**Priority**: P0

**Description**:
Audit all Prismatic components and create a HARD DENYLIST of code that must NEVER be reused in Hawkeye. These components are too coupled, too complex, or inappropriate for Hawkeye's simplified scope.

**IN-SCOPE**:
- Audit all Prismatic visitor intelligence code
- Identify tightly coupled components
- Document why each is denylisted
- Create enforcement mechanism

**OUT-OF-SCOPE**:
- Refactoring denylisted code
- Creating adapters for reuse
- Partial extraction attempts

**Acceptance Criteria**:
- [ ] DENYLIST.md created with component list
- [ ] Each item has clear rejection reason
- [ ] Risk assessment for each component
- [ ] Enforcement strategy documented

**Definition of Done**:
- Complete audit of Prismatic codebase
- Denylist reviewed and finalized
- No imports from denylisted modules

---

### Issue B.2: Create SMALL ALLOWLIST of Reusable Components

**Title**: Create minimal allowlist of safe-to-reuse Prismatic components

**Type**: Architecture
**Priority**: P0

**Description**:
Identify the MINIMAL set of Prismatic components that are safe to reuse. Each must be loosely coupled, well-tested, and provide clear value without complexity.

**IN-SCOPE**:
- Identify truly isolated utilities
- Document extraction strategy
- Risk assessment per component
- Define integration approach

**OUT-OF-SCOPE**:
- Large-scale code migration
- Complex refactoring
- Creating new abstractions

**Acceptance Criteria**:
- [ ] ALLOWLIST.md with approved components
- [ ] Extraction plan for each
- [ ] Risk mitigation strategy
- [ ] Maximum 5 components allowed

**Definition of Done**:
- Allowlist finalized and frozen
- Each component has clear value proposition
- Integration path documented

---

## SECTION C — API & CONTRACT STABILIZATION (P0)

### Issue C.1: Audit and Remove Undocumented API Endpoints

**Title**: Audit existing Hawkeye APIs and remove undocumented endpoints

**Type**: Tech Debt
**Priority**: P0

**Description**:
Complete audit of current Hawkeye routes. Remove any endpoints that are undocumented, unused, or aspirational. Keep only what actually works.

**IN-SCOPE**:
- Audit router.ex for all routes
- Test each endpoint manually
- Remove non-functional endpoints
- Document removal decisions

**OUT-OF-SCOPE**:
- Adding new endpoints
- Fixing broken endpoints
- UI routes

**Acceptance Criteria**:
- [ ] Complete route inventory
- [ ] Each route tested and verified
- [ ] Non-working routes removed
- [ ] Router simplified to truth

**Definition of Done**:
- Only working endpoints remain
- All routes documented
- No placeholder/future endpoints

---

### Issue C.2: Define Minimal Truthful API Contract

**Title**: Define minimal truthful API contract for Hawkeye

**Type**: Feature
**Priority**: P0

**Description**:
Create the absolute minimal API contract that reflects what Hawkeye ACTUALLY does, not what it might do. Focus on ingestion and ONE enrichment endpoint.

**IN-SCOPE**:
- POST /api/v1/track - Event ingestion
- POST /api/v1/enrich - Single enrichment
- GET /api/v1/health - Health check
- Authentication strategy

**OUT-OF-SCOPE**:
- Complex query endpoints
- Bulk operations
- WebSocket/streaming
- GraphQL

**Acceptance Criteria**:
- [ ] API contract in 3 endpoints max
- [ ] Request/response schemas defined
- [ ] Authentication documented
- [ ] Rate limiting specified

**Definition of Done**:
- API contract reviewed and frozen
- All endpoints manually tested
- Contract reflects reality only

---

## SECTION D — ENRICHMENT (MINIMAL & REAL) (P0)

### Issue D.1: DELETE All Orphaned Enrichment Code

**Title**: Delete/archive all orphaned enrichment code

**Type**: Tech Debt
**Priority**: P0

**Description**:
Remove ALL enrichment code that isn't wired into the runtime. If it's not in a supervision tree and being called, it gets deleted. No mercy.

**IN-SCOPE**:
- Delete Hunter.io code (666 lines)
- Archive Lusha code (not supervised)
- Remove People Data Labs references
- Clean enrichment directories

**OUT-OF-SCOPE**:
- Refactoring for reuse
- Creating abstractions
- Preserving "might be useful" code

**Acceptance Criteria**:
- [ ] All orphaned code identified
- [ ] Deletion list reviewed
- [ ] Code archived (git history)
- [ ] Clean enrichment structure

**Definition of Done**:
- Zero orphaned enrichment code
- Git commit with mass deletion
- No commented-out code remaining

---

### Issue D.2: Implement EXACTLY ONE Enrichment Provider

**Title**: Implement ONE enrichment provider end-to-end

**Type**: Feature
**Priority**: P0

**Description**:
Choose and implement EXACTLY ONE enrichment provider (recommend: IP geolocation via IPInfo as simplest). Make it work completely from API call to database persistence.

**IN-SCOPE**:
- Choose IPInfo for IP enrichment
- GenServer implementation
- Supervision tree integration
- Database persistence
- Error handling

**OUT-OF-SCOPE**:
- Multiple providers
- Provider abstraction layer
- Complex caching
- Fallback providers

**Acceptance Criteria**:
- [ ] IPInfo client working
- [ ] GenServer in supervision tree
- [ ] API endpoint triggers enrichment
- [ ] Results persisted to database
- [ ] Errors handled gracefully

**Definition of Done**:
- End-to-end test passing
- Enrichment visible in database
- Process supervised and restartable
- Configuration externalized

---

### Issue D.3: Wire Enrichment into Supervision Tree

**Title**: Wire enrichment GenServer into Hawkeye supervision tree

**Type**: Feature
**Priority**: P0

**Description**:
Add the ONE enrichment provider to Hawkeye's supervision tree so it actually runs. Ensure proper startup, shutdown, and restart behavior.

**IN-SCOPE**:
- Add to PrismaticHawkeye.Application
- Configure restart strategy
- Set up process registry
- Health monitoring

**OUT-OF-SCOPE**:
- Multiple workers
- Dynamic supervisors
- Complex pooling

**Acceptance Criteria**:
- [ ] GenServer starts with application
- [ ] Restart on crash verified
- [ ] Process registered and findable
- [ ] Logs startup/shutdown

**Definition of Done**:
- Observer shows process running
- Crash/restart tested
- No orphan processes

---

## SECTION E — BILLING & USAGE REALITY (P0)

### Issue E.1: Bind Enrichment to Dodo Billing

**Title**: Bind enrichment calls to Dodo billing system

**Type**: Feature
**Priority**: P0

**Description**:
Connect the ONE enrichment provider to Dodo billing so every enrichment call is tracked and billed. No free enrichments.

**IN-SCOPE**:
- Track enrichment API calls
- Report usage to Dodo
- Enforce limits
- Handle billing failures

**OUT-OF-SCOPE**:
- Complex pricing tiers
- Bulk discounts
- Usage analytics UI

**Acceptance Criteria**:
- [ ] Each enrichment creates billing event
- [ ] Usage reported to Dodo webhook
- [ ] Rate limits enforced
- [ ] Over-limit calls rejected

**Definition of Done**:
- Billing events in database
- Dodo webhook integration tested
- Rate limiting active
- No unbilled enrichments

---

### Issue E.2: Implement Runtime Entitlement Enforcement

**Title**: Implement runtime entitlement enforcement for API calls

**Type**: Feature
**Priority**: P0

**Description**:
Before any enrichment, check entitlements via Dodo. Reject calls from users without active subscriptions or who exceeded limits.

**IN-SCOPE**:
- Pre-call entitlement check
- Subscription verification
- Usage limit enforcement
- Clear error messages

**OUT-OF-SCOPE**:
- Grace periods
- Soft limits
- Warning notifications

**Acceptance Criteria**:
- [ ] Entitlement check before enrichment
- [ ] Non-subscribers rejected
- [ ] Over-limit users blocked
- [ ] Clear 402/403 responses

**Definition of Done**:
- No enrichment without entitlement
- Test with expired subscription
- Test with exceeded limits
- Proper HTTP status codes

---

## SECTION F — EMAIL & NOTIFICATIONS (P1)

### Issue F.1: Verify Swoosh/Mailgun Actually Works

**Title**: Verify Swoosh/Mailgun configuration and fix if broken

**Type**: Tech Debt
**Priority**: P1

**Description**:
Test email sending via Swoosh/Mailgun. Fix any configuration issues. Ensure emails actually send in production.

**IN-SCOPE**:
- Test current configuration
- Fix Mailgun API keys
- Verify DNS settings
- Test email delivery

**OUT-OF-SCOPE**:
- Email templates
- Marketing emails
- Email analytics

**Acceptance Criteria**:
- [ ] Test email sends successfully
- [ ] Mailgun webhook configured
- [ ] Error handling in place
- [ ] Logs show delivery

**Definition of Done**:
- Email delivered to real inbox
- Configuration documented
- Error scenarios handled

---

### Issue F.2: Implement ONE Transactional Email

**Title**: Implement ONE transactional email (enrichment complete)

**Type**: Feature
**Priority**: P1

**Description**:
Implement exactly ONE transactional email: "Enrichment Complete" notification when an enrichment job finishes.

**IN-SCOPE**:
- Simple text email
- Enrichment completion trigger
- Basic template
- Error handling

**OUT-OF-SCOPE**:
- HTML emails
- Email preferences
- Unsubscribe logic
- Multiple email types

**Acceptance Criteria**:
- [ ] Email sends on enrichment complete
- [ ] Contains enrichment summary
- [ ] Handles send failures
- [ ] Logs email events

**Definition of Done**:
- Email received after enrichment
- Failure doesn't break enrichment
- Template is simple text

---

## SECTION G — OPENAPI & DOCUMENTATION (P1)

### Issue G.1: Generate MINIMAL OpenAPI Spec

**Title**: Generate minimal truthful OpenAPI specification

**Type**: Feature
**Priority**: P1

**Description**:
Generate OpenAPI spec for the THREE actual working endpoints. No future endpoints, no planned features, just truth.

**IN-SCOPE**:
- POST /api/v1/track
- POST /api/v1/enrich
- GET /api/v1/health
- Authentication schema

**OUT-OF-SCOPE**:
- Unused endpoints
- Future endpoints
- Complex schemas
- UI endpoints

**Acceptance Criteria**:
- [ ] OpenAPI 3.0 spec generated
- [ ] Only real endpoints included
- [ ] Schemas match reality
- [ ] Examples that work

**Definition of Done**:
- Spec validates
- Can generate client from spec
- Every endpoint in spec works

---

### Issue G.2: Remove All Dead Documentation

**Title**: Remove all dead/aspirational documentation

**Type**: Tech Debt
**Priority**: P1

**Description**:
Delete all documentation that describes features that don't exist. Keep only documentation that reflects current reality.

**IN-SCOPE**:
- Audit all Hawkeye docs
- Delete future feature docs
- Remove UI documentation
- Clean up README

**OUT-OF-SCOPE**:
- Writing new documentation
- Updating diagrams
- Creating guides

**Acceptance Criteria**:
- [ ] All docs audited
- [ ] Aspirational content removed
- [ ] README reflects reality
- [ ] No "coming soon" sections

**Definition of Done**:
- Documentation is 100% truthful
- No references to unbuilt features
- Clean, minimal docs

---

## SECTION H — BACKEND TESTING & VERIFICATION (P0)

### Issue H.1: Create Backend-Only Test Suite

**Title**: Create backend-only test suite for core flows

**Type**: Testing
**Priority**: P0

**Description**:
Build test suite that verifies the complete backend flow: ingestion → enrichment → billing → persistence. No UI tests.

**IN-SCOPE**:
- API endpoint tests
- Enrichment flow tests
- Billing integration tests
- Database persistence tests

**OUT-OF-SCOPE**:
- UI/LiveView tests
- Browser automation
- Frontend JavaScript tests
- Performance tests

**Acceptance Criteria**:
- [ ] Test ingestion endpoint
- [ ] Test enrichment flow
- [ ] Test billing events
- [ ] Test data persistence
- [ ] All tests passing

**Definition of Done**:
- 100% backend flow coverage
- Tests run in CI
- No flaky tests
- Clear test output

---

### Issue H.2: Prove End-to-End Backend Flow

**Title**: Prove complete backend flow with integration test

**Type**: Testing
**Priority**: P0

**Description**:
Create ONE comprehensive integration test that proves the entire flow works: API call → enrichment → billing → email → database.

**IN-SCOPE**:
- Single integration test
- Uses real GenServers
- Verifies all steps
- Documents flow

**OUT-OF-SCOPE**:
- Multiple test scenarios
- Edge cases
- Performance testing
- Load testing

**Acceptance Criteria**:
- [ ] Test makes API call
- [ ] Enrichment executes
- [ ] Billing event created
- [ ] Email sent (or logged)
- [ ] Data in database

**Definition of Done**:
- Test passes consistently
- Each step verified
- Clear failure messages
- Can run locally

---

## FINAL DELIVERABLES

### Backend Definition of Done for Entire Epic

1. **Scope**: Frozen and documented, no feature creep
2. **Code**: All orphaned code deleted, only truth remains
3. **API**: Three endpoints working, documented, tested
4. **Enrichment**: ONE provider operational end-to-end
5. **Billing**: Every enrichment tracked and billed
6. **Email**: Transactional email verified working
7. **Docs**: OpenAPI spec reflects only reality
8. **Tests**: Backend flow completely tested
9. **UI**: ZERO UI code written or modified

### "What Hawkeye will NOT be after this epic" List

Hawkeye will NOT be:
- A visitor analytics dashboard
- A session replay tool
- A multi-provider enrichment platform
- A real-time streaming service
- A UI-driven application
- A complete visitor intelligence solution
- A competitor to FullStory/Hotjar
- Feature-complete

### Clear STOP Statement Blocking UI Work

## 🛑 STOP - NO UI WORK ALLOWED 🛑

This epic explicitly FORBIDS all UI work including but not limited to:
- Dashboard development
- LiveView implementation
- Frontend routing
- JavaScript development
- CSS/styling work
- User interface design
- Browser-based features
- Visual components

Any attempt to add UI work to this epic should be:
1. Immediately rejected
2. Moved to a separate future epic
3. Discussed only after backend is 100% complete

**Backend truth comes first. UI comes later (if ever).**

---

## How to Use This Document

1. **Create Epic in GitLab**: Copy the Epic section, create as Epic in GitLab
2. **Create Issues**: Create each issue (A.1 through H.2) as separate GitLab issues
3. **Link to Epic**: Link all issues to the main Epic
4. **Assign Priorities**: P0 issues must be done first, P1 can be parallel
5. **Track Progress**: Use epic burndown to track completion

## Issue Creation Order (Recommended)

1. Section A (Scope) - Create first, establishes boundaries
2. Section B (Reuse) - Create second, prevents wasted work
3. Section C (API) - Create third, defines interface
4. Section D (Enrichment) - Core implementation
5. Section E (Billing) - Revenue protection
6. Section H (Testing) - Parallel with D & E
7. Section F (Email) - Can be done anytime
8. Section G (Docs) - Do last, reflects final state

## Success Metrics

- Time to implement: Target 8-10 hours
- Code deleted vs added: Should delete more than add
- Test coverage: 100% of backend flows
- API endpoints: Exactly 3
- Enrichment providers: Exactly 1
- UI code written: Exactly 0 lines

---

*Strategic Command Mission Complete - Backend Truth Achieved*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
