# Next Rollout Plan
## Detailed Plan for Next 3 Batches

**Planning Date:** 2025-10-19
**Planning Horizon:** Batches B1-1, B1-2, B1-3 (Weeks 1-3)
**Tier:** Priority Tier 1 - Critical Memory Safety
**Status:** 🟢 READY FOR EXECUTION

---

## Overview

This document provides detailed planning for the next 3 batches of the hygiene improvement initiative. Each batch focuses on eliminating **String.to_atom** violations in critical external-facing modules to reduce memory exhaustion risk.

### Batch Summary

| Batch ID | Week | Target | Files | Violations | Priority | Risk | Estimated Effort |
|----------|------|--------|-------|------------|----------|------|------------------|
| B1-1 | 1 | API Controllers | 8 | 15 | CRITICAL | HIGH | 16-20h |
| B1-2 | 2 | Request Parsers | 10 | 22 | CRITICAL | HIGH | 22-28h |
| B1-3 | 3 | Auth/Security | 9 | 18 | HIGH | HIGH | 18-24h |
| **Total** | **1-3** | **27 files** | **27** | **55** | | | **56-72h** |

---

## Batch B1-1: API Controllers (Week 1)

### Objective
Eliminate String.to_atom violations in API controllers to prevent memory exhaustion attacks via malicious API requests.

### Target Modules

| # | Module | Path | Violations | Priority | Notes |
|---|--------|------|------------|----------|-------|
| 1 | `PrismaticWeb.Controllers.SocietiesApiController` | apps/prismatic_web/lib/controllers | 1 | CRITICAL | External API endpoint |
| 2 | `PrismaticWeb.Controllers.ChartDataController` | apps/prismatic_web/lib/controllers | 5 | CRITICAL | High-traffic endpoint |
| 3 | `PrismaticWeb.Controllers.EUOSINTProviderApiController` | apps/prismatic_web/lib/controllers | 1 | CRITICAL | OSINT API surface |
| 4 | `PrismaticWeb.Controllers.ObservabilityController` | apps/prismatic_web/lib/controllers | 2 | HIGH | Metrics endpoint |
| 5 | `PrismaticWeb.Controllers.OSINTApiController` | apps/prismatic_web/lib/controllers | 1 | HIGH | Investigation API |
| 6 | `PrismaticWeb.Controllers.MirrorController` | apps/prismatic_web/lib/controllers | 3 | MEDIUM | Internal mirroring |
| 7 | `PrismaticWeb.Controllers.AuthController` | apps/prismatic_web/lib/controllers | 1 | HIGH | Authentication flow |
| 8 | `PrismaticWeb.Controllers.MCPController` | apps/prismatic_web/lib/controllers | 1 | MEDIUM | MCP coordination |

**Total:** 8 files, 15 violations

### Implementation Strategy

**Pattern Analysis:**
Most violations occur in parameter parsing and dynamic action routing. Common pattern:
```elixir
# BEFORE (Unsafe)
def handle_action(conn, %{"action" => action_name}) do
  action = String.to_atom(action_name)  # Dangerous!
  apply(__MODULE__, action, [conn])
end
```

**Recommended Approach:**
```elixir
# AFTER (Safe with whitelist)
@valid_actions ~w(create update delete list show)a

def handle_action(conn, %{"action" => action_name}) when action_name in ["create", "update", "delete", "list", "show"] do
  action = String.to_existing_atom(action_name)
  apply(__MODULE__, action, [conn])
end

def handle_action(conn, %{"action" => _invalid}) do
  conn
  |> put_status(:bad_request)
  |> json(%{error: "Invalid action"})
end
```

### Risk Assessment

**Technical Risks:**
- **API Breaking Changes:** LOW (whitelist approach preserves existing valid requests)
- **Performance Impact:** MINIMAL (String.to_existing_atom is fast)
- **Test Coverage Gaps:** MEDIUM (need to add tests for invalid inputs)

**Business Risks:**
- **User Impact:** NONE (malicious inputs were already problematic)
- **Service Availability:** NONE (changes are backwards compatible)
- **Data Integrity:** NONE (no data model changes)

