defmodule PrismaticVisitorIntelligence.TestHelpers do
  @moduledoc """
  Common test helper functions for visitor intelligence tests.

  Provides utilities for test data generation, table setup/cleanup,
  and common test operations.
  """

  # import ExUnit.Assertions  # Unused - tests use assertions directly
  import ExUnit.Callbacks, only: [on_exit: 1]

  alias PrismaticVisitorIntelligence.Schemas.VisitorEvent

  @doc """
  Ensures Cache GenServer is started (idempotent).

  Safe to call multiple times - checks if Cache is already running before attempting to start.
  Used in test_helper.exs to start Cache once for all tests.
  """
  def ensure_cache_started do
    case Process.whereis(PrismaticVisitorIntelligence.Cache) do
      nil ->
        # Cache not running, start it
        {:ok, _pid} = PrismaticVisitorIntelligence.Cache.start_link([])
        :ok

      _pid ->
        # Cache already running, do nothing
        :ok
    end
  end

  @doc """
  Sets up test ETS tables for caching.
  """
  def setup_test_tables do
    # Ensure cache tables exist - only create if not already created
    tables = [
      :visitor_sessions,
      :visitor_intelligence,
      :visitor_enrichment_cache,
      :company_profiles,
      :ipinfo_cache,
      :test
    ]

    Enum.each(tables, fn table ->
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])
      end
    end)

    :ok
  end

  @doc """
  Cleans up test data from ETS tables.
  """
  def cleanup_test_tables do
    # Clear cache tables
    [
      :visitor_sessions,
      :visitor_intelligence,
      :visitor_enrichment_cache,
      :company_profiles,
      :ipinfo_cache,
      :test
    ]
    |> Enum.each(fn table ->
      if :ets.whereis(table) != :undefined do
        :ets.delete_all_objects(table)
      end
    end)

    :ok
  end

  @doc """
  Generates a random string of specified length.
  """
  def random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.url_encode64()
    |> binary_part(0, length)
  end

  @doc """
  Generates a random IP address.
  """
  def random_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  @doc """
  Builds a test visitor event with default values.
  """
  def build_event(attrs \\ %{}) do
    defaults = %{
      session_id: "test_" <> random_string(12),
      visitor_fingerprint: "fp_" <> random_string(16),
      ip_address: random_ip(),
      user_agent: "Mozilla/5.0 Test Browser",
      page_url: "/test",
      referrer: nil,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }

    Map.merge(defaults, attrs)
    |> then(fn data ->
      struct(VisitorEvent, data)
    end)
  end

  @doc """
  Builds a test visitor session with default values.
  """
  def build_session(attrs \\ %{}) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

    defaults = %{
      session_id: "sess_" <> random_string(12),
      fingerprint: "fp_" <> random_string(16),
      ip_address: random_ip(),
      user_agent: random_user_agent(),
      device_type: "desktop",
      first_seen_at: now,
      last_activity_at: now,
      page_views: 0,
      total_duration_ms: 0,
      engagement_score: 0.0,
      intent_score: 0.0,
      is_active: true,
      metadata: %{}
    }

    merged = Map.merge(defaults, attrs)
    struct(PrismaticVisitorIntelligence.Schemas.VisitorSession, merged)
  end

  @doc """
  Builds a test company profile with default values.
  """
  def build_company(attrs \\ %{}) do
    defaults = %{
      company_id: "comp_" <> random_string(12),
      domain: "company-#{random_string(6)}.com",
      name: "Test Company #{:rand.uniform(1000)}",
      industry: "Technology",
      employee_count: Enum.random([50, 100, 500, 1000]),
      revenue_range: "$10M-$50M",
      lead_score: 0.5,
      technologies: [],
      metadata: %{}
    }

    merged = Map.merge(defaults, attrs)
    struct(PrismaticVisitorIntelligence.Schemas.CompanyProfile, merged)
  end

  @doc """
  Builds multiple test events.
  """
  def build_events(count, attrs \\ %{}) do
    for i <- 1..count do
      attrs
      |> Map.put(:session_id, "test_#{i}_" <> random_string(8))
      |> build_event()
    end
  end

  @doc """
  Waits for asynchronous operations to complete.
  """
  def wait_for_async(timeout \\ 100) do
    Process.sleep(timeout)
  end

  @doc """
  Generates random page paths for testing.
  """
  def random_pages(count \\ 5) do
    pages = [
      "/",
      "/features",
      "/pricing",
      "/demo",
      "/contact",
      "/docs",
      "/api",
      "/blog",
      "/about",
      "/careers",
      "/enterprise",
      "/solutions",
      "/case-studies",
      "/resources",
      "/support",
      "/login",
      "/signup",
      "/dashboard",
      "/settings",
      "/integrations"
    ]

    Enum.take_random(pages, count)
  end

  @doc """
  Generates a random user agent string.
  """
  def random_user_agent do
    agents = [
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
      "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15",
      "Mozilla/5.0 (iPad; CPU OS 14_0 like Mac OS X) AppleWebKit/605.1.15",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36",
      "Mozilla/5.0 (Android 11; Mobile; rv:89.0) Gecko/89.0 Firefox/89.0"
    ]

    Enum.random(agents)
  end

  @doc """
  Generates random company data for testing.
  """
  def random_company_data do
    %{
      domain: "company-#{random_string(6)}.com",
      name: "Test Company #{:rand.uniform(1000)}",
      industry: Enum.random(["Technology", "Finance", "Healthcare", "Retail", "Manufacturing"]),
      employee_count: Enum.random([10, 50, 100, 500, 1000, 5000]),
      annual_revenue: :rand.uniform(100_000_000),
      headquarters: Enum.random(["San Francisco, CA", "New York, NY", "Austin, TX", "Seattle, WA"])
    }
  end

  @doc """
  Simulates a user browsing session.
  """
  def simulate_browsing_session(_session_id, page_count \\ 5) do
    pages = random_pages(page_count)

    Enum.reduce(pages, %{pages_visited: [], page_views: 0}, fn page, acc ->
      Process.sleep(:rand.uniform(100))

      %{
        pages_visited: acc.pages_visited ++ [page],
        page_views: acc.page_views + 1,
        current_page: page,
        time_on_site_seconds: acc.page_views * 30
      }
    end)
  end

  @doc """
  Creates a mock HTTP response for testing.
  """
  def mock_http_response(status_code, body) do
    %HTTPoison.Response{
      status_code: status_code,
      body: body,
      headers: [{"content-type", "application/json"}]
    }
  end

  @doc """
  Asserts that a value is within a percentage range of expected.
  """
  def assert_within_range(actual, expected, tolerance_percent) do
    tolerance = expected * (tolerance_percent / 100)
    min = expected - tolerance
    max = expected + tolerance

    unless actual >= min and actual <= max do
      raise ExUnit.AssertionError,
        message: "Expected #{actual} to be within #{tolerance_percent}% of #{expected} (#{min}..#{max})"
    end
  end

  @doc """
  Measures the execution time of a function.
  """
  def measure_time(fun) do
    {time_micros, result} = :timer.tc(fun)
    {time_micros / 1000, result}  # Return milliseconds
  end

  @doc """
  Generates test telemetry events.
  """
  def emit_test_telemetry(event_name, measurements, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :test, event_name],
      measurements,
      metadata
    )
  end

  @doc """
  Creates a test bypass server for mocking HTTP endpoints.
  """
  def create_bypass do
    bypass = Bypass.open()

    on_exit(fn ->
      Bypass.verify_expectations!(bypass)
    end)

    bypass
  end

  @doc """
  Sets up PubSub subscriptions for testing.
  """
  def subscribe_to_topics(topics) when is_list(topics) do
    Enum.each(topics, fn topic ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)
  end

  @doc """
  Waits for a PubSub message with timeout.
  """
  def assert_pubsub_receive(pattern, timeout \\ 1000) do
    receive do
      message ->
        case message do
          ^pattern -> message
          _ -> raise ExUnit.AssertionError, message: "Received unexpected message: #{inspect(message)}"
        end
    after
      timeout ->
        raise ExUnit.AssertionError,
          message: "Did not receive expected message matching #{inspect(pattern)} within #{timeout}ms"
    end
  end

  @doc """
  Generates random visitor behavior patterns.
  """
  def random_behavior_pattern do
    Enum.random([
      %{
        type: "technical",
        pages: ["/docs", "/api", "/developers", "/github"],
        likely_role: "developer"
      },
      %{
        type: "business",
        pages: ["/pricing", "/roi", "/case-studies", "/contact/sales"],
        likely_role: "decision_maker"
      },
      %{
        type: "research",
        pages: ["/features", "/comparisons", "/reviews", "/faq"],
        likely_role: "researcher"
      },
      %{
        type: "support",
        pages: ["/help", "/support", "/documentation", "/community"],
        likely_role: "existing_customer"
      }
    ])
  end

  @doc """
  Validates that a struct has expected fields.
  """
  def assert_valid_struct(struct, expected_fields) do
    Enum.each(expected_fields, fn field ->
      value = Map.get(struct, field)

      unless value != nil do
        raise ExUnit.AssertionError,
          message: "Expected struct to have field #{inspect(field)}, but it was nil"
      end
    end)
  end

  @doc """
  Creates test data with relationships.
  """
  def setup_related_test_data do
    company = random_company_data()

    sessions = for i <- 1..5 do
      %{
        session_id: "related_#{i}_" <> random_string(8),
        ip_address: random_ip(),
        company_domain: company.domain,
        company_name: company.name
      }
    end

    {company, sessions}
  end

  @doc """
  Cleans up database test data.
  """
  def cleanup_database do
    # This would clean up test data from database
    # Implementation depends on your database setup
    :ok
  end

  @doc """
  Retries a function until it succeeds or times out.
  """
  def retry_until_success(fun, max_attempts \\ 10, delay \\ 100) do
    Enum.reduce_while(1..max_attempts, {:error, :max_attempts}, fn attempt, _acc ->
      case fun.() do
        {:ok, _} = success ->
          {:halt, success}

        {:error, _} when attempt < max_attempts ->
          Process.sleep(delay)
          {:cont, {:error, :retrying}}

        error ->
          {:halt, error}
      end
    end)
  end
end