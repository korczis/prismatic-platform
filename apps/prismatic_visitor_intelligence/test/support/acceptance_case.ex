defmodule PrismaticVisitorIntelligence.AcceptanceCase do
  @moduledoc """
  Base module for E2E acceptance tests using Wallaby browser automation.

  Provides utilities for browser-based testing, mock API servers,
  and performance monitoring.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use ExUnit.Case, async: false
      import Wallaby.Browser
      import Wallaby.Query

      import PrismaticVisitorIntelligence.AcceptanceCase
      import PrismaticVisitorIntelligence.TestHelpers
      import PrismaticVisitorIntelligence.MockAPIServers

      alias PrismaticVisitorIntelligence.{
        Pipeline,
        Analytics,
        Tracker,
        API
      }

      alias Wallaby.Query

      # Helper functions for common assertions
      def assert_visitor_badge(session, type) when type in [:green, :yellow, :gray] do
        color = case type do
          :green -> "bg-green-500"
          :yellow -> "bg-yellow-500"
          :gray -> "bg-gray-500"
        end

        session
        |> assert_has(Query.css("[data-test='visitor-badge'].#{color}"))
      end

      def assert_confidence_score(session, score) when is_float(score) do
        formatted = :io_lib.format("~.2f", [score]) |> to_string()

        session
        |> assert_has(Query.css("[data-test='confidence-score']", text: formatted))
      end

      def assert_api_response_time(response_time, max_ms \\ 500) do
        assert response_time < max_ms,
          "API response time #{response_time}ms exceeds maximum #{max_ms}ms"
      end

      def measure_performance(fun) do
        {time_us, result} = :timer.tc(fun)
        {div(time_us, 1000), result}
      end
    end
  end

  setup tags do
    # Set up database sandbox
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

    unless Map.get(tags, :async) do
      Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, {:shared, self()})
    end

    # Start mock API servers for external services
    {:ok, hunter_port} = start_mock_hunter_api()
    {:ok, pdl_port} = start_mock_pdl_api()
    {:ok, lusha_port} = start_mock_lusha_api()

    # Configure application to use mock APIs
    Application.put_env(:prismatic_visitor_intelligence, :hunter_api_url, "http://localhost:#{hunter_port}")
    Application.put_env(:prismatic_visitor_intelligence, :pdl_api_url, "http://localhost:#{pdl_port}")
    Application.put_env(:prismatic_visitor_intelligence, :lusha_api_url, "http://localhost:#{lusha_port}")

    # Start Chrome/Firefox driver (configured via config)
    {:ok, session} = Wallaby.start_session()

    # Clean up visitor data
    cleanup_visitor_data()

    # Set up test customer with API key
    customer_id = setup_test_customer()
    api_key = generate_api_key(customer_id)

    on_exit(fn ->
      # Stop mock servers
      stop_mock_server(:hunter)
      stop_mock_server(:pdl)
      stop_mock_server(:lusha)

      # Clean up visitor data
      cleanup_visitor_data()
    end)

    %{
      session: session,
      customer_id: customer_id,
      api_key: api_key,
      mock_ports: %{
        hunter: hunter_port,
        pdl: pdl_port,
        lusha: lusha_port
      }
    }
  end

  # Mock API Server Management

  defp start_mock_hunter_api do
    PrismaticVisitorIntelligence.MockAPIServers.start_hunter()
  end

  defp start_mock_pdl_api do
    PrismaticVisitorIntelligence.MockAPIServers.start_pdl()
  end

  defp start_mock_lusha_api do
    PrismaticVisitorIntelligence.MockAPIServers.start_lusha()
  end

  defp stop_mock_server(service) do
    PrismaticVisitorIntelligence.MockAPIServers.stop(service)
  end

  # Test Data Setup

  defp setup_test_customer do
    # Generate test customer ID for acceptance tests
    "test_customer_#{:rand.uniform(100000)}"
  end

  defp generate_api_key(_customer_id) do
    # Generate test API key for acceptance tests
    "test_api_key_#{System.unique_integer([:positive])}"
  end

  defp cleanup_visitor_data do
    # Clear all visitor data from database using Ecto
    alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorEvent, VisitorCandidate, VisitorInference}

    Prismatic.Repo.delete_all(VisitorInference)
    Prismatic.Repo.delete_all(VisitorCandidate)
    Prismatic.Repo.delete_all(VisitorEvent)
    Prismatic.Repo.delete_all(VisitorSession)

    :ok
  end

  # Helper functions for simulating visitor activity
  # These are simplified versions that don't require actual browser automation

  def simulate_visitor(_session, opts \\ []) do
    domain = Keyword.get(opts, :domain, "example.com")
    pages = Keyword.get(opts, :pages, ["/"])
    _duration_ms = Keyword.get(opts, :duration_ms, 1000)

    # Simulate visitor tracking without actual browser
    session_id = "test_session_#{System.unique_integer()}"

    # Simulate page views
    Enum.each(pages, fn page ->
      event = %{
        session_id: session_id,
        domain: domain,
        page: page,
        timestamp: DateTime.utc_now(),
        event_type: :page_view
      }

      # This would normally be tracked through the browser
      # For tests, we use the Broadway pipeline directly
      PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline.push_event(event)

      # Small delay between pages
      Process.sleep(100)
    end)

    # Return a mock session for chaining
    %{session_id: session_id, domain: domain}
  end

  def wait_for_enrichment(session, _timeout_ms \\ 5000) do
    # In tests, just wait a bit for async processing
    Process.sleep(100)
    session
  end

  def wait_for_role_inference(session, _timeout_ms \\ 5000) do
    # In tests, just wait a bit for async processing
    Process.sleep(100)
    session
  end
end