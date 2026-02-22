# SPARKLINE NEXT: Milestone & Issues Plan

## A) MILESTONE: SPARKLINE NEXT - Contract Lock + Accounts/Billing Foundations

### Title
**SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations**

### Description
This milestone completes the transition from Core Engine development to production-ready foundations by:
1. **Locking the API contract** (v1.0.0) with invariant tests ensuring zero regressions
2. **Architecting Accounts & Billing domains** as separate, user-aware layers (no DB yet)
3. **Implementing database layer** only after domains are properly designed

This maintains Sparkline.Core as a pure, user-agnostic BE kernel while building the necessary business logic layers for production deployment.

### Success Metrics
- ✅ API Contract v1.0.0 locked with 100% invariant test coverage
- ✅ Zero breaking changes allowed to `/api/v1/analyze` shape
- ✅ Accounts domain architected with User/Workspace/Auth abstractions
- ✅ Billing domain architected with Plan/Credit/Usage abstractions
- ✅ Database migrations clean and reversible
- ✅ All domains maintain clear boundaries (no coupling)

### Scope IN
- API contract invariant testing and versioning
- Accounts domain architecture (no DB)
- Billing domain architecture (no DB)
- Database implementation for accounts/billing
- Usage tracking and credit ledger design
- Provider abstraction for future billing systems

### Scope OUT
- UI/Frontend work (separate milestone)
- Rate limiting/abuse prevention (future milestone)
- Payment processing integration (future milestone)
- Core Engine modifications (frozen at v1.0.0)
- User preference system (future milestone)

### Suggested Timeline
- **Start Date**: 2025-01-02
- **Target Completion**: 2025-01-16 (2 weeks)
- **Review Date**: 2025-01-17

---

## B) ISSUES BY STEP

### STEP 1: BE ZABETONOVÁNÍ / Contract Lock

#### Issue 1.1: API Contract Invariant Tests
**Title**: Implement API contract invariant tests for v1.0.0 lock

**Problem Statement**:
The Sparkline Core Engine API is stable but lacks formal contract tests to prevent regressions. We need comprehensive invariant tests that fail immediately on any shape/behavior change.

**Scope IN**:
- Property-based tests for API shape invariants
- Response structure validation tests
- Error response format tests
- HTTP status code invariant tests
- Content-Type header validation

**Scope OUT**:
- Performance tests (already exist)
- Core logic tests (already exist)
- New API endpoints

**Definition of Done**:
- [ ] 100+ invariant tests covering all API response shapes
- [ ] Tests fail on any structural change
- [ ] CI pipeline configured to run invariant tests first
- [ ] Documentation of invariant test approach

**Verification Commands**:
```bash
mix test test/sparkline_web/controllers/api/v1/analyze_controller_invariant_test.exs
mix test --tag invariant
grep -r "invariant" test/ | wc -l  # Should show 100+ test cases
```

**Labels**: `api`, `testing`, `contract`, `critical`
**Weight**: 5
**Dependencies**: None (can start immediately)
**Risks**:
- Risk: Tests too brittle → Mitigation: Use schema validation not exact matching
- Risk: Missing edge cases → Mitigation: Review existing 500+ tests for patterns

---

#### Issue 1.2: API Versioning Policy
**Title**: Establish API versioning policy and v1.0.0 freeze

**Problem Statement**:
We need a formal versioning policy that prevents breaking changes to v1.0.0 while allowing future evolution through new versions.

**Scope IN**:
- Versioning policy document
- Version negotiation logic
- Deprecation strategy
- Forward compatibility rules

**Scope OUT**:
- v2 API implementation
- Migration tools

**Definition of Done**:
- [ ] `API_VERSIONING.md` policy document created
- [ ] Version module implemented (search for Router module to add versioning)
- [ ] Tests for version negotiation
- [ ] v1.0.0 marked as frozen in code

**Verification Commands**:
```bash
cat sparkline/API_VERSIONING.md
mix test test/sparkline_web/versioning_test.exs
grep -r "@api_version" lib/sparkline_web/
```

**Labels**: `api`, `architecture`, `policy`
**Weight**: 3
**Dependencies**: Issue 1.1 (needs invariant tests first)
**Risks**:
- Risk: Overly complex versioning → Mitigation: Start with simple URL versioning
- Risk: Version drift → Mitigation: Single source of truth for version

---

### STEP 2: Accounts & Billing Domain Architecture

#### Issue 2.1: Accounts Domain Architecture
**Title**: Design Sparkline.Accounts domain (no DB implementation)

