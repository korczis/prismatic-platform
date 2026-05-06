
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/route_test`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /route-test - Comprehensive Route Testing Command

## Command Specification

```yaml
command-spec:
  name: "route_test"
  agent: "route_testing_specialist"
  domain: "quality_assurance"
  classification: "SPECIALIST"
  authority_level: "SPECIALIST"
  created: "2025-11-27"
  last_updated: "2025-11-27"
  status: "ACTIVE"
  mycelial_propagation: true

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Revolutionary command providing comprehensive route testing using Playwright automation for Phoenix LiveView applications. Validates route functionality, performance, authentication flows, and generates detailed analytics across all application domains.

## Command Syntax

```bash
# Comprehensive Route Testing
/route-test [--scope <targets>] [--auth <user-type>] [--performance] [--export]

# Quick Validation
/route-test --quick [--routes <route-list>]

# Domain-Specific Testing
/route-test --domain <domain> [--integration-testing] [--load-testing]

# Performance Analysis
/route-test --performance [--baseline] [--comparison] [--optimization]

# Security Testing
/route-test --security [--auth-flows] [--csrf-validation] [--rbac]

# CI/CD Integration
/route-test --ci-cd [--quality-gates] [--regression-check] [--automated-fix]
```

## Parameters

### Core Parameters
- `--scope <targets>` - Route testing scope
  - `public` - Public routes only
  - `authenticated` - Protected routes requiring login
  - `admin` - Administrative routes
  - `api` - REST API endpoints
  - `all` - Complete route coverage (default)

- `--auth <user-type>` - Authentication user type
  - `admin` - admin@prismatic.local / AdminPassword123!
  - `investigator` - investigator@prismatic.com / Investigator123!
  - `multi` - Test multiple user types
  - `none` - Skip authentication (public routes only)

### Testing Mode Parameters
- `--quick` - Fast validation of critical routes
- `--comprehensive` - Full route coverage with detailed analysis
- `--performance` - Focus on performance testing and optimization
- `--security` - Security-focused testing (auth, CSRF, RBAC)
- `--regression` - Compare against baseline performance

### Domain Parameters
- `--domain <domain>` - Test specific application domain
  - `osint` - OSINT intelligence routes
  - `enterprise` - Enterprise intelligence routes
  - `kernel` - Kernel management routes
  - `agents` - Agent management routes
  - `societies` - Agent society routes
  - `operations` - Operations center routes
  - `analytics` - Analytics and BI routes
  - `investigations` - Investigation platform routes

### Output Parameters
- `--export <format>` - Export results format
  - `json` - Structured JSON output
  - `csv` - CSV format for analysis
  - `report` - Comprehensive markdown report
  - `dashboard` - Real-time dashboard integration

- `--baseline` - Set or update performance baselines
- `--comparison` - Compare against previous test results
- `--optimization` - Generate optimization recommendations

### Integration Parameters
- `--ci-cd` - CI/CD pipeline integration mode
- `--quality-gates` - Enforce quality gate validation
- `--automated-fix` - Attempt automated issue resolution
- `--monitoring` - Integration with monitoring systems

## Usage Examples

### Comprehensive Testing
```bash
# Full application route testing
/route-test --scope all --auth multi --performance --export report

# Expected Output:
# ✅ 387/400 routes tested successfully (96.8% success rate)
# ⚡ Average load time: 3.2s (within 5s target)
# 🔐 Authentication flows validated for 2 user types
# 📊 Comprehensive report: /tmp/route_test_20251127.md
```

### Domain-Specific Testing
```bash
# OSINT platform validation
/route-test --domain osint --auth investigator --integration-testing

# Expected Output:
# 🔍 OSINT Routes: 67/67 functional (100% success)
# 🔐 Investigator authentication: ✅ Working
# 🔗 Cross-domain integration: ✅ Validated
# ⚡ Average performance: 2.8s per route
```

### Performance Analysis
```bash
# Performance baseline establishment
/route-test --performance --baseline --domain enterprise --auth admin

# Expected Output:
# 📈 Performance Baseline Set:
#   - Enterprise routes: 4.1s average
#   - Financial analytics: 6.2s average
#   - Revenue dashboards: 5.8s average
# 🎯 Optimization opportunities: 12 routes identified
# 📊 Baseline saved: .performance/enterprise_baseline.json
```

### Security Validation
```bash
# Comprehensive security testing
/route-test --security --auth-flows --csrf-validation --rbac

# Expected Output:
# 🔒 Authentication Security: ✅ VALIDATED
#   - Multi-user flows: Working correctly
#   - Session management: Secure
#   - Password validation: Strong
# 🛡️ CSRF Protection: ✅ ACTIVE on all protected routes
# 👑 RBAC Authorization: ✅ ENFORCED
#   - Admin routes: Properly protected
#   - User isolation: Verified
```

### Quick Validation
```bash
# Fast critical route check
/route-test --quick --routes "/,/login,/dashboard,/health"

# Expected Output:
# ⚡ Quick Route Validation (4 routes in 15 seconds):
# ✅ / - Investigation Dashboard (2.1s)
# ✅ /login - Authentication Portal (3.4s)
# ✅ /dashboard - Main Dashboard (4.7s)
# ❌ /health - Service Unavailable (503)
# 📊 Success Rate: 75% (3/4 routes functional)
```

