# Mock Services Infrastructure for E2E Testing

**Version**: 1.0.0
**Status**: Production-Ready
**Mission**: ALPHA-103 Implementation Complete

---

## Overview

Comprehensive mock service infrastructure enabling fully isolated E2E testing without external dependencies. Supports mocking of all external APIs and services used by the Prismatic Platform.

## Architecture

### Core Components

1. **`MockServices`** - Central mock server managing all service mocks
2. **`OSINTMocks`** - OSINT API mocks (Shodan, Censys, VirusTotal, Czech APIs)
3. **`LLMMocks`** - LLM provider mocks (OpenAI, Anthropic, Ollama, LM Studio)
4. **`MCPMocks`** - MCP server mocks (Prismatic MCP, GitHub, PostgreSQL, Memory)
5. **`EmailMocks`** - Email service mocks (SMTP, SendGrid, Mailgun)

### Features

✅ **No External Dependencies** - Pure Elixir implementation, no network calls
✅ **Realistic Responses** - Match actual API formats and behaviors
✅ **Configurable Scenarios** - Success, errors, rate limiting, timeouts
✅ **Latency Injection** - Simulate real-world API response times
✅ **Request Logging** - Track and verify all API calls
✅ **Performance Simulation** - Rate limiting, circuit breakers
✅ **Integration Ready** - Works with existing E2E framework

---

## Quick Start

### 1. Basic Setup

```elixir
defmodule MyE2ETest do
  use PrismaticPlatform.E2ECase

  alias PrismaticPlatform.MockServices
  alias PrismaticPlatform.MockServices.OSINTMocks

  setup do
    # Start mock services
    {:ok, mock_server} = MockServices.start_link()

    # Configure mocks
    OSINTMocks.configure_shodan(scenario: :success, latency_ms: 100)
    OSINTMocks.configure_censys(scenario: :success)

    on_exit(fn -> MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  @tag :e2e
  test "OSINT investigation uses mocked APIs", %{mock_server: _server} do
    # Test will use mocked Shodan/Censys responses
    # No real API calls will be made
  end
end
```

### 2. Verify API Calls

```elixir
test "OSINT agent makes expected API calls" do
  # Configure mocks
  OSINTMocks.configure_shodan(scenario: :success)
  OSINTMocks.configure_virustotal(scenario: :success)

  # Run investigation
  Investigations.run_osint_investigation("8.8.8.8")

  # Verify API calls were made
  shodan_requests = OSINTMocks.shodan_requests()
  vt_requests = OSINTMocks.virustotal_requests()

  assert length(shodan_requests) == 1
  assert length(vt_requests) == 1

  # Verify request parameters
  [shodan_request] = shodan_requests
  assert shodan_request.path =~ "8.8.8.8"
end
```

### 3. Test Error Scenarios

```elixir
test "handles Shodan API rate limiting" do
  # Configure rate limit scenario
  OSINTMocks.configure_shodan(scenario: :rate_limited)

  # Run investigation
  result = Investigations.run_osint_investigation("8.8.8.8")

  # Verify graceful handling
  assert result.status == :retrying
  assert result.retry_after == 60
end

test "handles Shodan API timeout" do
  # Configure timeout scenario (35 second delay)
  OSINTMocks.configure_shodan(scenario: :timeout)

  # Run with timeout handler
  result = catch_exit(
    Investigations.run_osint_investigation("8.8.8.8", timeout: 5000)
  )

  # Verify timeout handling
  assert result == {:timeout, "Shodan API did not respond"}
end
```

---

## Available Mock Services

### OSINT APIs

#### Shodan

```elixir
# Configure
OSINTMocks.configure_shodan(
  scenario: :success,
  latency_ms: 100,
  response_data: %{
    ip_str: "8.8.8.8",
    org: "Google LLC",
    ports: [443, 80]
  }
)

# Simulate requests
{:ok, response} = OSINTMocks.shodan_host_lookup("8.8.8.8")
{:ok, response} = OSINTMocks.shodan_host_search("apache")

# Verify
requests = OSINTMocks.shodan_requests()
```

#### Censys

```elixir
# Configure
OSINTMocks.configure_censys(scenario: :success, latency_ms: 150)

# Simulate requests
{:ok, response} = OSINTMocks.censys_view("hosts", "8.8.8.8")
{:ok, response} = OSINTMocks.censys_search("hosts", "services.port:443")

# Verify
requests = OSINTMocks.censys_requests()
```

#### VirusTotal