**Problem Statement**:
Sparkline.Core is user-agnostic. We need a separate Accounts domain to handle User, Workspace, and Authentication concerns without coupling to the core engine.

**Scope IN**:
- `Sparkline.Accounts` context design
- User struct and behaviors
- Workspace struct and behaviors
- Authentication abstraction
- Account-Core boundary definition

**Scope OUT**:
- Database implementation
- External auth providers
- User preferences
- Admin features

**Definition of Done**:
- [ ] `lib/sparkline/accounts.ex` context created
- [ ] `lib/sparkline/accounts/user.ex` schema defined
- [ ] `lib/sparkline/accounts/workspace.ex` schema defined
- [ ] `lib/sparkline/accounts/auth.ex` behavior defined
- [ ] Clear boundary tests between Accounts and Core

**Verification Commands**:
```bash
mix compile --warnings-as-errors
mix test test/sparkline/accounts_test.exs
mix credo lib/sparkline/accounts/
```

**Labels**: `accounts`, `architecture`, `domain`
**Weight**: 5
**Dependencies**: None (can run parallel to Step 1)
**Risks**:
- Risk: Core coupling → Mitigation: Use dependency injection
- Risk: Over-engineering → Mitigation: Start with minimal viable domain

---

#### Issue 2.2: Billing Domain Architecture - Plans & Credits
**Title**: Design Sparkline.Billing domain with Plan/Credit abstractions

**Problem Statement**:
We need a billing domain that supports Plan 10 (10 requests/month) and Plan 50 (50 requests/month) with a credit ledger system, without database implementation yet.

**Scope IN**:
- `Sparkline.Billing` context design
- Plan abstraction (Plan10, Plan50)
- Credit ledger design
- Usage accounting interface
- Billing-Core boundary definition

**Scope OUT**:
- Payment processing
- Database implementation
- Billing UI
- Invoice generation

**Definition of Done**:
- [ ] `lib/sparkline/billing.ex` context created
- [ ] `lib/sparkline/billing/plan.ex` behavior defined
- [ ] `lib/sparkline/billing/credit_ledger.ex` module created
- [ ] `lib/sparkline/billing/usage.ex` tracker defined
- [ ] Billing domain completely isolated from Core

**Verification Commands**:
```bash
mix compile --warnings-as-errors
mix test test/sparkline/billing_test.exs
mix dialyzer lib/sparkline/billing/
```

**Labels**: `billing`, `architecture`, `domain`
**Weight**: 5
**Dependencies**: Issue 2.1 (needs Account concept)
**Risks**:
- Risk: Complex credit math → Mitigation: Simple debit/credit ledger
- Risk: Race conditions → Mitigation: Design for eventual consistency

---

#### Issue 2.3: Billing Provider Abstraction
**Title**: Create billing provider abstraction for future integrations

**Problem Statement**:
We need an abstraction layer for billing providers (Stripe, Paddle, etc.) to avoid vendor lock-in while keeping initial implementation simple.

**Scope IN**:
- Provider behavior definition
- Mock provider implementation
- Provider configuration system
- Webhook abstraction

**Scope OUT**:
- Real provider integration
- Payment processing
- PCI compliance

**Definition of Done**:
- [ ] `lib/sparkline/billing/provider.ex` behavior created
- [ ] `lib/sparkline/billing/providers/mock.ex` implementation
- [ ] Provider switching logic tested
- [ ] Webhook handler abstraction defined

**Verification Commands**:
```bash
mix test test/sparkline/billing/provider_test.exs
mix credo lib/sparkline/billing/providers/
```

**Labels**: `billing`, `abstraction`, `future-proof`
**Weight**: 3
**Dependencies**: Issue 2.2 (needs billing domain first)
**Risks**:
- Risk: Over-abstraction → Mitigation: Base on Stripe/Paddle common patterns
- Risk: Leaky abstraction → Mitigation: Focus on credit operations only

---

### STEP 3: Database Implementation

#### Issue 3.1: Database Schema for Accounts
**Title**: Implement database schema and migrations for Accounts domain

**Problem Statement**:
With Accounts domain designed, we need to implement the actual database layer with proper migrations and indexes.

**Scope IN**:
- Users table migration
- Workspaces table migration
- User-Workspace association
- Indexes for performance
- Seed data for testing

**Scope OUT**:
- User preferences
- OAuth tables
- Audit logs

**Definition of Done**:
- [ ] Migration `create_users` implemented
- [ ] Migration `create_workspaces` implemented
- [ ] Migration `create_user_workspaces` implemented
- [ ] All foreign keys and indexes defined
- [ ] Rollback tested for all migrations

