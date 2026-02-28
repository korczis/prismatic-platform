# OSINT Adapter Testing Framework

Comprehensive testing infrastructure for 120 OSINT adapters across 7 categories.

## Quick Start

```bash
# Run all tests (excludes integration by default)
mix test.adapters.all

# Run tests for a specific category
mix test.adapters.category czech

# Run tests for a single adapter
mix test.adapters.single ares

# Run integration tests (live API)
mix test.adapters.integration

# Verify credentials
mix test.adapters.credentials
```

## Test Categories

| Category | Count | Description |
|----------|-------|-------------|
| Czech | 28 | Czech government registries |
| Global | 84 | Commercial and security APIs |
| EU | 1 | European Business Register |
| UK | 1 | UK Companies House |
| US | 1 | SEC EDGAR filings |
| Sanctions | 3 | International sanctions lists |
| Universal | 2 | Email intelligence |
| **Total** | **120** | |

## Test Types

### Unit Tests
Tests core adapter functionality without making external API calls.
- Uses mocked HTTP responses
- Fast execution
- No credentials required

```bash
mix test.adapters.all --exclude integration
```

### Contract Tests
Verifies all adapters implement the `Source` behaviour correctly.
- Callback implementation verification
- Return type validation
- Error handling compliance

```bash
mix test --only contract
```

### Integration Tests
Makes real API calls to verify live connectivity.
- Requires API credentials
- Rate-limited to avoid quota exhaustion
- Slower execution

```bash
mix test.adapters.integration
```

### Performance Tests
Benchmarks adapter response times and throughput.
- Measures health check latency
- Validates rate limiting
- Stress testing (optional)

```bash
mix test --only performance
```

### E2E Tests
Full pipeline verification from query to result.
- Multi-adapter orchestration
- Cross-source correlation
- Real investigation scenarios

```bash
mix test --only e2e
```

## Credentials Setup

### Required Environment Variables

```bash
# Global Adapters
export HIBP_API_KEY="your-key"
export SHODAN_API_KEY="your-key"
export VIRUSTOTAL_API_KEY="your-key"
export CENSYS_API_ID="your-id"
export CENSYS_API_SECRET="your-secret"
export HUNTER_API_KEY="your-key"
export CLEARBIT_API_KEY="your-key"
export SECURITYTRAILS_KEY="your-key"
export GREYNOISE_API_KEY="your-key"
export ABUSEIPDB_API_KEY="your-key"
export IPINFO_TOKEN="***REMOVED***"
export FULLCONTACT_API_KEY="your-key"

# UK Adapters
export COMPANIES_HOUSE_KEY="your-key"

# Czech Adapters (optional)
export HLIDAC_STATU_TOKEN="***REMOVED***"
```

### Credential Verification

```bash
# Check all credentials
mix test.adapters.credentials

# Check specific category
mix test.adapters.credentials --category global

# JSON output
mix test.adapters.credentials --json
```

## Directory Structure

```
test/
├── README.md                         # This file
├── test_helper.exs                   # Test configuration
├── support/
│   ├── adapter_test_case.ex         # Base test case
│   ├── contract_test.ex             # Contract testing framework
│   ├── mock_http.ex                 # HTTP mocking utilities
│   └── fixtures/
│       ├── adapter_registry.ex      # Adapter metadata
│       └── test_data.ex             # Test data fixtures
├── adapters/
│   ├── comprehensive_adapter_test.exs
│   ├── czech/
│   │   ├── ares_test.exs
│   │   ├── commercial_register_test.exs
│   │   └── ...
│   ├── global/
│   │   ├── hibp_test.exs
│   │   ├── shodan_test.exs
│   │   └── ...
│   ├── eu/
│   │   └── ebr_test.exs
│   ├── uk/
│   │   └── companies_house_test.exs
│   ├── us/
│   │   └── sec_edgar_test.exs
│   ├── sanctions/
│   │   └── ...
│   └── universal/
│       └── email_intelligence_test.exs
└── integration/
    ├── osint_e2e_comprehensive_test.exs
    └── osint_real_integration_test.exs
```

## Writing Tests

### Using AdapterTestCase

```elixir
defmodule MyAdapterTest do
  use PrismaticOsintSources.AdapterTestCase,
    adapter: PrismaticOsintSources.Adapters.Czech.Ares,
    category: :czech,
    source_id: :czech_ares

  # Contract tests are automatically included

  describe "specific functionality" do
    test "searches by company name" do
      result = @adapter.search("Navigara", limit: 5)
      assert {:ok, results} = result
      assert is_list(results)
    end
  end
end
```

### Using ContractTest

```elixir
defmodule MyAdapterContractTest do
  use PrismaticOsintSources.ContractTest,
    adapter: PrismaticOsintSources.Adapters.Czech.Ares

  # All contract validations are automatically generated
end
```

### Using MockHTTP

```elixir
defmodule MyAdapterMockTest do
  use ExUnit.Case

  alias PrismaticOsintSources.MockHTTP
  alias PrismaticOsintSources.MockHTTP.Helpers

  setup do
    MockHTTP.start()
    :ok
  end

  test "handles API success" do
    MockHTTP.stub(:get, "https://api.example.com/search", Helpers.success(%{
      "results" => [%{"id" => "123", "name" => "Test"}]
    }))

    result = MyAdapter.search("test")
    assert {:ok, [%{id: "123"}]} = result
  end

  test "handles API error" do
    MockHTTP.stub(:get, "https://api.example.com/search", Helpers.error(500))

    result = MyAdapter.search("test")
    assert {:error, _} = result
  end
end
```

## Test Tags

Use tags to filter tests:

```bash
# Run only contract tests
mix test --only contract

# Run only Czech adapters
mix test --only category:czech

# Run specific adapter
mix test --only adapter:ares

# Exclude integration tests
mix test --exclude integration

# Run with specific timeout
mix test --timeout 120000
```

## Performance Considerations

- **Unit tests**: Should complete in < 1 second each
- **Health checks**: Should complete in < 10 seconds
- **Integration tests**: Allow 30+ seconds for API calls
- **Rate limiting**: Tests respect adapter rate limits

## Troubleshooting

### Rate Limit Errors

```elixir
# Reset rate limiter before test
setup do
  PrismaticOsintCore.Infrastructure.RateLimiter.reset("adapter_name")
  :ok
end
```

### Missing Credentials

```bash
# Check which credentials are missing
mix test.adapters.credentials

# Skip tests requiring credentials
mix test --exclude integration
```

### Timeout Issues

```bash
# Increase timeout for slow tests
mix test --timeout 120000

# Or in specific test
@tag timeout: 120_000
test "slow operation" do
  # ...
end
```

## Contributing

When adding new adapters:

1. Add adapter metadata to `support/fixtures/adapter_registry.ex`
2. Create test file in appropriate category directory
3. Use `AdapterTestCase` for consistent testing
4. Add integration tests with proper tags
5. Update this README with any new requirements

## AIAD Compliance

This testing framework follows:
- **NO MERCY, NO DOUBTS** doctrine
- Zero-tolerance for incomplete implementations
- Comprehensive coverage requirements
- Automated quality validation

---

**Built with precision. Tested with confidence.**

*ARCHER SUPREME - OSINT Adapter Testing Framework*
*Last Updated: 2025-12-27*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
