# Bug Fix Route Analysis Template

> **Specialized Template**: Route-driven bug investigation and remediation
> **Parent Template**: route-align.prompt.md
> **Focus**: Error diagnosis, root cause analysis, fix implementation

## Bug Fix Context

You are investigating and fixing a bug in route: `{{route}}`

**Bug Details**:
- **Description**: {{bug_description}}
- **Error symptoms**: {{error_symptoms}}
- **Reproduction steps**: {{reproduction_steps | default: "provide if available"}}
- **Environment**: {{environment | default: "development"}}
- **Severity**: {{severity | default: "medium"}}

**Investigation Scope**:
- **Error logs**: {{error_logs | default: "check application logs"}}
- **User impact**: {{user_impact | default: "assess from symptoms"}}
- **Frequency**: {{frequency | default: "unknown"}}

## Enhanced Analysis Framework

### Phase 1: Error Surface Mapping
Map all potential failure points in the route:

1. **Request Processing Chain**
   - Router pipeline execution
   - Plug chain processing
   - Parameter parsing and validation
   - Authentication/authorization checks

2. **Business Logic Execution**
   - Context function calls
   - Database query execution
   - External service dependencies
   - Data transformation logic

3. **Response Generation**
   - Template rendering
   - JSON/XML serialization
   - HTTP header construction
   - Asset serving

### Phase 2: Root Cause Analysis
For each error symptom, investigate:

**Error Pattern Classification**:
- **Runtime errors**: Exception types and stack traces
- **Logic errors**: Incorrect behavior without exceptions  
- **Performance issues**: Timeouts, memory usage, slow queries
- **Integration failures**: External service issues, database problems

**Common Bug Categories**:
- **Input validation**: Missing or incorrect parameter checks
- **State management**: Race conditions, stale data, caching issues
- **Error propagation**: Unhandled exceptions, poor error messaging
- **Resource management**: Memory leaks, connection pools, file handles

### Phase 3: Fix Strategy Development
Based on root cause analysis:

1. **Immediate Stabilization**
   - Error handling improvements
   - Input validation hardening
   - Fallback mechanisms
   - Circuit breaker patterns

2. **Core Issue Resolution**
   - Logic corrections
   - Algorithm improvements
   - Data structure optimizations
   - Integration reliability enhancements

3. **Prevention Measures**
   - Additional test coverage
   - Monitoring and alerting
   - Documentation updates
   - Code review checklist items

### Phase 4: Regression Prevention
Implement comprehensive safeguards:

**Test Requirements**:
- Unit tests for edge cases
- Integration tests for error scenarios
- Property-based tests for input validation
- E2E tests for user journey protection

**Monitoring Enhancements**:
- Error tracking and alerting
- Performance metric monitoring
- Business logic validation
- User experience tracking

## Implementation Safety Protocol

### Pre-Fix Validation
1. **Reproduce the bug** in development environment
2. **Document current behavior** with screenshots/logs
3. **Identify affected code paths** and dependencies
4. **Assess blast radius** of potential fixes

### Fix Implementation
1. **Minimal viable fix** addressing root cause
2. **Comprehensive test coverage** for the bug scenario
3. **Error handling improvements** for related scenarios
4. **Documentation updates** if behavior changes

### Post-Fix Validation
1. **Verify bug resolution** in development
2. **Run full regression test suite**
3. **Performance impact assessment**
4. **Deploy to staging environment**
5. **Monitor for 24-48 hours** before production

## Bug Fix Quality Gates

### Code Quality Requirements
- All new code follows ZERO pillar (explicit error handling)
- NMND compliance (no placeholder implementations)
- PERF pillar validation (no performance regressions)
- SEAL pillar compliance (security considerations addressed)

### Test Coverage Requirements
- Bug reproduction test (must fail before fix)
- Edge case coverage for related scenarios
- Integration test updates if applicable
- E2E test coverage for critical user paths

### Documentation Requirements
- Bug fix explanation in commit message
- CHANGELOG.md entry for user-facing changes
- Code comments explaining non-obvious fixes
- Runbook updates for operational issues

## Template Variables

```yaml
# Bug context
bug_description: "REQUIRED - clear description of the issue"
error_symptoms: "REQUIRED - what users/systems observe"
reproduction_steps: "optional - how to reproduce the bug"
environment: "development" # development | staging | production
severity: "medium" # low | medium | high | critical

# Error details
error_logs: "check application logs"
stack_trace: "provide if available"
user_impact: "assess from symptoms"
frequency: "unknown" # rare | occasional | frequent | constant

# Investigation scope
investigation_depth: "deep" # surface | moderate | deep
fix_urgency: "normal" # low | normal | high | emergency
regression_risk: "medium" # low | medium | high

# Quality requirements
test_requirement: "comprehensive" # basic | standard | comprehensive
monitoring_requirement: "enhanced" # none | basic | enhanced
documentation_requirement: "detailed" # minimal | standard | detailed
```

## Success Criteria

### Bug Resolution
- ✅ Original bug no longer reproduces
- ✅ Related edge cases handled correctly
- ✅ Error messages are clear and actionable
- ✅ Performance impact is minimal or positive

### Quality Assurance
- ✅ All tests pass including new regression tests
- ✅ Code review approval with focus on bug fix
- ✅ Security review if applicable
- ✅ Documentation updated appropriately

### Operational Excellence
- ✅ Monitoring in place to detect similar issues
- ✅ Alerting configured for critical error conditions
- ✅ Rollback plan documented and tested
- ✅ Post-deployment validation completed

---

**Template Specialization**: Bug Fix Analysis  
**Quality Level**: Production-ready with regression prevention  
**Compliance**: ZERO, NMND, PERF, SEAL, DOCS pillars