```elixir
# Configure
OSINTMocks.configure_virustotal(
  scenario: :success,
  reputation: 100,
  malicious_count: 0
)

# Simulate requests
{:ok, response} = OSINTMocks.virustotal_file_report("file_hash_123")
{:ok, response} = OSINTMocks.virustotal_url_report("url_id_456")

# Verify
requests = OSINTMocks.virustotal_requests()
```

#### Czech APIs (ARES, Justice, ISIR)

```elixir
# Configure all Czech APIs
OSINTMocks.configure_ares(scenario: :success)
OSINTMocks.configure_justice(scenario: :success)
OSINTMocks.configure_isir(scenario: :success)

# Simulate requests
{:ok, response} = OSINTMocks.ares_economic_subject("12345678")
{:ok, response} = OSINTMocks.justice_case_lookup("24 C 123/2024")
{:ok, response} = OSINTMocks.isir_case_lookup("MSPH 12 INS 4567/2024")
```

### LLM Providers

#### OpenAI

```elixir
# Configure
LLMMocks.configure_openai(
  scenario: :success,
  model: "gpt-4",
  response_content: "Custom AI response",
  latency_ms: 200
)

# Simulate requests
{:ok, response} = LLMMocks.openai_chat_completion([
  %{role: "user", content: "Hello"}
])

# Verify token usage
assert response.usage.total_tokens > 0
```

#### Anthropic Claude

```elixir
# Configure
LLMMocks.configure_anthropic(
  scenario: :success,
  model: "claude-3-5-sonnet-20241022",
  response_content: "Claude's response",
  stream: false
)

# Simulate requests
{:ok, response} = LLMMocks.anthropic_messages([
  %{role: "user", content: "Analyze this"}
])
```

#### Ollama & LM Studio

```elixir
# Configure local models
LLMMocks.configure_ollama(model: "llama3.2:latest")
LLMMocks.configure_lm_studio(model: "local-model")

# Simulate requests
{:ok, response} = LLMMocks.ollama_chat("llama3.2:latest", messages)
{:ok, response} = LLMMocks.lm_studio_chat_completion(messages)
```

### MCP Servers

#### Prismatic MCP

```elixir
# Configure
MCPMocks.configure_prismatic_mcp(
  scenario: :success,
  tools: ["blackboard.get", "blackboard.put", "blackboard.query"],
  latency_ms: 50
)

# Simulate requests
{:ok, tools} = MCPMocks.prismatic_mcp_list_tools()
{:ok, result} = MCPMocks.prismatic_mcp_call("blackboard.get", %{
  frame: "test_frame",
  key: "test_key"
})
```

#### GitHub MCP

```elixir
# Configure
MCPMocks.configure_github_mcp(scenario: :success)

# Simulate requests
{:ok, issue} = MCPMocks.github_mcp_create_issue(
  "owner/repo",
  "Bug: Something broke",
  "Detailed description"
)

# Verify
requests = MCPMocks.github_mcp_requests()
```

#### PostgreSQL MCP

```elixir
# Configure
MCPMocks.configure_postgres_mcp(scenario: :success)

# Simulate requests
{:ok, result} = MCPMocks.postgres_mcp_query(
  "SELECT * FROM users WHERE email = $1",
  ["test@example.com"]
)

assert result.rowCount == 1
```

#### Memory MCP

```elixir
# Configure
MCPMocks.configure_memory_mcp(scenario: :success)

# Simulate requests
{:ok, memory} = MCPMocks.memory_mcp_store("Important fact", %{source: "test"})
{:ok, results} = MCPMocks.memory_mcp_search("Important fact")

assert length(results.memories) > 0
```

### Email Services

#### SMTP

```elixir
# Configure
EmailMocks.configure_smtp(
  scenario: :success,
  delivery_status: :delivered
)

# Simulate send
{:ok, response} = EmailMocks.smtp_send(%{
  to: "recipient@example.com",
  subject: "Test",
  body: "Test email"
})

assert response.messageId
```

#### SendGrid

```elixir
# Configure
EmailMocks.configure_sendgrid(
  scenario: :success,
  delivery_status: :queued
)

# Simulate send
{:ok, response} = EmailMocks.sendgrid_send(email)

# Simulate webhook
{:ok, event} = EmailMocks.sendgrid_webhook_event(
  "delivered",
  response.message_id
)
```

#### Mailgun

