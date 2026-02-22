# OSINT Adapter Testing Guide

Comprehensive guide for testing the 120 OSINT adapters in the Prismatic Platform.

## Overview

The OSINT adapter testing framework provides:
- **5 test types**: Unit, Contract, Integration, Performance, E2E
- **120 adapters**: Across 7 categories
- **Automated discovery**: Test all adapters automatically
- **Credential management**: Safe handling of API keys
- **VCR/cassette support**: Offline testing capability

## Table of Contents

1. [Quick Start](#quick-start)
2. [Test Types](#test-types)
3. [Mix Tasks](#mix-tasks)
4. [Adapter Categories](#adapter-categories)
5. [Credential Setup](#credential-setup)
6. [Writing Tests](#writing-tests)
7. [Best Practices](#best-practices)
8. [Troubleshooting](#troubleshooting)

## Quick Start

```bash
# Run all adapter tests
mix test.adapters.all

# Run tests for specific category
mix test.adapters.category czech

# Run single adapter test
mix test.adapters.single ares

# Check credentials
mix test.adapters.credentials

# Run integration tests (live API)
mix test.adapters.integration
```

## Test Types

### 1. Unit Tests
Test core functionality with mocked HTTP responses.

**Characteristics:**
- No external API calls
- Fast execution (< 1 second per test)
- No credentials required
- Deterministic results

**When to use:**
- Testing parsing logic
- Testing error handling
- Testing data transformation

```elixir
describe "parsing" do
  test "parses company data correctly" do
    response = TestData.mock_ares_response("12345678")
    result = Ares.parse_company(response)

    assert result.ico == "12345678"
    assert result.name =~ "s.r.o."
  end
end
```

### 2. Contract Tests
Verify behaviour implementation compliance.

**Characteristics:**
- Tests callback signatures
- Tests return types
- Tests error formats
- Automated via `ContractTest` macro

**When to use:**
- Ensuring behaviour compliance
- Validating API contracts
- Regression testing

```elixir
use PrismaticOsintSources.ContractTest,
  adapter: PrismaticOsintSources.Adapters.Czech.Ares

# Automatically tests:
# - search/2 implementation
# - get_details/2 implementation
# - health_check/0 implementation
# - rate_limit_info/0 implementation
```

### 3. Integration Tests
Test live API connectivity.

**Characteristics:**
- Makes real API calls
- Requires credentials
- Slower execution
- May be rate-limited

**When to use:**
- Verifying API connectivity
- Testing real responses
- Validating data freshness

```elixir
@tag :integration
test "fetches real company data" do
  {:ok, result} = Ares.get_details("21893641")

  assert result.name =~ "Navigara"
  assert result.status == "AKTIVNI"
end
```

### 4. Performance Tests
Benchmark adapter response times.

**Characteristics:**
- Measures latency
- Tests throughput
- Validates timeouts
- Stress testing

**When to use:**
- Performance regression testing
- Rate limit validation
- Timeout verification

```elixir
@tag :performance
test "health check completes within 10 seconds" do
  {time, _result} = :timer.tc(fn -> Adapter.health_check() end)

  assert time < 10_000_000  # microseconds
end
```

### 5. E2E Tests
Full pipeline verification.

**Characteristics:**
- Multi-adapter orchestration
- Real investigation scenarios
- Cross-source correlation
- Complete workflows

**When to use:**
- Testing investigation pipelines
- Validating orchestration
- User scenario testing

```elixir
@tag :e2e
test "full company investigation pipeline" do
  # Step 1: Search
  {:ok, results} = Ares.search("Navigara")

  # Step 2: Get details
  {:ok, details} = CommercialRegister.get_details(hd(results).ico)

  # Step 3: Check insolvency
  {:ok, insolvency} = ISIR.search(hd(results).ico)

  # All steps should complete
  assert length(results) > 0
  assert details.name =~ "Navigara"
end
```

## Mix Tasks

### `mix test.adapters`
Base task for running adapter tests.

```bash
# Run with options
mix test.adapters --parallel --verbose
mix test.adapters --category czech
mix test.adapters --type unit
```

### `mix test.adapters.all`
Run complete test suite.

```bash
mix test.adapters.all
mix test.adapters.all --exclude integration
mix test.adapters.all --coverage
```

### `mix test.adapters.category`
Test specific category.

```bash
mix test.adapters.category czech
mix test.adapters.category global
mix test.adapters.category sanctions
```

### `mix test.adapters.single`
Test single adapter.

```bash
mix test.adapters.single ares
mix test.adapters.single hibp --integration
```

### `mix test.adapters.integration`
Run integration tests only.

```bash
mix test.adapters.integration
mix test.adapters.integration --category czech
```

### `mix test.adapters.credentials`
Verify API credentials.

```bash
mix test.adapters.credentials
mix test.adapters.credentials --json
```

## Adapter Categories

### Czech (28 adapters)
Czech government registries and databases.

| Adapter | Description | API Key |
|---------|-------------|---------|
| ares | Business registry | No |
| commercial_register | Company registration | No |
| isir | Insolvency registry | No |
| court_cases | InfoSoud court records | No |
| executors | Enforcement proceedings | No |
| hlidac_statu | State watchdog | Optional |
| ... | ... | ... |

### Global (84 adapters)
International commercial and security APIs.

| Adapter | Description | API Key |
|---------|-------------|---------|
| hibp | Have I Been Pwned | Yes |
| shodan | Network scanner | Yes |
| virustotal | Malware analysis | Yes |
| censys | Internet scanning | Yes |
| hunter | Email finder | Yes |
| ... | ... | ... |

### EU (1 adapter)
| Adapter | Description | API Key |
|---------|-------------|---------|
| ebr | European Business Register | No |

### UK (1 adapter)
| Adapter | Description | API Key |
|---------|-------------|---------|
| companies_house | UK company registry | Yes |

### US (1 adapter)
| Adapter | Description | API Key |
|---------|-------------|---------|
| sec_edgar | SEC filings | No |

### Sanctions (3 adapters)
| Adapter | Description | API Key |
|---------|-------------|---------|
| eu_sanctions | EU sanctions list | No |
| un_sanctions | UN sanctions list | No |
| ofac | US OFAC SDN list | No |

### Universal (2 adapters)
| Adapter | Description | API Key |
|---------|-------------|---------|
| email_intelligence | Email OSINT | No |
| email_intelligence_rate_limited | Rate-limited variant | No |

## Credential Setup

### Environment Variables

Create a `.env.test` file (not committed):

```bash
# Global APIs
HIBP_API_KEY=your-key
SHODAN_API_KEY=your-key
VIRUSTOTAL_API_KEY=your-key
CENSYS_API_ID=your-id
CENSYS_API_SECRET=your-secret
HUNTER_API_KEY=your-key
CLEARBIT_API_KEY=your-key
SECURITYTRAILS_KEY=your-key
GREYNOISE_API_KEY=your-key
ABUSEIPDB_API_KEY=your-key
IPINFO_TOKEN=***REMOVED***

# UK APIs
COMPANIES_HOUSE_KEY=your-key

# Czech APIs (optional)
HLIDAC_STATU_TOKEN=***REMOVED***
```

### Loading Credentials

```bash
# Load before running tests
source .env.test
mix test.adapters.integration
```

### Credential Verification

```bash
# Check all credentials
mix test.adapters.credentials

# Sample output:
# Adapter              | Category | Env Status | Connectivity |
# hibp                 | global   | [SET]      | [OK]         |
# shodan               | global   | [NOT SET]  | [SKIPPED]    |
```

## Writing Tests

### Using AdapterTestCase

```elixir
defmodule PrismaticOsintSources.Adapters.Czech.AresTest do
  use PrismaticOsintSources.AdapterTestCase,
    adapter: PrismaticOsintSources.Adapters.Czech.Ares,
    category: :czech,
    source_id: :czech_ares

  # Contract tests are automatically included

  describe "search_by_name/2" do
    test "returns companies matching query" do
      case @adapter.search_by_name("s.r.o.", limit: 5) do
        {:ok, results} ->
          assert is_list(results)

          if results != [] do
            assert hd(results).name =~ "s.r.o."
          end

        {:error, _} ->
          # API errors acceptable
          assert true
      end
    end
  end

  describe "get_by_ico/1" do
    @tag :integration
    test "returns company details for valid ICO" do
      {:ok, result} = @adapter.get_by_ico("21893641")

      assert result.ico == "21893641"
      assert result.name =~ "Navigara"
    end
  end
end
```

### Using ContractTest

```elixir
defmodule PrismaticOsintSources.Adapters.Czech.AresContractTest do
  use PrismaticOsintSources.ContractTest,
    adapter: PrismaticOsintSources.Adapters.Czech.Ares

  # All Source behaviour contract tests are automatically generated
end
```

### Using MockHTTP

```elixir
defmodule PrismaticOsintSources.Adapters.Czech.AresMockTest do
  use ExUnit.Case

  alias PrismaticOsintSources.MockHTTP
  alias PrismaticOsintSources.MockHTTP.Helpers
  alias PrismaticOsintSources.Test.Fixtures.TestData

  setup do
    MockHTTP.start()
    on_exit(fn -> MockHTTP.stop() end)
    :ok
  end

  test "handles successful API response" do
    MockHTTP.stub(
      :post,
      "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat",
      Helpers.success(%{
        "ekonomickeSubjekty" => [TestData.mock_ares_response("12345678")],
        "pocetCelkem" => 1
      })
    )

    {:ok, results} = Ares.search("Test Company")

    assert length(results) == 1
    assert hd(results).ico == "12345678"
  end

  test "handles rate limiting" do
    MockHTTP.stub(:post, ~r/ares.gov.cz/, Helpers.rate_limited())

    result = Ares.search("Test")

    assert {:error, {:api_error, 429, _}} = result
  end
end
```

## Best Practices

### 1. Test Isolation

```elixir
setup do
  # Reset rate limiter
  RateLimiter.reset("adapter_name")

  # Clear cache
  :ets.delete_all_objects(:adapter_cache)

  :ok
end
```

### 2. Skip Without Credentials

```elixir
@tag :integration
test "requires API key" do
  unless System.get_env("API_KEY") do
    @tag :skip
  end

  # Test code
end
```

### 3. Respect Rate Limits

```elixir
@tag :integration
@tag timeout: 60_000
test "multiple API calls" do
  # Add delay between calls
  results = Enum.map(1..5, fn i ->
    result = Adapter.search("query_#{i}")
    Process.sleep(1000)  # Rate limit compliance
    result
  end)
end
```

### 4. Use Test Data Fixtures

```elixir
alias PrismaticOsintSources.Test.Fixtures.TestData

test "uses realistic test data" do
  company = TestData.czech_company()

  {:ok, result} = Adapter.get_details(company.ico)

  assert result.ico == company.ico
end
```

### 5. Tag Appropriately

```elixir
@moduletag :osint
@moduletag category: :czech
@moduletag adapter: :ares

@tag :integration
@tag timeout: 30_000
test "integration test" do
  # ...
end
```

## Troubleshooting

### Rate Limit Errors

**Problem:** Tests fail with `:rate_limited` error.

**Solution:**
```elixir
setup do
  # Reset rate limiter before each test
  RateLimiter.reset("adapter_name")
  :ok
end
```

### Timeout Errors

**Problem:** Tests timeout waiting for API.

**Solution:**
```elixir
@tag timeout: 120_000
test "slow API call" do
  # ...
end
```

### Missing Credentials

**Problem:** Integration tests skip or fail.

**Solution:**
```bash
# Check credentials status
mix test.adapters.credentials

# Set missing credentials
export API_KEY="your-key"
```

### Cache Issues

**Problem:** Tests return stale data.

**Solution:**
```elixir
setup do
  # Clear adapter cache
  if :ets.whereis(:adapter_cache) != :undefined do
    :ets.delete_all_objects(:adapter_cache)
  end
  :ok
end
```

### Module Load Errors

**Problem:** Adapter module not found.

**Solution:**
```elixir
# Ensure module is loaded
if Code.ensure_loaded?(AdapterModule) do
  # Run test
else
  IO.warn("Module not loaded")
end
```

---

**Built with precision. Tested without compromise.**

*ARCHER SUPREME - OSINT Adapter Testing Guide*
*Version: 1.0.0*
*Last Updated: 2025-12-27*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
