# Comprehensive Route Testing Strategy - Prismatic Platform

**Status**: Implementation Started
**Created**: 2025-10-04
**Lead**: AI Agent Coordinator
**Timeline**: 8 weeks

## Executive Summary

This document outlines the comprehensive route testing strategy for the Prismatic Platform, ensuring 100% coverage of all 150+ routes with robust, granular tests covering functionality, security, performance, and edge cases.

## Overview

### Scope

- **Total Routes**: 150+ routes across browser, API, and LiveView
- **Test Files**: 150+ dedicated test files
- **Individual Tests**: 1,500+ test cases
- **Property Tests**: 50+ property-based test suites
- **Coverage Target**: 100% of routes with ≥10 tests per route

### Route Categories

1. **Health & Infrastructure** (5 routes) - Health checks, metrics, dev tools
2. **Landing & Dashboard** (2 routes) - Main entry points with BI analytics
3. **Blackboard System** (8 routes) - Knowledge management and activations
4. **LLM Hub** (7 routes) - LLM societies, agents, conversations
5. **IDE** (2 routes) - Smalltalk-like development environment
6. **Storage Adapters** (15 routes) - Adapter management and monitoring
7. **Migrations** (2 routes) - Data migration management
8. **System Health** (3 routes) - CPU, memory, storage monitoring
9. **Analytics** (6 routes) - Operations, latency, ML analytics
10. **OSINT Reports** (4 routes) - Persistent OSINT report management
11. **Legal** (7 routes) - Legal cases, compliance, documents
12. **Operations** (3 routes) - DevOps, performance, health
13. **Agent System** (4 routes) - Agent monitoring and coordination
14. **OSINT Intelligence** (35+ routes) - Comprehensive OSINT capabilities
15. **Investigations** (4 routes) - Investigation dashboards
16. **Enterprise Intelligence** (20+ routes) - Business intelligence platform
17. **Settings** (3 routes) - System configuration
18. **API Routes** (40+ routes) - REST API endpoints

## Test Infrastructure

### Core Components

#### 1. Route Test Helpers (`test/support/route_test_helpers.ex`)

Comprehensive helper module with:

- `assert_route_exists/3` - Verify route accessibility
- `assert_json_response/3` - Validate API responses
- `assert_live_view_mount/2` - Test LiveView mounting
- `assert_live_view_handle_params/3` - Test parameter handling
- `refute_route_accessible/2` - Test authorization
- `assert_redirect/2` - Validate redirects
- `assert_websocket_connected/1` - Test WebSocket connections
- `assert_live_event/2` - Test LiveView events
- `assert_response_headers/2` - Validate response headers
- `assert_rate_limited/4` - Test rate limiting

**Example Usage**:

```elixir
test "route exists and returns valid JSON", %{conn: conn} do
  conn
  |> assert_route_exists(:get, "/api/health")
  |> assert_json_response(200, %{
    "status" => _,
    "timestamp" => _
  })
end
```

#### 2. Property Generators (`test/support/property_generators.ex`)

StreamData generators for property-based testing:

- **Route Paths**: `valid_route_path/0`, `parameterized_route_path/0`, `invalid_route_path/0`
- **Query Parameters**: `query_parameters/0`, `malformed_query_parameters/0`
- **Headers**: `request_headers/0`, `auth_headers/0`
- **Payloads**: `json_payload/0`, `malformed_json_payload/0`
- **LiveView**: `live_view_event/0`
- **Identifiers**: `uuid_string/0`, `email_address/0`
- **Business Domain**: `investigation_type/0`, `adapter_type/0`, `llm_provider/0`

**Example Usage**:

```elixir
property "handles random valid inputs" do
  check all path <- valid_route_path(),
            params <- query_parameters(),
            max_runs: 100 do
    conn = get(build_conn(), path, params)
    assert conn.status in 200..299
  end
end
```

#### 3. Test Data Factories

(To be implemented using ExMachina or custom module)

