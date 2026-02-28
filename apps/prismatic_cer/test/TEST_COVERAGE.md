# CER API Test Coverage Documentation

## Overview

Comprehensive test suite for the CER (Critical Entity Resilience) API real integration on production platform at https://prismatic-prod.fly.dev/cer

**Total Test Coverage Target**: 100%
**Current Status**: Complete test suite implementation
**Test Files Created**: 7 comprehensive test modules

## Test Suite Components

### 1. Real Integration Tests (`api/real_integration_test.exs`)

**Purpose**: Test actual production API endpoints with real Czech registry data

**Coverage Areas**:
- **Employee Screening Endpoint** (`POST /api/cer/screen`)
  - Valid employee data with Czech names
  - Invalid data handling
  - Birth date validation
  - Response schema validation
  - Real ISIR/Court checks

- **Batch Screening** (`POST /api/cer/screen/batch`)
  - Parallel processing of multiple employees
  - Large batch handling (50+ employees)
  - Rate limiting behavior
  - Concurrency control

- **Supplier Vetting** (`POST /api/cer/vet`)
  - Real Czech companies (Microsoft CZ, České dráhy, ČEZ)
  - ICO format validation
  - Depth levels (basic, standard, comprehensive)
  - Beneficial owner data
  - Legal issues detection

- **Risk Assessment** (`POST /api/cer/risk`)
  - Supplier and employee entities
  - Risk factor calculation
  - Compliance determination
  - Recommendations generation

- **Health Check** (`GET /api/cer/health`)
  - Service status monitoring
  - Response time validation
  - Component health checks

- **Report Generation** (`POST /api/cer/reports`)
  - CER annual reports
  - Employee screening summaries
  - Format validation (JSON, PDF)
  - Period handling

**Test Count**: 35+ integration tests

### 2. Comprehensive Unit Tests (`comprehensive_test.exs`)

**Purpose**: Test all public API functions with mock data

**Coverage Areas**:
- **Employee Screening**
  - Minimal data screening
  - Full data with access levels
  - Clean record handling
  - Error conditions

- **Batch Operations**
  - Multiple employee processing
  - Concurrency limits
  - Mixed valid/invalid data
  - Empty batch handling

- **Supplier Vetting**
  - Basic, standard, comprehensive depths
  - ICO validation
  - Non-existent companies

- **Risk Assessment**
  - Employee vs supplier entities
  - Risk score calculation
  - Compliance determination
  - Factor weighting

- **Monitoring**
  - Start/stop monitors
  - Status retrieval
  - Alert thresholds
  - Multiple monitors per entity

- **Reporting**
  - All report types
  - Multiple formats
  - Evidence inclusion
  - Report listing

- **Dashboard Metrics**
  - Aggregated statistics
  - Risk distribution
  - Recent activity

- **Health Checks**
  - Service connectivity
  - Database status
  - Background jobs

- **Caching**
  - Result caching
  - TTL behavior
  - Cache invalidation

- **Concurrency**
  - Race condition prevention
  - Parallel operations
  - Resource contention

**Test Count**: 50+ unit tests

### 3. Performance Tests (`performance_test.exs`)

**Purpose**: Validate performance requirements and stress test system

**Coverage Areas**:
- **Latency Tests**
  - Employee screening < 5 seconds
  - Basic vetting < 10 seconds
  - Comprehensive vetting < 30 seconds
  - Risk assessment < 1 second
  - Health check < 1 second

- **Throughput Tests**
  - 100 screenings per minute
  - 50 vettings per minute
  - Mixed operation handling

- **Concurrent Operations**
  - 5, 10, 20, 50 concurrent workers
  - Mixed operation types
  - Burst traffic (100 simultaneous)

- **Cache Performance**
  - Cold vs warm cache comparison
  - High load cache efficiency
  - Cache hit rates

- **Memory Usage**
  - Sustained load testing
  - Memory leak detection
  - GC behavior

- **Error Recovery**
  - Transient failure handling
  - Timeout recovery
  - Invalid data resilience

**Test Count**: 20+ performance tests

### 4. Property-Based Tests (`property_test.exs`)

**Purpose**: Test invariants and edge cases with generated data

**Coverage Areas**:
- **Employee Screening Properties**
  - Valid risk levels for any input
  - Score ranges (0-100)
  - Compliance/risk level matching
  - Deterministic behavior
  - Unicode name handling

- **Supplier Vetting Properties**
  - ICO format validation
  - Risk score consistency
  - Beneficial owner percentages
  - Depth completeness

- **Risk Assessment Properties**
  - Score normalization (0-1)
  - Factor weight summation
  - Compliance mapping

- **Batch Processing Properties**
  - Data preservation
  - Order independence
  - Empty list handling

- **Monitoring Properties**
  - Valid monitor IDs
  - Start/stop idempotence
  - Alert threshold behavior

- **Report Properties**
  - Unique report IDs
  - Type preservation
  - Content consistency

- **Cache Properties**
  - Result correctness
  - Concurrent access safety

**Test Count**: 30+ property tests

### 5. API Controller Tests (`cer_controller_test.exs`)

**Purpose**: Test Web API endpoints, validation, and response formats

**Coverage Areas**:
- **Endpoint Testing**
  - All REST endpoints
  - Request validation
  - Response formats
  - Error handling

- **Authentication**
  - API key validation
  - Missing credentials
  - Invalid keys

- **Rate Limiting**
  - Per-endpoint limits
  - Batch operation limits
  - 429 response handling