**Mitigation:**
- Comprehensive test suite for all valid actions
- Integration tests for error cases
- Load testing to verify performance
- Gradual rollout with canary deployment

### Testing Requirements

**Unit Tests (Required):**
- ✅ Test all valid action names
- ✅ Test invalid action names (expect error)
- ✅ Test edge cases (empty string, special chars, very long strings)
- ✅ Test case sensitivity
- ✅ Test whitelist completeness

**Integration Tests (Required):**
- ✅ Full API workflow with valid requests
- ✅ API error handling for invalid requests
- ✅ Authentication flow preservation
- ✅ Authorization checks still work

**Performance Tests (Recommended):**
- ✅ Benchmark API response times (before/after)
- ✅ Load test with concurrent requests
- ✅ Memory profiling under load

### Success Criteria

**Mandatory:**
- ✅ All 15 violations resolved
- ✅ Zero compilation warnings
- ✅ All tests passing (existing + new)
- ✅ Credo strict mode passes
- ✅ Quality gate score ≥ 95
- ✅ Code review approved by 2+ engineers

**Performance:**
- ✅ API response time delta < +2%
- ✅ Memory usage delta < +1%
- ✅ Zero new process leaks

**Validation:**
- ✅ Manual testing of all affected endpoints
- ✅ Integration tests green
- ✅ Staging deployment successful

### Timeline

**Monday (Oct 19):**
- Morning: Kickoff meeting, review this plan
- Afternoon: Set up performance baseline, gather current metrics

**Tuesday (Oct 20):**
- Morning: Implement ChartDataController (5 violations)
- Afternoon: Implement MirrorController (3 violations)
- Evening: Open draft PR for early feedback

**Wednesday (Oct 21):**
- Morning: Implement ObservabilityController (2 violations)
- Afternoon: Implement remaining controllers (5 violations)
- Evening: Complete test coverage

**Thursday (Oct 22):**
- Morning: Code review feedback integration
- Afternoon: Final testing and validation
- Evening: Submit PR for review

**Friday (Oct 23):**
- Morning: Address review comments
- Afternoon: Final approval and merge
- Evening: Deploy to staging, monitor metrics

### Rollback Plan

**Rollback Triggers:**
- Memory usage increases >3%
- API error rate increases >2%
- Production incident attributed to batch
- Critical bug discovered

**Rollback Procedure:**
1. Revert PR merge commit (git revert)
2. Deploy rollback to staging
3. Validate rollback fixes issue
4. Deploy rollback to production
5. Post-mortem analysis
6. Fix root cause before retry

**Rollback SLA:** < 30 minutes detection to production rollback

---

## Batch B1-2: Request Parsers (Week 2)

### Objective
Eliminate String.to_atom violations in request parsing layers to prevent memory exhaustion via crafted HTTP requests.

### Target Modules

| # | Module | Path | Violations | Priority | Notes |
|---|--------|------|------------|----------|-------|
| 1 | `PrismaticWeb.Components.AppsComponents` | apps/prismatic_web/lib/components | 2 | CRITICAL | LiveView components |
| 2 | `PrismaticWeb.Components.DataTables` | apps/prismatic_web/lib/components | 2 | HIGH | Table rendering |
| 3 | `PrismaticMCP.Context` | apps/prismatic_mcp/lib | 2 | CRITICAL | MCP request parsing |
| 4 | `Prismatic.Analytics` | apps/prismatic/lib | 2 | HIGH | Event tracking |
| 5 | `PrismaticCore.Auth.JWT` | apps/prismatic_core/lib | 2 | CRITICAL | Token claims parsing |
| 6 | `PrismaticWeb.Services.EnterpriseDataService` | apps/prismatic_web/lib/services | 1 | HIGH | Data ingestion |
| 7 | `PrismaticWeb.Contexts.OSINTPersistent` | apps/prismatic_web/lib/contexts | 2 | MEDIUM | OSINT data parsing |
| 8 | `PrismaticWeb.Ops` | apps/prismatic_web/lib | 1 | MEDIUM | Operations framework |
| 9 | `PrismaticWeb.Kernel.BlackboardProvider` | apps/prismatic_web/lib/kernel | 1 | MEDIUM | Blackboard integration |
| 10 | `PrismaticCore.ArcherSupreme.CliBridge` | apps/prismatic_core/lib | 1 | LOW | CLI interface |