- OSINT factories (reports, investigations, providers)
- Enterprise factories (entities, revenue, market data)
- LLM factories (societies, agents, conversations, messages)
- Storage factories (adapters, configurations)

#### 4. Authentication Helpers

(To be implemented)

- Session-based authentication
- API token authentication
- Role-based access control
- LiveView authentication

#### 5. Mock Services

(To be implemented)

- Storage adapter mocks
- LLM provider mocks
- OSINT data source mocks
- Telemetry mocks

## Test Strategy Per Route

For each route, we implement tests in 10 categories:

### 1. Basic Functionality (3-5 tests)

- Route exists and is accessible
- Returns expected status code
- Returns correct content type
- Response includes required fields
- Response structure is valid

### 2. Parameter Validation (5-10 tests)

- Required parameters
- Optional parameters
- Parameter types and formats
- Parameter boundary values
- Invalid parameter handling
- Missing parameter handling
- Multiple parameter combinations

### 3. Query Parameters (5-8 tests)

- All supported query parameters
- Query parameter combinations
- Invalid query parameters
- URL encoding edge cases
- Empty query parameters
- Long query strings

### 4. Authentication & Authorization (4-6 tests)

- Unauthenticated access
- Authenticated access
- Role-based access control
- Session handling
- Token validation
- Authorization failures

### 5. Response Testing (5-7 tests)

- Success responses (200, 201, 204)
- Error responses (400, 401, 403, 404, 500)
- Response headers
- Response body structure
- Content negotiation
- Error message format

### 6. LiveView-Specific (6-8 tests, if applicable)

- Mount callbacks
- Handle_params callbacks
- Handle_event callbacks
- Handle_info callbacks
- WebSocket connections
- Real-time updates
- PubSub subscriptions

### 7. Edge Cases (5-10 tests)

- Malformed requests
- Missing required data
- Duplicate requests
- Race conditions
- Timeout scenarios
- Database failures
- External service failures
- Concurrent access

### 8. Property-Based Testing (3-5 tests)

- Random valid inputs
- Random invalid inputs
- Invariant testing
- State transition testing
- Boundary value testing

### 9. Performance (3-5 tests)

- Response time benchmarks
- Memory usage
- Database query count
- N+1 query detection
- Concurrent load testing

### 10. Security (5-8 tests)

- XSS prevention
- SQL injection prevention
- CSRF token validation
- Input sanitization
- Rate limiting
- Sensitive data exposure
- Authorization bypass attempts

## Example: Complete Test Suite

See `/Users/korczis/dev/prismatic-platform/apps/prismatic_web/test/prismatic_web/controllers/health_comprehensive_test.exs` for a complete example.

**Test Count**: 70+ tests for a single endpoint
**Coverage**: All 10 categories
**Lines**: 800+ lines of comprehensive tests

Key highlights:

```elixir
describe "GET /health - basic functionality" do
  test "route exists and is accessible"
  test "returns 200 OK status"
  test "returns JSON response"
  test "response includes status field"
  test "response includes timestamp"
end

describe "GET /health - query parameters" do
  test "accepts 'detailed' parameter"
  test "detailed=true includes adapter information"
  property "handles random valid query parameters"
  property "handles malformed query parameters gracefully"
end

describe "GET /health - performance" do
  test "responds within acceptable time (< 100ms)"
  test "handles high request volume"
  test "does not leak memory on repeated calls"
end

describe "GET /health - security" do
  test "does not expose sensitive information"
  test "prevents SQL injection in parameters"
  test "prevents XSS in response"
  property "handles malicious query parameters safely"
end
```

## Implementation Timeline

### Phase 1: Infrastructure (Week 1)

**Days 1-2**: Foundation
- ✅ Route test helpers module
- ✅ Property generators module
- ✅ Example comprehensive test
- [ ] Test data factories
- [ ] Authentication helpers
- [ ] Mock services
- [ ] Database fixtures

**Days 3-4**: Health & Infrastructure Tests
- [ ] Health endpoint (complete)
- [ ] Metrics endpoint (complete)
- [ ] LiveDashboard tests
- [ ] Swoosh mailbox tests

