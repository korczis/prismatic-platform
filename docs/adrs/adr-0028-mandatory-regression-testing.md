# ADR-0028: Mandatory Regression Testing for Bug Fixes

**Status**: Accepted
**Date**: 2024-12-19
**Deciders**: Engineering Team
**Tags**: testing, quality-assurance, bug-prevention, development-workflow
**Impact Level**: High
**Affects**: Bug fix workflow, testing strategy, code review process

## Summary

This ADR establishes the mandatory requirement that every bug fix MUST include comprehensive regression tests that prevent the same failure from reoccurring. No bug fix shall be committed without accompanying tests that cover the exact failure scenario and validate the fix.

## Context

### Current Challenges

1. **Recurring Bugs**: Same issues reappear after fixes due to lack of regression coverage
2. **Incomplete Test Coverage**: Bug fixes often lack comprehensive test validation
3. **Silent Regressions**: Changes break previously working functionality without detection
4. **Technical Debt**: Accumulation of untested bug fixes creates maintenance burden
5. **Customer Impact**: Production failures from recurring issues damage user experience

### Requirements

- **Zero Tolerance Policy**: MUST NOT merge bug fixes without regression tests
- **Comprehensive Coverage**: Tests MUST cover the exact failure scenario
- **Prevention Focus**: Tests MUST prevent recurrence of the specific bug
- **Documentation**: Test descriptions MUST explain what broke and how test prevents it

## Decision

### 1. Mandatory Regression Test Requirement

**For every bug fix, developers MUST:**
- Create regression test(s) that reproduce the original failure
- Verify tests fail without the fix (red)
- Verify tests pass with the fix (green)
- Ensure tests prevent future regressions

**Example Test Structure:**
```elixir
defmodule MyAppWeb.UserLiveTest do
  use MyAppWeb.ConnCase
  
  describe "user profile update regression tests" do
    test "prevents empty email validation bypass (bug #1234)" do
      # This test prevents regression of bug #1234 where empty emails
      # were accepted when updating user profiles through the live view
      # Original failure: LiveView form validation was bypassed for empty strings
      
      user = user_fixture(%{email: "original@example.com"})
      
      # Reproduce the original failure scenario
      {:ok, view, _html} = live(conn, ~p"/users/profile")
      
      # Attempt the problematic operation that originally failed
      result = view
               |> form("#user-form", user: %{email: ""})
               |> render_submit()
      
      # Verify the bug is prevented
      assert_patch(view, ~p"/users/profile")
      assert render(view) =~ "Email can&#39;t be blank"
      
      # Verify user email was not changed
      refute Accounts.get_user!(user.id).email == ""
      assert Accounts.get_user!(user.id).email == "original@example.com"
    end
  end
end
```

### 2. Test Coverage Requirements

**Regression tests MUST cover:**
- **Exact Failure Scenario**: Reproduce the original bug conditions
- **Edge Cases**: Related scenarios that could trigger similar failures
- **Integration Points**: System boundaries where the bug occurred
- **Data Integrity**: Verify no corruption or inconsistent state

**Test Types Required:**
- **Unit Tests**: For isolated component failures
- **Integration Tests**: For multi-component interaction bugs
- **LiveView Tests**: For UI/UX regression prevention
- **End-to-End Tests**: For complex workflow failures

### 3. Test Documentation Standards

**Each regression test MUST include:**
```elixir
test "descriptive test name (bug reference)" do
  # REGRESSION TEST: Brief description of original bug
  # Original failure: Detailed explanation of what broke
  # Prevention: How this test prevents recurrence
  
  # Test implementation
end
```

**Documentation Requirements:**
- Reference to original bug report or issue
- Clear description of the failure scenario
- Explanation of how the test prevents recurrence
- Any special setup or teardown requirements

### 4. Test Placement Strategy

**Regression tests MUST be placed in:**
- **Same test module** as existing tests for the fixed component
- **New test module** if no tests exist (create comprehensive coverage)
- **Dedicated regression test suite** for complex cross-system bugs

**File Organization:**
```
test/
├── my_app_web/
│   ├── live/
│   │   ├── user_live_test.exs          # Existing tests + regressions
│   │   └── regression/                 # Complex regression suites
│   │       └── user_profile_bug_1234_test.exs
│   └── controllers/
└── my_app/
    └── accounts/
        └── accounts_test.exs           # Business logic regressions
```

## Consequences

### Positive

1. **Bug Prevention**: Systematic prevention of recurring issues
2. **Code Quality**: Higher confidence in bug fixes and refactoring
3. **Regression Safety**: Safe evolution of codebase without breaking existing functionality
4. **Documentation**: Living documentation of historical issues and solutions
5. **Customer Trust**: Reduced production failures improve user experience

### Negative

1. **Development Time**: Additional time required for comprehensive test writing
2. **Test Maintenance**: Regression test suites require ongoing maintenance
3. **Complexity**: Some bugs may be difficult to reproduce in automated tests
4. **Learning Curve**: Developers need training in effective regression test design

### Neutral

1. **Test Suite Growth**: Larger test suites with longer execution times
2. **Code Coverage**: Higher coverage metrics but focused on specific failure scenarios