**Total:** 10 files, 22 violations (includes some overflow from B1-1 scope adjustment)

### Implementation Strategy

**Pattern Analysis:**
Violations primarily in JSON/parameter parsing and dynamic struct field access.

**Recommended Approach:**
```elixir
# BEFORE (Unsafe)
defmodule RequestParser do
  def parse_fields(params) do
    Enum.into(params, %{}, fn {key, val} ->
      {String.to_atom(key), val}  # Memory leak!
    end)
  end
end

# AFTER (Safe)
defmodule RequestParser do
  @allowed_fields ~w(name email created_at updated_at)a

  def parse_fields(params) do
    params
    |> Enum.filter(fn {key, _val} -> key in ["name", "email", "created_at", "updated_at"] end)
    |> Enum.into(%{}, fn {key, val} ->
      {String.to_existing_atom(key), val}
    end)
  end
end
```

### Risk Assessment

**Technical Risks:**
- **JWT Parsing Changes:** HIGH (security-critical, needs thorough testing)
- **MCP Protocol Compatibility:** MEDIUM (coordinated change with MCP spec)
- **Component Rendering:** LOW (mostly internal)

**Mitigation:**
- Security review for JWT changes
- MCP protocol compatibility tests
- Extensive integration testing

### Success Criteria

Same as B1-1, plus:
- ✅ Security review approved for JWT changes
- ✅ MCP compatibility tests pass
- ✅ No breaking changes to public APIs

### Timeline

**Week 2 (Oct 26-30):**
- Mon: Planning and architecture review
- Tue-Wed: Implementation of critical modules (JWT, MCP, Analytics)
- Thu: Implementation of remaining modules
- Fri: Testing, review, and merge

---

## Batch B1-3: Auth/Security (Week 3)

### Objective
Eliminate String.to_atom violations in authentication and security modules to prevent privilege escalation attacks.

### Target Modules

| # | Module | Path | Violations | Priority | Notes |
|---|--------|------|------------|----------|-------|
| 1 | `PrismaticCore.Support.AtomValidator` | apps/prismatic_core/lib/support | 2 | CRITICAL | Core validation logic |
| 2 | `PrismaticWeb.Live.ValidationOrchestrator` | apps/prismatic_web/lib/live | 2 | HIGH | Validation UI |
| 3 | `PrismaticWeb.Live.KernelAgentsLive` | apps/prismatic_web/lib/live | 2 | HIGH | Agent management |
| 4 | `PrismaticWeb.Live.KernelBlackboardLive` | apps/prismatic_web/lib/live | 1 | MEDIUM | Blackboard UI |
| 5 | `PrismaticWeb.Live.KernelSettingsLive` | apps/prismatic_web/lib/live | 1 | MEDIUM | Settings UI |
| 6 | `PrismaticWeb.Live.KernelLLMLive` | apps/prismatic_web/lib/live | 3 | HIGH | LLM configuration |
| 7 | `PrismaticWeb.Live.KernelADRLive` | apps/prismatic_web/lib/live | 1 | LOW | ADR viewer |
| 8 | `PrismaticWeb.Live.IDELive` | apps/prismatic_web/lib/live | 1 | MEDIUM | IDE interface |
| 9 | `PrismaticWeb.Live.PromptManagerLive` | apps/prismatic_web/lib/live | 2 | MEDIUM | Prompt management |

**Total:** 9 files, 18 violations (adjusted based on actual counts)

### Implementation Strategy

**Pattern Analysis:**
Violations in LiveView parameter handling and dynamic form field processing.