### Phase 2: Landing & Dashboard (Week 2)

**Days 5-7**: Core Routes
- [ ] Landing page (mount, navigation, performance)
- [ ] Dashboard (metrics, charts, WebSocket, property tests)

### Phase 3: Blackboard & LLM (Weeks 2-3)

**Days 8-10**: Blackboard System
- [ ] All 8 Blackboard routes
- [ ] Tab navigation and parameters
- [ ] Integration tests

**Days 11-13**: LLM Hub
- [ ] All 7 LLM routes
- [ ] Provider integration tests
- [ ] Property tests for conversations

### Phase 4: Adapters & IDE (Week 3)

**Days 14-16**: Storage & Development
- [ ] All 15 adapter routes
- [ ] IDE routes
- [ ] Migration routes

### Phase 5: System Health & Analytics (Week 4)

**Days 17-19**: Monitoring
- [ ] All 3 system health routes
- [ ] All 6 analytics routes
- [ ] Real-time feature tests

### Phase 6: OSINT Routes (Weeks 4-5)

**Days 20-25**: Intelligence Hub
- [ ] 35+ OSINT routes
- [ ] Investigation workflows
- [ ] Email investigation
- [ ] Dark web intelligence
- [ ] Czech legal OSINT
- [ ] EU OSINT providers

### Phase 7: Enterprise Intelligence (Week 6)

**Days 26-30**: Business Intelligence
- [ ] All 20+ enterprise routes
- [ ] Financial analytics
- [ ] Revenue analytics
- [ ] Market analysis
- [ ] Risk assessment

### Phase 8: API Routes (Week 7)

**Days 31-35**: REST API
- [ ] All 40+ API endpoints
- [ ] API authentication
- [ ] Rate limiting
- [ ] Webhook handling

### Phase 9: Edge Cases & Security (Week 8)

**Days 36-40**: Hardening
- [ ] Security audits for all routes
- [ ] Edge case testing
- [ ] Performance regression tests
- [ ] Load testing
- [ ] Final integration tests

## Success Metrics

### Quantitative Metrics

- **Route Coverage**: 100% (150/150 routes)
- **Test Count**: ≥1,500 individual tests
- **Property Tests**: ≥50 property-based test suites
- **Code Coverage**: ≥90% line coverage in controllers/LiveViews
- **Performance**: All critical routes < 100ms p95 latency
- **Security**: Zero vulnerabilities in automated security scans

### Qualitative Metrics

- All tests are documented with clear descriptions
- Test failures provide actionable error messages
- Tests follow consistent patterns across codebase
- Property tests explore large input spaces
- Security tests cover OWASP Top 10

## Deliverables

### Test Files

- 150+ test files (one per route or logical grouping)
- Comprehensive coverage of all categories
- Consistent naming: `*_comprehensive_test.exs`

### Infrastructure

- ✅ Route test helpers (`route_test_helpers.ex`)
- ✅ Property generators (`property_generators.ex`)
- [ ] Test data factories
- [ ] Authentication helpers
- [ ] Mock services

### Documentation

- ✅ This strategy document
- ✅ Granular TODO list (200+ tasks)
- [ ] Test writing guidelines
- [ ] Common patterns documentation
- [ ] Troubleshooting guide

### CI/CD Integration

- [ ] Automated test execution on PR
- [ ] Coverage reporting (Codecov integration)
- [ ] Performance regression detection
- [ ] Security scan integration

## Best Practices

### Test Organization