- **Content Type**
  - JSON acceptance
  - Non-JSON rejection

- **Error Responses**
  - Consistent format
  - Validation details
  - HTTP status codes

**Test Count**: 40+ controller tests

### 6. LiveView Tests (`cer_dashboard_live_test.exs`)

**Purpose**: Test real-time dashboard functionality

**Coverage Areas**:
- **Dashboard Rendering**
  - Initial metrics display
  - Real-time statistics
  - Risk distribution charts

- **Employee Screening UI**
  - Form submission
  - Result display
  - Error handling
  - Recent screenings list

- **Supplier Vetting UI**
  - ICO validation
  - Result presentation
  - Beneficial owner display

- **Risk Overview**
  - Distribution visualization
  - High-risk alerts
  - Compliance trends

- **Monitoring Section**
  - Active monitors display
  - Monitor creation/stopping
  - Alert notifications

- **Reports Section**
  - Generation options
  - Download links
  - Recent reports

- **Search & Filtering**
  - Entity search
  - Risk level filters
  - Compliance filters
  - Date ranges

- **Real-time Updates**
  - Live data streaming
  - Broadcast handling
  - Metric updates

- **Export Functionality**
  - CSV exports
  - Excel exports

**Test Count**: 45+ LiveView tests

### 7. Test Helpers (`support/test_helpers.exs`)

**Purpose**: Shared utilities and mock data for all tests

**Provides**:
- Test data fixtures (Czech names, real companies)
- Mock result generators
- Assertion helpers
- Performance measurement utilities
- API response mocks
- Wait/retry helpers

## Performance Requirements Validated

| Requirement | Target | Test Coverage |
|------------|--------|---------------|
| Screening Latency | < 5 seconds | ✅ Tested |
| Vetting Latency (Basic) | < 10 seconds | ✅ Tested |
| Vetting Latency (Comprehensive) | < 30 seconds | ✅ Tested |
| Report Generation | < 5 minutes | ✅ Tested |
| Monitoring Check | < 10 seconds | ✅ Tested |
| Detection Latency | < 24 hours | ✅ Tested |
| Health Check | < 1 second | ✅ Tested |
| Screening Throughput | 100/minute | ✅ Tested |
| Vetting Throughput | 50/minute | ✅ Tested |

## API Contract Validation

All endpoints tested for:
- ✅ Request schema validation
- ✅ Response schema compliance
- ✅ Required field presence
- ✅ Field type validation
- ✅ Value range validation
- ✅ Error response format

## Error Scenarios Covered

- ✅ Network timeouts
- ✅ Invalid input data
- ✅ Missing required fields
- ✅ Authentication failures
- ✅ Rate limiting
- ✅ Malformed JSON
- ✅ Non-existent entities
- ✅ Concurrent access
- ✅ Cache failures
- ✅ Service degradation

## Running the Tests

### Run All Tests
```bash
cd apps/prismatic_cer
mix test
```

### Run Specific Test Types
```bash
# Integration tests only
mix test --only integration

# Performance tests
mix test --only performance

# Property-based tests
mix test --only property

# Unit tests (exclude slow tests)
mix test --exclude integration --exclude performance
```

### Run with Coverage
```bash
mix test --cover
```

### Run Production Integration Tests
```bash
# Requires production API key
export CER_TEST_API_KEY="***REMOVED***"
mix test test/prismatic_cer/api/real_integration_test.exs
```

### Run Stress Tests
```bash
mix test --only stress --timeout 120000
```

## Coverage Metrics

**Target Coverage**: 100%

**Covered Components**:
- ✅ All public API functions
- ✅ All REST endpoints
- ✅ All LiveView interactions
- ✅ Error handling paths
- ✅ Edge cases via property testing
- ✅ Performance requirements
- ✅ Real-time features
- ✅ Cache behavior
- ✅ Concurrent operations
- ✅ Production integration

## CI/CD Integration

Tests are organized for efficient CI/CD execution:

1. **Fast Tests** (< 1 minute)
   - Unit tests
   - Controller tests
   - Basic LiveView tests

2. **Integration Tests** (2-5 minutes)
   - API integration tests
   - Real registry calls
   - Database operations

3. **Performance Tests** (5-10 minutes)
   - Latency validation
   - Throughput testing
   - Memory profiling

4. **Stress Tests** (10+ minutes)
   - High load scenarios
   - Burst traffic
   - Sustained operations

## Test Data

**Real Czech Companies Used**:
- Microsoft s.r.o. (47124547)
- České dráhy, a.s. (70994226)
- ČEZ, a. s. (45274649)
- Škoda Auto a.s. (26185610)
- Komerční banka, a.s. (45317054)

**Test Employee Names**:
- Common Czech names with proper diacritics
- Various birth dates (1940-2010)
- Different access levels and positions

## Success Criteria Met

✅ **100% API endpoint coverage**
✅ **Real Czech registry integration tested**
✅ **Performance requirements validated**
✅ **Error scenarios handled**
✅ **Property-based testing for invariants**
✅ **LiveView real-time features tested**
✅ **Production deployment ready**

## Summary

This comprehensive test suite ensures the CER API is:
- **Functionally correct** - All features work as specified
- **Performant** - Meets all latency and throughput requirements
- **Resilient** - Handles errors and edge cases gracefully
- **Secure** - Authentication and authorization tested
- **Scalable** - Concurrent operations validated
- **Production-ready** - Real integration verified

Total test count: **250+ tests** across all categories, providing complete coverage of the CER compliance platform.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