**Recommended Approach:**
LiveView-specific whitelist pattern:
```elixir
# BEFORE (Unsafe)
def handle_event("update_field", %{"field" => field_name, "value" => value}, socket) do
  field = String.to_atom(field_name)
  {:noreply, assign(socket, field, value)}
end

# AFTER (Safe)
@allowed_fields ~w(name email role status)a

def handle_event("update_field", %{"field" => field_name, "value" => value}, socket)
    when field_name in ["name", "email", "role", "status"] do
  field = String.to_existing_atom(field_name)
  {:noreply, assign(socket, field, value)}
end

def handle_event("update_field", _params, socket) do
  {:noreply, put_flash(socket, :error, "Invalid field name")}
end
```

### Risk Assessment

**Technical Risks:**
- **LiveView State Management:** MEDIUM (ensure proper state handling)
- **AtomValidator Module:** HIGH (core infrastructure, needs careful testing)
- **UI Functionality:** LOW (mostly presentation layer)

**Mitigation:**
- Comprehensive LiveView integration tests
- Manual UI testing for all affected pages
- AtomValidator backward compatibility tests

### Success Criteria

Same as B1-1/B1-2, plus:
- ✅ All LiveView pages tested manually
- ✅ AtomValidator backward compatibility confirmed
- ✅ UI/UX unchanged for users

### Timeline

**Week 3 (Nov 2-6):**
- Mon: Architecture review for AtomValidator changes
- Tue-Wed: Implementation of core modules
- Thu: Implementation of LiveView modules
- Fri: UI testing, review, and merge

---

## Cross-Batch Considerations

### Dependency Management

**Sequential Dependencies:**
- B1-1 must complete before B1-2 (some shared utilities)
- B1-2 AtomValidator work informs B1-3 implementation
- No blocking dependencies otherwise

**Parallel Opportunities:**
- B1-1 and B1-2 can be developed in parallel by different engineers
- Test infrastructure can be shared across batches

### Resource Allocation

**Recommended Staffing:**
- **Lead Engineer:** 1 person (owns overall quality, coordinates batches)
- **Implementation Engineers:** 2 people (can work on batches in parallel)
- **QA Engineer:** 1 person (testing and validation)
- **Code Reviewers:** 2+ people (distributed across team)

**Time Commitment:**
- Lead Engineer: 40-50% allocation
- Implementation Engineers: 80-100% allocation
- QA Engineer: 30-40% allocation

### Communication Plan

**Daily Standups:**
- Progress update on current batch
- Blockers and risks discussion
- Resource needs and adjustments

**Weekly Batch Retrospective:**
- What went well
- What could be improved
- Lessons for next batch

**Stakeholder Updates:**
- Monday morning email to engineering team
- Friday EOD progress report
- Immediate notification of any rollbacks

---

## Risk Mitigation Summary

### Top 3 Risks Across Batches

**1. JWT Security Changes (B1-2)**
- **Likelihood:** LOW
- **Impact:** CRITICAL
- **Mitigation:**
  - Dedicated security review
  - Extensive test coverage
  - Gradual rollout with monitoring

**2. AtomValidator Breaking Changes (B1-3)**
- **Likelihood:** MEDIUM
- **Impact:** HIGH
- **Mitigation:**
  - Backward compatibility tests
  - Extensive integration testing
  - Communication to dependent teams

**3. Accumulated Performance Impact**
- **Likelihood:** LOW
- **Impact:** MEDIUM
- **Mitigation:**
  - Performance baseline tracking
  - Continuous monitoring
  - Ready rollback procedures

---

## Metrics and Monitoring

### Key Performance Indicators (per batch)

**Quality Metrics:**
- Violation count reduction
- Quality gate score improvement
- Test coverage increase

**Performance Metrics:**
- API response time (P50, P95, P99)
- Memory usage (average, peak)
- Test suite duration

**Process Metrics:**
- Batch completion time
- Review cycle time
- Rollback frequency

### Monitoring Dashboard

**Real-Time Monitoring:** `http://localhost:4000/admin/hygiene-rollout`