**Verification Commands**:
```bash
mix ecto.migrate
mix ecto.rollback --all
mix test test/sparkline/accounts/repo_test.exs
```

**Labels**: `database`, `migration`, `accounts`
**Weight**: 3
**Dependencies**: Issue 2.1 (needs domain design)
**Risks**:
- Risk: Migration failures → Mitigation: Test rollback in CI
- Risk: Missing indexes → Mitigation: EXPLAIN ANALYZE key queries

---

#### Issue 3.2: Database Schema for Billing
**Title**: Implement database schema for billing and usage tracking

**Problem Statement**:
With Billing domain designed, we need database tables for plans, credits, and usage tracking with proper audit trail.

**Scope IN**:
- Plans table (static data)
- Credit ledger table
- Usage events table
- Billing snapshots table
- Proper indexes and constraints

**Scope OUT**:
- Payment transactions
- Invoice storage
- Tax tables

**Definition of Done**:
- [ ] Migration `create_plans` implemented
- [ ] Migration `create_credit_ledger` implemented
- [ ] Migration `create_usage_events` implemented
- [ ] Idempotency keys added where needed
- [ ] Audit columns (inserted_at, updated_at) consistent

**Verification Commands**:
```bash
mix ecto.migrate
mix ecto.rollback --step 3
mix test test/sparkline/billing/repo_test.exs
psql -c "\\d+ credit_ledger"
```

**Labels**: `database`, `migration`, `billing`
**Weight**: 3
**Dependencies**: Issue 2.2 (needs domain design)
**Risks**:
- Risk: Credit calculation errors → Mitigation: Database constraints
- Risk: Usage event loss → Mitigation: Write-ahead logging pattern

---

#### Issue 3.3: Repository Integration Layer
**Title**: Implement Ecto repositories for Accounts and Billing

**Problem Statement**:
We need clean repository modules that implement the domain interfaces using Ecto, maintaining clear separation between domains and database.

**Scope IN**:
- AccountsRepo implementation
- BillingRepo implementation
- Transaction support
- Query optimization
- Repo tests with sandbox

**Scope OUT**:
- Caching layer
- Read replicas
- Database sharding

**Definition of Done**:
- [ ] `lib/sparkline/accounts/repo.ex` implemented
- [ ] `lib/sparkline/billing/repo.ex` implemented
- [ ] All domain functions have repo implementations
- [ ] Repo.transaction used for multi-table operations
- [ ] 100% test coverage with Ecto.Sandbox

**Verification Commands**:
```bash
mix test test/sparkline/accounts/repo_test.exs
mix test test/sparkline/billing/repo_test.exs
mix ecto.query "SELECT COUNT(*) FROM users"
```

**Labels**: `database`, `repository`, `integration`
**Weight**: 5
**Dependencies**: Issues 3.1, 3.2 (needs schemas)
**Risks**:
- Risk: N+1 queries → Mitigation: Preload associations
- Risk: Transaction deadlocks → Mitigation: Consistent lock ordering

---

## C) DEPENDENCY MAP & CRITICAL PATH

### Dependency Graph
```
Step 1: Contract Lock
├── Issue 1.1: API Invariant Tests [Weight: 5] ← START HERE (Critical Path)
└── Issue 1.2: Versioning Policy [Weight: 3] ← Depends on 1.1

Step 2: Domain Architecture (Parallel to Step 1)
├── Issue 2.1: Accounts Domain [Weight: 5] ← Can start immediately
├── Issue 2.2: Billing Domain [Weight: 5] ← Depends on 2.1
└── Issue 2.3: Provider Abstraction [Weight: 3] ← Depends on 2.2

Step 3: Database (Sequential after Step 2)
├── Issue 3.1: Accounts Schema [Weight: 3] ← Depends on 2.1
├── Issue 3.2: Billing Schema [Weight: 3] ← Depends on 2.2
└── Issue 3.3: Repository Layer [Weight: 5] ← Depends on 3.1, 3.2
```

### Critical Path
**Total Weight: 21 points**
1. Issue 1.1: API Invariant Tests (5) - **BLOCKER for contract lock**
2. Issue 2.1: Accounts Domain (5) - **BLOCKER for all user-aware features**
3. Issue 2.2: Billing Domain (5) - **BLOCKER for monetization**
4. Issue 3.3: Repository Layer (5) - **BLOCKER for persistence**
5. Issue 1.2: Versioning Policy (3) - **Enables future evolution**

### Parallel Work Opportunities
- **Team A**: Issues 1.1 → 1.2 (Contract Lock)
- **Team B**: Issues 2.1 → 2.2 → 2.3 (Domain Design)
- **Both Teams**: Step 3 (Database) after domains complete