```elixir
# Configure
EmailMocks.configure_mailgun(scenario: :success)

# Simulate send
{:ok, response} = EmailMocks.mailgun_send(email)

# Simulate webhook
{:ok, event} = EmailMocks.mailgun_webhook_event("delivered", response.id)
```

---

## Response Scenarios

### Success (`:success`)

Normal API response with realistic data.

```elixir
MockServices.configure(:shodan, scenario: :success)
# Returns: {:ok, %{status: 200, body: "..."}}
```

### Rate Limited (`:rate_limited`)

HTTP 429 with retry headers.

```elixir
MockServices.configure(:shodan, scenario: :rate_limited)
# Returns: {:ok, %{status: 429, headers: [{"retry-after", "60"}], ...}}
```

### Timeout (`:timeout`)

Delayed response beyond typical client timeout.

```elixir
MockServices.configure(:shodan, scenario: :timeout)
# Sleeps for 35 seconds, then returns: {:error, :timeout}
```

### Server Error (`:server_error`)

HTTP 500/503 server errors.

```elixir
MockServices.configure(:shodan, scenario: :server_error)
# Returns: {:ok, %{status: 503, body: "Service temporarily unavailable"}}
```

### Auth Error (`:auth_error`)

HTTP 401/403 authentication failures.

```elixir
MockServices.configure(:shodan, scenario: :auth_error)
# Returns: {:ok, %{status: 401, body: "Invalid or expired API key"}}
```

### Invalid Data (`:invalid_data`)

Malformed response bodies.

```elixir
MockServices.configure(:shodan, scenario: :invalid_data)
# Returns: {:ok, %{status: 200, body: "invalid json {"}}
```

---

## Performance Testing

### Latency Injection

Simulate real-world API response times:

```elixir
# Fast API (50ms)
OSINTMocks.configure_shodan(latency_ms: 50)

# Slow API (500ms)
OSINTMocks.configure_censys(latency_ms: 500)

# Very slow API (2000ms)
LLMMocks.configure_openai(latency_ms: 2000)
```

### Concurrent Request Testing

```elixir
test "handles concurrent OSINT requests" do
  OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

  # Run 10 concurrent investigations
  tasks = for i <- 1..10 do
    Task.async(fn ->
      Investigations.run_osint_investigation("8.8.8.#{i}")
    end)
  end

  results = Task.await_many(tasks, 10_000)

  # Verify all succeeded
  assert Enum.all?(results, fn r -> r.status == :completed end)

  # Verify request count
  assert length(OSINTMocks.shodan_requests()) == 10
end
```

### Circuit Breaker Testing

```elixir
test "circuit breaker opens after repeated failures" do
  # Configure intermittent failures
  OSINTMocks.configure_shodan(scenario: :server_error)

  # Make multiple requests (will fail)
  for _ <- 1..5 do
    Investigations.run_osint_investigation("8.8.8.8")
  end

  # Verify circuit breaker opened
  assert CircuitBreaker.state(:shodan) == :open
end
```

---

## Bulk Configuration

### Configure All Services

```elixir
# Configure all OSINT APIs
OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)

# Configure all LLM providers
LLMMocks.configure_all_llm(
  scenario: :success,
  latency_ms: 200,
  response_content: "Test response"
)

# Configure all MCP servers
MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

# Configure all email services
EmailMocks.configure_all_email(scenario: :success)
```

### Clear All Requests

```elixir
# Clear specific service
MockServices.clear_requests(:shodan)

# Clear all requests
MockServices.clear_requests(:all)

# Clear by category
OSINTMocks.clear_all_osint_requests()
LLMMocks.clear_all_llm_requests()
MCPMocks.clear_all_mcp_requests()
EmailMocks.clear_all_email_requests()
```

---

## Integration with E2E Framework

### Automatic Setup in E2ECase

Add to `test/support/e2e_case.ex`:

```elixir
setup tags do
  # ... existing setup ...

  # Start mock services if requested
  if tags[:mock_services] do
    {:ok, mock_server} = MockServices.start_link()

    # Configure based on tags
    services = List.wrap(tags[:mock_services])

    Enum.each(services, fn service ->
      case service do
        :osint -> OSINTMocks.configure_all_osint(scenario: :success)
        :llm -> LLMMocks.configure_all_llm(scenario: :success)
        :mcp -> MCPMocks.configure_all_mcp(scenario: :success)
        :email -> EmailMocks.configure_all_email(scenario: :success)
        :all -> configure_all_mocks()
      end
    end)

    on_exit(fn -> MockServices.stop(mock_server) end)

    Map.put(metadata, :mock_server, mock_server)
  else
    metadata
  end
end
```