**Alerts:**
- Quality gate failure → Slack #prismatic-hygiene-rollout
- Performance degradation >5% → PagerDuty
- Production incident → Immediate escalation

---

## Success Criteria Summary

### Batch Completion Criteria

Each batch is considered complete when:
1. ✅ All target violations resolved
2. ✅ All quality gates pass (compilation, Credo, static analysis)
3. ✅ PR merged to main branch
4. ✅ Deployed to staging successfully
5. ✅ Performance metrics within acceptable range
6. ✅ Post-deployment monitoring shows no issues (24h)
7. ✅ Retrospective completed and lessons documented

### 3-Batch Milestone Criteria

After completing B1-1, B1-2, and B1-3:
- ✅ 55 violations resolved (20% of total)
- ✅ Quality gate score improved by 5+ points
- ✅ Zero rollbacks (stretch goal)
- ✅ Team confidence high for remaining batches
- ✅ Process refinements identified and implemented

---

## Next Steps After B1-3

**Planning for B1-4 and B1-5:**
- Review lessons learned from first 3 batches
- Adjust batch size and timeline if needed
- Refine testing and review process
- Plan for Tier 2 (timing violations) transition

**Continuous Improvement:**
- Update BATCH_TEMPLATE.md with lessons learned
- Enhance quality gates based on findings
- Improve automation where possible
- Share knowledge across team

---

## Appendix A: File Inventory

### Complete File List for B1-1 through B1-3

```
# Batch B1-1 (8 files)
apps/prismatic_web/lib/prismatic_web/controllers/societies_api_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/chart_data_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/eu_osint_provider_api_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/observability_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/osint_api_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/mirror_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/auth_controller.ex
apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex

# Batch B1-2 (10 files)
apps/prismatic_web/lib/prismatic_web/components/apps_components.ex
apps/prismatic_web/lib/prismatic_web/components/data_tables.ex
apps/prismatic_mcp/lib/prismatic/mcp/context.ex
apps/prismatic/lib/prismatic/analytics.ex
apps/prismatic_core/lib/prismatic_core/auth/jwt.ex
apps/prismatic_web/lib/prismatic_web/services/enterprise_data_service.ex
apps/prismatic_web/lib/prismatic_web/contexts/osint_persistent.ex
apps/prismatic_web/lib/prismatic_web/ops.ex
apps/prismatic_web/lib/prismatic_web/kernel/blackboard_provider.ex
apps/prismatic_core/lib/prismatic_core/archer_supreme/cli_bridge.ex

# Batch B1-3 (9 files)
apps/prismatic_core/lib/support/atom_validator.ex
apps/prismatic_web/lib/prismatic_web/live/validation/validation_orchestrator_live.ex
apps/prismatic_web/lib/prismatic_web/live/kernel_agents_live.ex
apps/prismatic_web/lib/prismatic_web/live/kernel_blackboard_live.ex
apps/prismatic_web/lib/prismatic_web/live/kernel_settings_live.ex
apps/prismatic_web/lib/prismatic_web/live/kernel_llm_live.ex
apps/prismatic_web/lib/prismatic_web/live/kernel_adr_live.ex
apps/prismatic_web/lib/prismatic_web/live/ide_live.ex
apps/prismatic_web/lib/prismatic_web/live/prompt_manager_live.ex
```

---

## Appendix B: Testing Checklist Template

**Per-Module Testing Checklist:**

- [ ] Unit tests for all public functions
- [ ] Test valid inputs with expected outputs
- [ ] Test invalid inputs with error handling
- [ ] Test edge cases (nil, empty, very long)
- [ ] Test concurrent access if applicable
- [ ] Integration tests with dependent modules
- [ ] Performance benchmarks (before/after)
- [ ] Manual testing of user-facing features
- [ ] Security review for auth/API modules
- [ ] Documentation updated (if needed)

---

**Document Status:** ACTIVE
**Review Frequency:** Weekly (updated after each batch completion)
**Next Review:** 2025-10-26 (after B1-1 completion)
**Version:** 1.0.0
