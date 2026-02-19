defmodule PrismaticWeb.PropertyGenerators do
  @moduledoc """
  StreamData generators for property-based testing of Prismatic Platform routes.

  This module provides generators for creating random test data that conforms
  to expected formats and constraints for routes, parameters, and payloads.

  ## Usage

      use ExUnitProperties
      import PrismaticWeb.PropertyGenerators

      property "route handles random valid inputs" do
        check all path <- valid_route_path(),
                  params <- query_parameters(),
                  max_runs: 100 do
          conn = get(build_conn(), path, params)
          assert conn.status in 200..299
        end
      end

  """

  import StreamData

  # ============================================================================
  # Route Paths
  # ============================================================================

  @doc """
  Generates valid route paths from the application router.

  ## Examples

      iex> Enum.take(valid_route_path(), 3)
      ["/dashboard", "/osint", "/adapters"]

  """
  def valid_route_path do
    member_of([
      "/",
      "/dashboard",
      "/blackboard",
      "/blackboard/frames",
      "/blackboard/docs",
      "/llm",
      "/llm/hub",
      "/ide",
      "/adapters",
      "/migrations",
      "/system/cpu",
      "/system/memory",
      "/system/storage",
      "/analytics/operations",
      "/analytics/latency",
      "/osint",
      "/osint/reports",
      "/osint/graph",
      "/osint/analyze",
      "/osint/email",
      "/investigations",
      "/hub/dd",
      "/enterprise",
      "/enterprise/financial",
      "/enterprise/revenue",
      "/api/health",
      "/api/metrics",
      "/api/adapters"
    ])
  end

  @doc """
  Generates parameterized route paths with random IDs.

  ## Examples

      iex> Enum.take(parameterized_route_path(), 3)
      ["/adapters/abc123", "/osint/reports/xyz789", "/llm/society/society-456"]

  """
  def parameterized_route_path do
    [
      tuple({constant("/adapters/"), uuid_string()}),
      tuple({constant("/osint/reports/"), uuid_string()}),
      tuple({constant("/osint/investigate/"), uuid_string()}),
      tuple({constant("/llm/society/"), uuid_string()}),
      tuple({constant("/llm/agent/"), uuid_string()}),
      tuple({constant("/llm/conversation/"), uuid_string()}),
      tuple({constant("/investigations/"), uuid_string()}),
      tuple({constant("/hub/dd/"), uuid_string()}),
      tuple({constant("/enterprise/financial/"), uuid_string()})
    ]
    |> one_of()
    |> map(fn {prefix, id} -> prefix <> id end)
  end

  @doc """
  Generates invalid route paths that should return 404.

  ## Examples

      iex> Enum.take(invalid_route_path(), 3)
      ["/nonexistent", "/api/invalid/route", "/../../etc/passwd"]

  """
  def invalid_route_path do
    one_of([
      constant("/nonexistent"),
      constant("/api/invalid/route"),
      constant("/admin/secret"),
      constant("/../../../etc/passwd"),
      constant("/%2e%2e%2f%2e%2e%2f"),
      :alphanumeric
      |> string(min_length: 1, max_length: 50)
      |> map(fn s -> "/" <> s end)
    ])
  end

  # ============================================================================
  # Query Parameters
  # ============================================================================

  @doc """
  Generates random query parameters for API requests.

  ## Examples

      iex> Enum.take(query_parameters(), 3)
      [%{}, %{"page" => "1"}, %{"filter" => "active", "limit" => "10"}]

  """
  def query_parameters do
    one_of([
      constant(%{}),
      map_of(query_param_key(), query_param_value(), max_length: 5)
    ])
  end

  defp query_param_key do
    member_of([
      "page",
      "limit",
      "offset",
      "sort",
      "order",
      "filter",
      "search",
      "q",
      "type",
      "status",
      "category",
      "tag",
      "from",
      "to",
      "date",
      "format"
    ])
  end

  defp query_param_value do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 50),
      1..1000 |> integer() |> map(&Integer.to_string/1),
      member_of(["true", "false", "asc", "desc", "json", "xml"])
    ])
  end

  @doc """
  Generates malformed query parameters for testing edge cases.
  """
  def malformed_query_parameters do
    one_of([
      constant(%{"page" => "not_a_number"}),
      constant(%{"limit" => "-1"}),
      constant(%{"offset" => "999999999999999"}),
      constant(%{"sort" => "'; DROP TABLE users; --"}),
      constant(%{"filter" => "<script>alert('xss')</script>"}),
      map_of(
        string(:alphanumeric, min_length: 1, max_length: 20),
        string(:printable, min_length: 0, max_length: 1000),
        max_length: 10
      )
    ])
  end

  # ============================================================================
  # Request Headers
  # ============================================================================

  @doc """
  Generates common HTTP request headers.
  """
  def request_headers do
    one_of([
      constant([]),
      constant([{"content-type", "application/json"}]),
      constant([{"accept", "application/json"}]),
      constant([
        {"content-type", "application/json"},
        {"accept", "application/json"},
        {"user-agent", "PrismaticTest/1.0"}
      ])
    ])
  end

  @doc """
  Generates authentication headers.
  """
  def auth_headers do
    one_of([
      constant([]),
      {constant("authorization"), bearer_token()}
      |> tuple()
      |> map(fn header -> [header] end),
      {constant("x-api-key"), api_key()}
      |> tuple()
      |> map(fn header -> [header] end)
    ])
  end

  defp bearer_token do
    :alphanumeric
    |> string(length: 32)
    |> map(fn token -> "Bearer " <> token end)
  end

  defp api_key do
    string(:alphanumeric, length: 40)
  end

  # ============================================================================
  # JSON Payloads
  # ============================================================================

  @doc """
  Generates valid JSON payloads for API requests.
  """
  def json_payload do
    one_of([
      osint_report_payload(),
      investigation_payload(),
      adapter_config_payload(),
      llm_message_payload()
    ])
  end

  defp osint_report_payload do
    fixed_map(%{
      "title" => string(:alphanumeric, min_length: 5, max_length: 100),
      "analyst" => email_address(),
      "investigation_type" => member_of(["security_assessment", "due_diligence", "threat_intel"]),
      "summary" => string(:printable, min_length: 10, max_length: 500),
      "classification" => member_of(["unclassified", "confidential", "secret"]),
      "priority" => member_of(["low", "medium", "high", "critical"])
    })
  end

  defp investigation_payload do
    fixed_map(%{
      "target" => string(:alphanumeric, min_length: 3, max_length: 50),
      "type" => member_of(["legal", "comprehensive", "profile", "email"]),
      "scope" => member_of(["basic", "detailed", "comprehensive"]),
      "sources" => list_of(string(:alphanumeric, min_length: 3, max_length: 20), max_length: 5)
    })
  end

  defp adapter_config_payload do
    fixed_map(%{
      "name" => string(:alphanumeric, min_length: 3, max_length: 30),
      "type" => member_of(["ets", "postgresql", "meilisearch", "redis"]),
      "config" =>
        map_of(
          string(:alphanumeric, min_length: 1, max_length: 20),
          one_of([string(:printable), integer(), boolean()]),
          max_length: 5
        )
    })
  end

  defp llm_message_payload do
    fixed_map(%{
      "content" => string(:printable, min_length: 1, max_length: 1000),
      "role" => member_of(["user", "assistant", "system"]),
      "conversation_id" => uuid_string()
    })
  end

  @doc """
  Generates malformed JSON payloads for testing validation.
  """
  def malformed_json_payload do
    one_of([
      constant(%{}),
      constant(%{"invalid_key" => "value"}),
      constant(%{"title" => nil}),
      constant(%{"title" => ""}),
      constant(%{"title" => String.duplicate("a", 10_000)}),
      map_of(
        string(:printable, min_length: 1, max_length: 50),
        one_of([
          constant(nil),
          string(:printable, min_length: 0, max_length: 100),
          integer(-1_000_000..1_000_000),
          boolean()
        ]),
        max_length: 10
      )
    ])
  end

  # ============================================================================
  # LiveView Events
  # ============================================================================

  @doc """
  Generates LiveView event names and payloads.
  """
  def live_view_event do
    tuple({
      event_name(),
      event_payload()
    })
  end

  defp event_name do
    member_of([
      "search",
      "filter",
      "sort",
      "paginate",
      "create",
      "update",
      "delete",
      "refresh",
      "toggle",
      "submit",
      "cancel"
    ])
  end

  defp event_payload do
    one_of([
      constant(%{}),
      fixed_map(%{"id" => uuid_string()}),
      fixed_map(%{"query" => string(:alphanumeric, max_length: 100)}),
      fixed_map(%{"page" => integer(1..100)}),
      fixed_map(%{"value" => boolean()})
    ])
  end

  # ============================================================================
  # Identifiers
  # ============================================================================

  @doc """
  Generates UUID-format strings.
  """
  def uuid_string do
    {
      string(:alphanumeric, length: 8),
      string(:alphanumeric, length: 4),
      string(:alphanumeric, length: 4),
      string(:alphanumeric, length: 4),
      string(:alphanumeric, length: 12)
    }
    |> tuple()
    |> map(fn {a, b, c, d, e} ->
      "#{a}-#{b}-#{c}-#{d}-#{e}"
    end)
  end

  @doc """
  Generates email addresses.
  """
  def email_address do
    {
      string(:alphanumeric, min_length: 1, max_length: 20),
      domain_name()
    }
    |> tuple()
    |> map(fn {local, domain} -> "#{local}@#{domain}" end)
  end

  defp domain_name do
    {
      string(:alphanumeric, min_length: 1, max_length: 20),
      member_of(["com", "org", "net", "io", "cz", "eu"])
    }
    |> tuple()
    |> map(fn {name, tld} -> "#{name}.#{tld}" end)
  end

  # ============================================================================
  # Date/Time
  # ============================================================================

  @doc """
  Generates ISO 8601 date-time strings.
  """
  def iso8601_datetime do
    {
      integer(2020..2025),
      integer(1..12),
      integer(1..28),
      integer(0..23),
      integer(0..59),
      integer(0..59)
    }
    |> tuple()
    |> map(fn {year, month, day, hour, min, sec} ->
      date = Date.new!(year, month, day)
      time = Time.new!(hour, min, sec)
      datetime = DateTime.new!(date, time, "Etc/UTC")
      DateTime.to_iso8601(datetime)
    end)
  end

  # ============================================================================
  # Business Domain
  # ============================================================================

  @doc """
  Generates OSINT investigation types.
  """
  def investigation_type do
    member_of([
      "legal",
      "comprehensive",
      "profile",
      "email",
      "domain",
      "ip",
      "phone",
      "social",
      "darkweb"
    ])
  end

  @doc """
  Generates adapter types.
  """
  def adapter_type do
    member_of(["ets", "postgresql", "meilisearch", "kuzudb", "redis"])
  end

  @doc """
  Generates LLM provider types.
  """
  def llm_provider do
    member_of(["openai", "anthropic", "ollama", "lm_studio"])
  end

  @doc """
  Generates system health status.
  """
  def health_status do
    member_of(["healthy", "degraded", "down", "unknown"])
  end
end