## Implementation

### Phase 1: Policy Establishment (Immediate)

**Update development workflow:**
- Add regression test requirement to bug fix checklist
- Update code review template to verify regression test presence
- Document regression test writing guidelines

**Template for bug fix PRs:**
```markdown
## Bug Fix Checklist
- [ ] Regression test reproduces original failure (red)
- [ ] Regression test passes with fix (green)
- [ ] Test prevents future occurrences
- [ ] Test documentation explains bug and prevention
- [ ] Test placed in appropriate module/suite
```

### Phase 2: Developer Training (Week 1)

**Training materials:**
- Regression test writing workshop
- Examples of effective regression tests
- Tools and techniques for bug reproduction
- Integration with existing test frameworks

### Phase 3: Enforcement (Week 2)

**Enforcement mechanisms:**
- Code review guidelines updated
- CI pipeline requires test coverage for changed files
- Pre-commit hooks validate test presence for bug fixes
- Team lead approval required for regression test exemptions

### Phase 4: Monitoring (Ongoing)

**Tracking metrics:**
- Bug recurrence rate (target: 0%)
- Regression test coverage for bug fixes (target: 100%)
- Time to write regression tests (optimize workflow)
- Test suite execution time (manage growth)

## Compliance Requirements

### For All Bug Fixes

**MUST:**
- Include regression test that reproduces original failure
- Verify test fails without fix (red phase)
- Verify test passes with fix (green phase)
- Document test purpose and bug prevention strategy
- Place test in appropriate test module

**MUST NOT:**
- Merge bug fixes without regression tests
- Skip regression tests for "simple" or "obvious" fixes
- Write tests that don't actually prevent the specific bug
- Create tests that always pass (false positives)

### For Code Reviews

**Reviewers MUST verify:**
- Regression test exists and covers the bug scenario
- Test actually fails when bug is reintroduced
- Test documentation explains the original failure
- Test is comprehensive enough to prevent similar issues

### For CI/CD Pipeline

**Automated validation MUST:**
- Run all regression tests on every commit
- Fail builds when regression tests fail
- Track regression test coverage metrics
- Report on test execution time trends

## Exemption Process

### Rare Exemption Criteria

**Exemptions may be granted ONLY for:**
- Bugs in external dependencies (not our code)
- Issues requiring manual testing only (e.g., hardware-specific)
- Critical production hotfixes (must add tests in follow-up)
- Deprecated code scheduled for removal (with timeline)

**Exemption Requirements:**
- Team lead approval with written justification
- Alternative validation strategy documented
- Follow-up task created for test implementation
- Risk assessment and mitigation plan

## Monitoring and Verification

### Success Metrics

1. **Bug Recurrence Rate**: Target 0% for bugs with regression tests
2. **Regression Test Coverage**: Target 100% for all bug fixes
3. **Test Suite Health**: Regression tests maintain < 1% flaky test rate
4. **Developer Adoption**: 100% compliance within 30 days

### Quality Indicators

- All bug fixes include comprehensive regression tests
- Test documentation clearly explains failure scenarios
- Regression tests actually prevent the specific bugs
- Test suite execution remains manageable

## Examples

### Unit Test Regression Example
```elixir
test "prevents date parsing nil crash (bug #5678)" do
  # REGRESSION TEST: Date parser crashed on nil input
  # Original failure: DateParser.parse(nil) raised ArgumentError
  # Prevention: Validates nil handling returns error tuple
  
  assert {:error, :invalid_date} = DateParser.parse(nil)
  assert {:error, :invalid_date} = DateParser.parse("")
end
```

### LiveView Integration Regression Example
```elixir
test "prevents modal close state corruption (bug #9012)" do
  # REGRESSION TEST: Modal state persisted after navigation
  # Original failure: LiveView modal remained open on page change
  # Prevention: Validates modal state reset on navigation
  
  {:ok, view, _html} = live(conn, ~p"/users")
  
  # Open modal
  view |> element("#open-modal") |> render_click()
  assert has_element?(view, "#user-modal")
  
  # Navigate away and back
  {:ok, view, _html} = live(conn, ~p"/dashboard")
  {:ok, view, _html} = live(conn, ~p"/users")
  
  # Verify modal is closed
  refute has_element?(view, "#user-modal")
end
```

## References

- [Phoenix Testing Guide](https://hexdocs.pm/phoenix/testing.html)
- [ExUnit Documentation](https://hexdocs.pm/ex_unit/ExUnit.html)
- [ADR-0007: Strict Compilation and CI Consistency](adr-0007-strict-compilation-and-ci-consistency.md)
- [Testing Best Practices](../../docs/testing-guide.md)

## Commands Reference

### Run Regression Tests
```bash
# Run all tests
mix test

# Run specific regression test
mix test test/my_app_web/live/user_live_test.exs:42

# Run with coverage
mix test --cover
```

### Generate Test Coverage Report
```bash
mix coveralls.html
open cover/excoveralls.html
```

---

**Implementation Status**: ✅ **ACTIVE**
**Compliance Level**: **MANDATORY**
**Last Updated**: 2024-12-19
**Next Review**: 2025-03-19

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
