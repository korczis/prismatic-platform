[38;2;248;248;242m# Quick Start: Agent System Testing[0m

[38;2;248;248;242m## Overview[0m

[38;2;248;248;242mThis guide helps you quickly implement the comprehensive testing strategy for the
Prismatic Platform agent system.[0m

[38;2;248;248;242m## Priority Implementation Order[0m

[38;2;248;248;242m### Phase 1: Foundation (Week 1)[0m [38;2;248;248;242m**Goal**: 40% coverage,
basic test infrastructure[0m

[38;2;248;248;242m1. **Test Infrastructure**[0m [38;2;248;248;242m - Set up test factories
(`test/support/factories/agent_factory.ex`)[0m [38;2;248;248;242m - Create test helpers
(`test/support/agent_test_helpers.ex`)[0m [38;2;248;248;242m - Configure mock agents
(`test/support/mocks/mock_agent.ex`)[0m

[38;2;248;248;242m2. **Core Unit Tests**[0m [38;2;248;248;242m - Agent Registry Context tests (20
tests)[0m [38;2;248;248;242m - LLM Agents Schema tests (25 tests)[0m [38;2;248;248;242m - Basic
validation and CRUD operations[0m

[38;2;248;248;242m**Commands**:[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# Run phase 1
tests[0m [38;2;248;248;242mmix test test/prismatic_web/contexts/agent_registry_test.exs[0m
[38;2;248;248;242mmix test test/prismatic_web/schemas/llm_agents_comprehensive_test.exs[0m
[38;2;248;248;242m# Check coverage[0m [38;2;248;248;242mmix coveralls[0m
[38;2;248;248;242m`[0m

[38;2;248;248;242m### Phase 2: Integration (Week 2)[0m [38;2;248;248;242m**Goal**: 60% coverage,
multi-component testing[0m

[38;2;248;248;242m1. **Integration Tests**[0m [38;2;248;248;242m - Agent coordination workflows
(15 tests)[0m [38;2;248;248;242m - Task routing and distribution (10 tests)[0m
[38;2;248;248;242m - LiveView real-time updates (12 tests)[0m

[38;2;248;248;242m2. **Service Tests**[0m [38;2;248;248;242m - Agent health monitoring (8
tests)[0m [38;2;248;248;242m - Performance metrics collection (6 tests)[0m

[38;2;248;248;242m**Commands**:[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# Run
integration tests[0m [38;2;248;248;242mmix test --only integration[0m [38;2;248;248;242m# Check
coverage[0m [38;2;248;248;242mmix coveralls.html[0m [38;2;248;248;242mopen
cover/excoveralls.html[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m### Phase 3: Advanced Testing (Week 3)[0m [38;2;248;248;242m**Goal**: 80%
coverage, property-based and performance tests[0m

[38;2;248;248;242m1. **Property-Based Tests**[0m [38;2;248;248;242m - Agent registry properties
(5 properties)[0m [38;2;248;248;242m - State machine properties (4 properties)[0m
[38;2;248;248;242m - Consistency invariants (6 properties)[0m

[38;2;248;248;242m2. **Performance Tests**[0m [38;2;248;248;242m - Agent registry benchmarks (8
tests)[0m [38;2;248;248;242m - Coordination performance (5 tests)[0m [38;2;248;248;242m -
Response time validation (10 tests)[0m

[38;2;248;248;242m**Commands**:[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# Run property
tests[0m [38;2;248;248;242mmix test test/prismatic_web/property[0m [38;2;248;248;242m# Run
performance tests[0m [38;2;248;248;242mmix test --only performance[0m [38;2;248;248;242m# Run
benchmarks[0m [38;2;248;248;242mmix run test/prismatic_web/benchmarks/agent_benchmarks.exs[0m
[38;2;248;248;242m`[0m

[38;2;248;248;242m### Phase 4: Production Readiness (Week 4)[0m [38;2;248;248;242m**Goal**: 85%+
coverage, full test automation[0m

[38;2;248;248;242m1. **Load Tests**[0m [38;2;248;248;242m - 100 concurrent agents (3
scenarios)[0m [38;2;248;248;242m - 1000 concurrent agents (2 scenarios)[0m [38;2;248;248;242m -
Stress testing (5 scenarios)[0m

[38;2;248;248;242m2. **Contract Tests**[0m [38;2;248;248;242m - Agent interface contracts (15
tests)[0m [38;2;248;248;242m - API contracts (12 tests)[0m [38;2;248;248;242m - Squad-specific
contracts (8 tests)[0m

[38;2;248;248;242m3. **E2E Tests**[0m [38;2;248;248;242m - Agent monitoring workflow (3
scenarios)[0m [38;2;248;248;242m - Task coordination workflow (2 scenarios)[0m
[38;2;248;248;242m - Performance analysis workflow (2 scenarios)[0m

[38;2;248;248;242m4. **CI/CD Setup**[0m [38;2;248;248;242m - Configure GitHub Actions[0m
[38;2;248;248;242m - Set up coverage reporting[0m [38;2;248;248;242m - Enable automated test
runs[0m

[38;2;248;248;242m**Commands**:[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# Run load
tests[0m [38;2;248;248;242mmix test --only load[0m [38;2;248;248;242m# Run contract tests[0m
[38;2;248;248;242mmix test test/prismatic_web/contracts[0m [38;2;248;248;242m# Run E2E tests[0m
[38;2;248;248;242mmix test test/prismatic_web/e2e[0m [38;2;248;248;242m# Full test suite[0m
[38;2;248;248;242mmix test[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m## Test File Organization[0m

[38;2;248;248;242m`[0m [38;2;248;248;242mtest/[0m [38;2;248;248;242m├── support/[0m
[38;2;248;248;242m│ ├── factories/[0m [38;2;248;248;242m│ │ └── agent_factory.ex[0m
[38;2;248;248;242m│ ├── mocks/[0m [38;2;248;248;242m│ │ └── mock_agent.ex[0m
[38;2;248;248;242m│ └── agent_test_helpers.ex[0m [38;2;248;248;242m├── prismatic_web/[0m
[38;2;248;248;242m│ ├── contexts/[0m [38;2;248;248;242m│ │ └── agent_registry_test.exs[0m
[38;2;248;248;242m│ ├── schemas/[0m [38;2;248;248;242m│ │ └──
llm_agents_comprehensive_test.exs[0m [38;2;248;248;242m│ ├── services/[0m [38;2;248;248;242m│ │
└── agent_health_test.exs[0m [38;2;248;248;242m│ ├── integration/[0m [38;2;248;248;242m│ │ └──
agent_coordination_test.exs[0m [38;2;248;248;242m│ ├── live/[0m [38;2;248;248;242m│ │ └──
agent_management_integration_test.exs[0m [38;2;248;248;242m│ ├── property/[0m
[38;2;248;248;242m│ │ ├── agent_registry_property_test.exs[0m [38;2;248;248;242m│ │ └──
agent_state_machine_property_test.exs[0m [38;2;248;248;242m│ ├── performance/[0m
[38;2;248;248;242m│ │ └── agent_registry_performance_test.exs[0m [38;2;248;248;242m│ ├──
load/[0m [38;2;248;248;242m│ │ └── agent_coordination_load_test.exs[0m [38;2;248;248;242m│ ├──
benchmarks/[0m [38;2;248;248;242m│ │ └── agent_benchmarks.exs[0m [38;2;248;248;242m│ ├──
contracts/[0m [38;2;248;248;242m│ │ ├── agent_interface_contract_test.exs[0m [38;2;248;248;242m│
│ └── api_contract_test.exs[0m [38;2;248;248;242m│ └── e2e/[0m [38;2;248;248;242m│ └──
agent_management_e2e_test.exs[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m## Key Test Commands[0m

[38;2;248;248;242m### Development Workflow[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m#
Fast feedback loop (unit tests only)[0m [38;2;248;248;242mmix test --exclude integration --exclude
load --exclude performance[0m [38;2;248;248;242m# Pre-commit (unit + integration)[0m
[38;2;248;248;242mmix test --exclude load --exclude performance[0m [38;2;248;248;242m# Full
suite[0m [38;2;248;248;242mmix test[0m [38;2;248;248;242m# Watch mode for TDD[0m
[38;2;248;248;242mmix test.watch[0m [38;2;248;248;242m# Specific file[0m [38;2;248;248;242mmix
test test/prismatic_web/contexts/agent_registry_test.exs[0m [38;2;248;248;242m# Specific test[0m
[38;2;248;248;242mmix test test/prismatic_web/contexts/agent_registry_test.exs:42[0m
[38;2;248;248;242m`[0m

[38;2;248;248;242m### Coverage Analysis[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m#
Generate HTML coverage report[0m [38;2;248;248;242mmix coveralls.html[0m [38;2;248;248;242mopen
cover/excoveralls.html[0m [38;2;248;248;242m# Generate JSON coverage (for CI)[0m
[38;2;248;248;242mmix coveralls.json[0m [38;2;248;248;242m# Check coverage percentage[0m
[38;2;248;248;242mmix coveralls[0m [38;2;248;248;242m# Coverage with details[0m
[38;2;248;248;242mmix coveralls.detail[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m### Performance Testing[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# Run
performance tests only[0m [38;2;248;248;242mmix test --only performance[0m [38;2;248;248;242m#
Run benchmarks[0m [38;2;248;248;242mmix run test/prismatic_web/benchmarks/agent_benchmarks.exs[0m
[38;2;248;248;242m# Profile specific test[0m [38;2;248;248;242mmix profile.fprof
test/prismatic_web/performance/agent_registry_performance_test.exs[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m### CI/CD Commands[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# CI test
run[0m [38;2;248;248;242mMIX_ENV=test mix do compile --warnings-as-errors, test --exclude load[0m
[38;2;248;248;242m# Generate CI coverage[0m [38;2;248;248;242mmix coveralls.json[0m
[38;2;248;248;242m`[0m

[38;2;248;248;242m## Configuration[0m

[38;2;248;248;242mAdd to `config/test.exs`:[0m

[38;2;248;248;242m`elixir[0m [38;2;248;248;242m# Agent system test configuration[0m
[38;2;248;248;242mconfig :prismatic_web, :agent_tests,[0m [38;2;248;248;242m mock_osint_sources:
true,[0m [38;2;248;248;242m mock_llm_providers: true,[0m [38;2;248;248;242m [0m
[38;2;248;248;242m performance_thresholds: %{[0m [38;2;248;248;242m list_agents_max_ms: 50,[0m
[38;2;248;248;242m find_agent_max_ms: 10,[0m [38;2;248;248;242m health_check_max_ms: 100[0m
[38;2;248;248;242m },[0m [38;2;248;248;242m [0m [38;2;248;248;242m load_tests: %{[0m
[38;2;248;248;242m max_concurrent_agents: 1000,[0m [38;2;248;248;242m acceptable_failure_rate:
0.05[0m [38;2;248;248;242m }[0m [38;2;248;248;242m# ExUnit configuration[0m
[38;2;248;248;242mconfig :ex_unit,[0m [38;2;248;248;242m capture_log: true,[0m
[38;2;248;248;242m exclude: [:integration, :load, :performance],[0m [38;2;248;248;242m
formatters: [ExUnit.CLIFormatter, JUnitFormatter][0m [38;2;248;248;242m# Coverage
configuration[0m [38;2;248;248;242mconfig :excoveralls,[0m [38;2;248;248;242m test_coverage:
[[0m [38;2;248;248;242m tool: ExCoveralls,[0m [38;2;248;248;242m minimum_coverage: 80[0m
[38;2;248;248;242m ][0m [38;2;248;248;242m`[0m

[38;2;248;248;242mAdd to `mix.exs`:[0m

[38;2;248;248;242m`elixir[0m [38;2;248;248;242mdef project do[0m [38;2;248;248;242m [[0m
[38;2;248;248;242m # ...[0m [38;2;248;248;242m test_coverage: [tool: ExCoveralls],[0m
[38;2;248;248;242m preferred_cli_env: [[0m [38;2;248;248;242m coveralls: :test,[0m
[38;2;248;248;242m "coveralls.detail": :test,[0m [38;2;248;248;242m "coveralls.post": :test,[0m
[38;2;248;248;242m "coveralls.html": :test,[0m [38;2;248;248;242m "coveralls.json": :test[0m
[38;2;248;248;242m ][0m [38;2;248;248;242m ][0m [38;2;248;248;242mend[0m
[38;2;248;248;242mdefp deps do[0m [38;2;248;248;242m [[0m [38;2;248;248;242m # ... existing
deps[0m [38;2;248;248;242m {:excoveralls, "~> 0.18", only: :test},[0m [38;2;248;248;242m
{:propcheck, "~> 1.4", only: :test},[0m [38;2;248;248;242m {:benchee, "~> 1.1", only: :dev},[0m
[38;2;248;248;242m {:junit_formatter, "~> 3.3", only: :test}[0m [38;2;248;248;242m ][0m
[38;2;248;248;242mend[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m## Success Metrics[0m

[38;2;248;248;242m### Week 1 Goals[0m [38;2;248;248;242m- ✅ 40% test coverage[0m
[38;2;248;248;242m- ✅ 50+ unit tests passing[0m [38;2;248;248;242m- ✅ Test infrastructure in
place[0m [38;2;248;248;242m- ✅ CI pipeline configured[0m

[38;2;248;248;242m### Week 2 Goals[0m [38;2;248;248;242m- ✅ 60% test coverage[0m
[38;2;248;248;242m- ✅ 100+ tests passing[0m [38;2;248;248;242m- ✅ Integration tests running[0m
[38;2;248;248;242m- ✅ LiveView tests functional[0m

[38;2;248;248;242m### Week 3 Goals[0m [38;2;248;248;242m- ✅ 80% test coverage[0m
[38;2;248;248;242m- ✅ 150+ tests passing[0m [38;2;248;248;242m- ✅ Property tests finding edge
cases[0m [38;2;248;248;242m- ✅ Performance benchmarks established[0m

[38;2;248;248;242m### Week 4 Goals[0m [38;2;248;248;242m- ✅ 85%+ test coverage[0m
[38;2;248;248;242m- ✅ 200+ tests passing[0m [38;2;248;248;242m- ✅ Load tests validating
scalability[0m [38;2;248;248;242m- ✅ E2E workflows verified[0m [38;2;248;248;242m- ✅ Full CI/CD
automation[0m

[38;2;248;248;242m## Common Issues & Solutions[0m

[38;2;248;248;242m### Issue: Slow Test Suite[0m [38;2;248;248;242m**Solution**: Use `async: true`
for independent tests[0m [38;2;248;248;242m`elixir[0m [38;2;248;248;242muse ExUnit.Case, async:
true[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m### Issue: Flaky Tests[0m [38;2;248;248;242m**Solution**: Add proper
setup/cleanup and avoid timing dependencies[0m [38;2;248;248;242m`elixir[0m
[38;2;248;248;242msetup do[0m [38;2;248;248;242m on_exit(fn -> cleanup_test_data() end)[0m
[38;2;248;248;242m :ok[0m [38;2;248;248;242mend[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m### Issue: Low Coverage[0m [38;2;248;248;242m**Solution**: Focus on critical
paths first[0m [38;2;248;248;242m`bash[0m [38;2;248;248;242m# Identify uncovered code[0m
[38;2;248;248;242mmix coveralls.detail | grep "0.00%"[0m [38;2;248;248;242m`[0m

[38;2;248;248;242m### Issue: Long CI Pipeline[0m [38;2;248;248;242m**Solution**: Run tests in
parallel[0m [38;2;248;248;242m`yaml[0m [38;2;248;248;242mstrategy:[0m [38;2;248;248;242m
matrix:[0m [38;2;248;248;242m test_suite: [unit, integration, property, performance][0m
[38;2;248;248;242m`[0m

[38;2;248;248;242m## Resources[0m

[38;2;248;248;242m- **Full Strategy**: `/docs/testing/AGENT_SYSTEM_TESTING_STRATEGY.md`[0m
[38;2;248;248;242m- **ExUnit Docs**:
[https://hexdocs.pm/ex_unit/[0m](https://hexdocs.pm/ex_unit/%1B[0m) [38;2;248;248;242m-
**PropCheck Guide**: [https://hexdocs.pm/propcheck/[0m](https://hexdocs.pm/propcheck/%1B[0m)
[38;2;248;248;242m- **Benchee Docs**:
[https://hexdocs.pm/benchee/[0m](https://hexdocs.pm/benchee/%1B[0m) [38;2;248;248;242m- **Coverage
Tool**: [https://hexdocs.pm/excoveralls/[0m](https://hexdocs.pm/excoveralls/%1B[0m)

[38;2;248;248;242m## Getting Help[0m

[38;2;248;248;242m1. Review full strategy document for detailed examples[0m [38;2;248;248;242m2.
Check existing test files for patterns[0m [38;2;248;248;242m3. Run `mix help test` for test runner
options[0m [38;2;248;248;242m4. Consult with QA Testing Specialist agent for specific
scenarios[0m

[38;2;248;248;242m---[0m

[38;2;248;248;242m**Start with Phase 1 and incrementally build up your test coverage!**[0m

[38;2;248;248;242mEach phase builds on the previous one, ensuring a solid foundation before moving
to more advanced testing techniques.[0m

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