```
apps/prismatic_web/test/
├── support/
│   ├── route_test_helpers.ex          ✅ Created
│   ├── property_generators.ex         ✅ Created
│   ├── factories/
│   │   ├── osint_factory.ex          ⬜ TODO
│   │   ├── enterprise_factory.ex     ⬜ TODO
│   │   └── llm_factory.ex            ⬜ TODO
│   ├── mocks/
│   │   ├── storage_mock.ex           ⬜ TODO
│   │   ├── llm_mock.ex               ⬜ TODO
│   │   └── osint_mock.ex             ⬜ TODO
│   └── auth_helpers.ex               ⬜ TODO
├── prismatic_web/
│   ├── controllers/
│   │   ├── health_comprehensive_test.exs        ✅ Created
│   │   ├── metrics_comprehensive_test.exs       ⬜ TODO
│   │   ├── api_controller_comprehensive_test.exs ⬜ TODO
│   │   └── ...
│   ├── live/
│   │   ├── landing_live_comprehensive_test.exs   ⬜ TODO
│   │   ├── dashboard_live_comprehensive_test.exs ⬜ TODO
│   │   └── ...
│   └── api/
│       └── ...
```

### Naming Conventions

- Test files: `*_comprehensive_test.exs`
- Test modules: `*ComprehensiveTest`
- Property tests: `@tag :property`
- Performance tests: `@tag :performance`
- Security tests: `@tag :security`
- Integration tests: `@tag :integration`

### Documentation Standards

Every test should have:

```elixir
@moduledoc """
Comprehensive test suite for the /route endpoint.

This test demonstrates the complete testing strategy:
- Basic functionality
- Parameter validation
- [... other categories ...]

Total test count: XX+ tests
"""

describe "GET /route - basic functionality" do
  test "clear description of what is being tested", %{conn: conn} do
    # Arrange
    # Act
    # Assert
  end
end
```

## Tools & Technologies

### Testing Framework

- **ExUnit**: Core testing framework
- **Phoenix.ConnTest**: HTTP testing
- **Phoenix.LiveViewTest**: LiveView testing
- **StreamData**: Property-based testing

### Quality Tools

- **Credo**: Static code analysis
- **Dialyzer**: Type checking
- **ExCoveralls**: Coverage reporting
- **Sobelow**: Security analysis

### CI/CD

- **GitHub Actions**: Automated testing
- **Codecov**: Coverage tracking
- **Semaphore CI**: Performance testing

## Risk Management

### High Risk Areas

1. **OSINT Routes** - Complex external integrations
2. **Enterprise Intelligence** - Business logic complexity
3. **Real-time Features** - WebSocket reliability
4. **API Authentication** - Security critical

### Mitigation Strategies

1. **Incremental Implementation** - One category at a time
2. **Continuous Integration** - Tests run on every commit
3. **Code Review** - All tests reviewed by specialists
4. **Performance Monitoring** - Track test execution time
5. **Regular Maintenance** - Weekly test health review

## Next Steps

### Immediate Actions (Today)

1. ✅ Create route test helpers module
2. ✅ Create property generators module
3. ✅ Create example comprehensive test
4. ⬜ Run example test and verify infrastructure
5. ⬜ Document any issues or improvements needed

### Short-term (This Week)

1. Complete test infrastructure
2. Implement test data factories
3. Create authentication helpers
4. Complete health & metrics tests
5. Start landing page tests

### Medium-term (Next 2 Weeks)

1. Complete all dashboard tests
2. Complete all blackboard tests
3. Complete all LLM hub tests
4. Begin OSINT route testing

## Conclusion

This comprehensive route testing strategy ensures the Prismatic Platform has robust, maintainable test coverage across all 150+ routes. By following this systematic approach with granular TODOs, property-based testing, and comprehensive test categories, we will achieve:

- **Quality**: Catch bugs before production
- **Confidence**: Deploy with confidence
- **Documentation**: Tests serve as living documentation
- **Maintainability**: Consistent patterns across codebase
- **Performance**: Identify regressions early
- **Security**: Comprehensive security testing

**Timeline**: 8 weeks
**Effort**: ~40 work days
**Deliverables**: 150+ test files, 1500+ test cases
**Impact**: Production-ready route testing infrastructure

---

**Created**: 2025-10-04
**Last Updated**: 2025-10-04
**Status**: Implementation Started ✅
**Progress**: 3/150 deliverables (2%)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