---

## D) GITLAB EXECUTION PLAN

### Manual Creation Checklist

#### 1. Create Milestone
```bash
# Using glab CLI (if available)
glab milestone create \
  --title "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --description "Lock API v1.0.0 and build Accounts/Billing foundations" \
  --start-date 2025-01-02 \
  --due-date 2025-01-16

# Or manually in GitLab:
# 1. Navigate to Project → Issues → Milestones
# 2. Click "New milestone"
# 3. Copy title and description from above
# 4. Set dates: Jan 2-16, 2025
```

#### 2. Create Issues (Step 1)
```bash
# Issue 1.1: API Invariant Tests
glab issue create \
  --title "Implement API contract invariant tests for v1.0.0 lock" \
  --description "[Copy from Issue 1.1 above]" \
  --label "api,testing,contract,critical" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 5

# Issue 1.2: Versioning Policy
glab issue create \
  --title "Establish API versioning policy and v1.0.0 freeze" \
  --description "[Copy from Issue 1.2 above]" \
  --label "api,architecture,policy" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 3
```

#### 3. Create Issues (Step 2)
```bash
# Issue 2.1: Accounts Domain
glab issue create \
  --title "Design Sparkline.Accounts domain (no DB implementation)" \
  --description "[Copy from Issue 2.1 above]" \
  --label "accounts,architecture,domain" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 5

# Issue 2.2: Billing Domain
glab issue create \
  --title "Design Sparkline.Billing domain with Plan/Credit abstractions" \
  --description "[Copy from Issue 2.2 above]" \
  --label "billing,architecture,domain" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 5

# Issue 2.3: Provider Abstraction
glab issue create \
  --title "Create billing provider abstraction for future integrations" \
  --description "[Copy from Issue 2.3 above]" \
  --label "billing,abstraction,future-proof" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 3
```

#### 4. Create Issues (Step 3)
```bash
# Issue 3.1: Accounts Schema
glab issue create \
  --title "Implement database schema and migrations for Accounts domain" \
  --description "[Copy from Issue 3.1 above]" \
  --label "database,migration,accounts" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 3

# Issue 3.2: Billing Schema
glab issue create \
  --title "Implement database schema for billing and usage tracking" \
  --description "[Copy from Issue 3.2 above]" \
  --label "database,migration,billing" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 3

# Issue 3.3: Repository Layer
glab issue create \
  --title "Implement Ecto repositories for Accounts and Billing" \
  --description "[Copy from Issue 3.3 above]" \
  --label "database,repository,integration" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations" \
  --weight 5
```

#### 5. Link Dependencies
After creating issues, note their IDs and link dependencies:

```bash
# Example (replace with actual issue IDs):
# If Issue 1.1 is #101 and Issue 1.2 is #102:
glab issue update 102 --description "Depends on #101\n\n[existing description]"

# If Issue 2.1 is #103, Issue 2.2 is #104:
glab issue update 104 --description "Depends on #103\n\n[existing description]"

# Continue for all dependencies...
```

#### 6. Create Epic (Optional)
```bash
glab epic create \
  --title "Sparkline Production Foundations" \
  --description "Transform Sparkline Core Engine into production-ready platform" \
  --milestone "SPARKLINE NEXT: Contract Lock + Accounts/Billing Foundations"
```

### Manual GitLab UI Alternative

If `glab` CLI is not available:

1. **Navigate to GitLab Project**
2. **Create Milestone**:
   - Go to Issues → Milestones → New Milestone
   - Copy title, description, and dates from this document

3. **Create Each Issue**:
   - Go to Issues → New Issue
   - Copy title and full description for each issue
   - Add labels manually (create if needed)
   - Assign to milestone
   - Set weight in sidebar

4. **Link Dependencies**:
   - Edit each dependent issue
   - Add "Depends on #[issue-number]" to description
   - Use "Related issues" feature if available

5. **Create Board** (Optional):
   - Go to Issues → Boards
   - Create "SPARKLINE NEXT" board
   - Add lists: To Do, Step 1, Step 2, Step 3, Done

---

## Summary

This milestone provides a clear, dependency-aware path from the completed Sparkline Core Engine v1.0.0 to production-ready foundations. The critical path focuses on:

1. **Locking the contract** to prevent regressions
2. **Designing clean domains** for Accounts and Billing
3. **Implementing persistence** only after domains are solid

Total estimated effort: **31 weight points** across **8 issues** over **2 weeks**.

The approach maintains Sparkline.Core as a pure, user-agnostic kernel while building the necessary business layers for production deployment.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