### CI/CD Integration
```bash
# Automated pipeline testing
/route-test --ci-cd --quality-gates --regression-check --automated-fix

# Expected Output:
# 🤖 CI/CD Pipeline Integration Active
# ✅ Quality Gates: 15/15 passed
# 📊 Regression Check: No degradation detected
# 🔧 Automated Fix: Applied 2 minor optimizations
# 🚀 Deployment: APPROVED for production
```

## Implementation Architecture

### Playwright Integration
```python
class RouteTestingFramework:
    async def execute_comprehensive_test(self, params):
        """Execute comprehensive route testing"""

        # Initialize browser automation
        browser = await self.setup_playwright_browser()

        # Route discovery and categorization
        routes = await self.discover_routes(scope=params.scope)

        # Authentication handling
        if params.auth != 'none':
            await self.authenticate_user(params.auth)

        # Execute testing across categories
        results = await self.test_route_categories(routes)

        # Performance analysis
        if params.performance:
            await self.analyze_performance(results)

        # Security validation
        if params.security:
            await self.validate_security(results)

        # Generate reports
        return await self.generate_reports(results, params.export)
```

### Quality Gate Integration
```elixir
defmodule RouteTestingGates do
  def validate_route_quality(test_results) do
    gates = [
      %{name: :route_coverage, threshold: 0.95, actual: test_results.success_rate},
      %{name: :performance, threshold: 5000, actual: test_results.avg_load_time},
      %{name: :security, threshold: 1.0, actual: test_results.security_score},
      %{name: :authentication, threshold: 1.0, actual: test_results.auth_success}
    ]

    Enum.all?(gates, &gate_passed?/1)
  end
end
```

### Mycelial Propagation
```elixir
defmodule RouteTestingPropagation do
  def propagate_testing_patterns(source_domain, target_domains) do
    pattern = extract_successful_patterns(source_domain)

    Enum.map(target_domains, fn domain ->
      adapt_pattern_for_domain(pattern, domain)
      |> validate_adaptation()
      |> deploy_if_successful()
    end)
  end
end
```

## Success Metrics

### Route Coverage Excellence
- ✅ **Complete Discovery**: 100% route mapping and categorization
- ✅ **High Success Rate**: >95% route functionality validation
- ✅ **Authentication Validation**: All protected routes properly secured
- ✅ **Performance Standards**: <5s average load time achievement

### Automation Quality
- ✅ **Reliability**: >99% test execution success rate
- ✅ **Speed**: Complete testing in <10 minutes
- ✅ **Accuracy**: <2% false positive/negative rate
- ✅ **Maintainability**: Scripts survive platform evolution

### Integration Excellence
- ✅ **CI/CD Integration**: Seamless pipeline integration
- ✅ **Quality Gates**: 100% gate compliance
- ✅ **Monitoring**: Real-time dashboard integration
- ✅ **Regression Prevention**: Zero production route failures

## Agent Coordination

### Primary Agent
**route_testing_specialist** - Comprehensive route testing execution

### Supporting Agents
- **quality-gate-sentinel** - Quality enforcement and validation
- **performance-analyst** - Performance optimization recommendations
- **web-interface-guardian** - UI flow validation and improvement
- **security-audit-specialist** - Security vulnerability assessment

### Coordination Protocol
```elixir
# Multi-agent route testing coordination
Blackboard.coordinate(%{
  topic: "route_testing:comprehensive",
  lead_agent: "route_testing_specialist",
  supporting_agents: [
    "quality-gate-sentinel",
    "performance-analyst",
    "web-interface-guardian",
    "security-audit-specialist"
  ],
  workflow: "parallel_testing_with_consolidation",
  success_criteria: %{
    coverage: 0.95,
    performance: 5000, # ms
    security: 1.0,
    quality: 0.98
  }
})
```

## Advanced Features

### Genetic Route Optimization
- **Performance Genetics**: Evolve routing patterns for optimal speed
- **Security Genetics**: Optimize authentication flows for security
- **UX Genetics**: Enhance user experience through route optimization
- **Scalability Genetics**: Improve architecture for high load scenarios

### Predictive Analytics
- **Performance Forecasting**: Predict route performance degradation
- **Usage Analysis**: Identify high-traffic routes for optimization
- **Security Threat Detection**: Proactive vulnerability identification
- **Capacity Planning**: Route load and scaling recommendations

### Cross-Domain Intelligence
- **Pattern Recognition**: Identify successful patterns across domains
- **Knowledge Transfer**: Share optimization techniques
- **Collective Learning**: Benefit from multi-domain testing experience
- **Innovation Propagation**: Spread testing innovations across platform

## Quality Assurance

### Validation Framework
- **Comprehensive Testing**: All route categories and authentication flows
- **Performance Validation**: Load time and scalability assessment
- **Security Verification**: CSRF, RBAC, and authentication validation
- **Regression Prevention**: Continuous monitoring and baseline comparison

### Evidence Documentation
- **Detailed Reporting**: JSON, CSV, and markdown export capabilities
- **Performance Baselines**: Historical trend analysis and optimization tracking
- **Security Audit Trail**: Complete security testing documentation
- **Compliance Verification**: Regulatory and quality standard compliance

---

**Classification**: SPECIALIST | **Domain**: Quality Assurance | **Agent**: route_testing_specialist
**Created**: 2025-11-27 | **Mycelial Distribution**: APPROVED | **Production Ready**: TRUE

*Revolutionary command providing comprehensive route testing through Playwright automation with Phoenix LiveView integration, multi-user authentication, and production-grade quality assurance.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