### Use in Tests

```elixir
@tag :e2e
@tag mock_services: [:osint, :llm]
test "investigation with mocked services", %{session: session} do
  # OSINT and LLM APIs are automatically mocked
  session
  |> visit("/investigations/new")
  |> fill_form("#investigation-form", %{identifier: "test@example.com"})
  |> click_button("Create Investigation")
  |> assert_text_visible("Investigation completed")
end
```

---

## CI/CD Integration

### Run E2E Tests with Mocks

```bash
# Run all E2E tests (mocks enabled automatically)
mix test.e2e

# Run specific E2E test file
mix test test/e2e/investigations_e2e_test.exs

# Run with visible browser
WALLABY_HEADLESS=false mix test.e2e

# Run in CI (headless + screenshots on failure)
CI=true mix test.e2e
```

### GitLab CI Configuration

```yaml
e2e_tests:
  stage: test
  script:
    - mix deps.get
    - mix compile
    - mix test.e2e --max-cases 1
  artifacts:
    when: on_failure
    paths:
      - tmp/wallaby_screenshots/
```

---

## Best Practices

### ✅ DO

- ✅ **Configure mocks in `setup` blocks** - Ensures clean state for each test
- ✅ **Use realistic response data** - Matches actual API formats
- ✅ **Verify request parameters** - Assert correct API calls were made
- ✅ **Test error scenarios** - Rate limiting, timeouts, server errors
- ✅ **Clear requests between tests** - Use `on_exit` or `clear_requests`
- ✅ **Use latency injection** - Simulate realistic API response times

### ❌ DON'T

- ❌ **Don't use real API keys in tests** - Always use mocks
- ❌ **Don't make real network calls** - CI will fail without mocks
- ❌ **Don't hardcode response data** - Use fixtures or generators
- ❌ **Don't forget to stop mock server** - Use `on_exit` cleanup
- ❌ **Don't test mock implementation** - Test your code, not mocks

---

## Troubleshooting

### Mock Server Not Starting

```elixir
# Check if server already running
Process.whereis(PrismaticPlatform.MockServices)

# Stop existing server
MockServices.stop()

# Restart
{:ok, _} = MockServices.start_link()
```

### Requests Not Being Recorded

```elixir
# Verify logging is enabled
MockServices.configure(:shodan, scenario: :success)

# Check requests
requests = MockServices.get_requests(:shodan)
IO.inspect(requests, label: "Shodan Requests")
```

### Timeout Not Working

```elixir
# Timeout scenario sleeps for 35 seconds
# Ensure your test timeout is long enough:

@tag timeout: 60_000  # 60 seconds
test "handles API timeout" do
  OSINTMocks.configure_shodan(scenario: :timeout)
  # ...
end
```

---

## File Structure

```
test/support/mock_services/
├── README.md                    # This file
├── mock_services.ex             # Core mock server
├── osint_mocks.ex               # OSINT API mocks
├── llm_mocks.ex                 # LLM provider mocks
├── mcp_mocks.ex                 # MCP server mocks
└── email_mocks.ex               # Email service mocks
```

---

## Next Steps

1. **Add Fixture Loading** - Load realistic mock data from YAML fixtures
2. **Add Streaming Support** - Implement SSE/streaming for LLM providers
3. **Add Webhook Simulator** - Simulate webhook callbacks (SendGrid, Mailgun)
4. **Add Metrics Tracking** - Track mock service usage and performance
5. **Add Request Matching** - Advanced request parameter validation

---

## Deliverables (ALPHA-103)

✅ **Mock Service Framework** - Core infrastructure complete
✅ **OSINT API Mocks** - 6 services (Shodan, Censys, VT, ARES, Justice, ISIR)
✅ **LLM Provider Mocks** - 4 providers (OpenAI, Anthropic, Ollama, LM Studio)
✅ **MCP Server Mocks** - 4 servers (Prismatic, GitHub, PostgreSQL, Memory)
✅ **Email Service Mocks** - 3 services (SMTP, SendGrid, Mailgun)
✅ **Performance Simulation** - Latency injection, rate limiting, timeouts
✅ **Integration Ready** - Works with existing E2E framework
✅ **Documentation Complete** - Comprehensive usage guide and examples

---

**Mission**: ALPHA-103 Complete ✅
**Quality**: Production-Ready
**Coverage**: All external dependencies mocked

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
