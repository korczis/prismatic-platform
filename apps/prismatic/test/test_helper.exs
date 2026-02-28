# Test configuration for AutoCrawler validation suite
# ARCHER SUPREME Step 11: Real-world validation suite

# Configure ExUnit for comprehensive testing
ExUnit.configure(
  exclude: [:skip],
  include: [:integration, :performance, :validation],
  max_failures: 10,
  # 5 minutes for long-running tests
  timeout: 300_000,
  trace: false,
  formatters: [
    ExUnit.CLIFormatter,
    ExUnit.JUnitFormatter
  ]
)

# Start ExUnit first
ExUnit.start()

# Configure test environment
Application.put_env(:prismatic, :test_mode, true)

Application.put_env(:prismatic, :autocrawler,
  max_concurrent_fetchers: 5,
  default_rate_limit: 10,
  circuit_breaker_enabled: true,
  ml_models_enabled: true,
  evidence_tracking: true
)

# TEST ENVIRONMENT SETUP
# Start :prismatic application with env: :test configuration
# This skips problematic workers (Runtime.Coordinator, etc.) while starting Repo
IO.puts("🔧 Starting Prismatic application in test mode...")

# Start Prismatic application (includes Repo, PubSub, and test-safe workers)
case Application.ensure_all_started(:prismatic) do
  {:ok, _apps} ->
    IO.puts("✅ Prismatic application started successfully")

    # Wait for Repo to be fully registered (max 5 seconds)
    # This prevents "Repo not started" errors during test setup
    repo_ready =
      Enum.reduce_while(1..50, false, fn _attempt, _acc ->
        case Process.whereis(Prismatic.Repo) do
          nil ->
            {:cont, false}

          _pid ->
            # Double-check Repo is registered in Ecto.Repo.Registry
            try do
              _meta = Ecto.Repo.Registry.lookup(Prismatic.Repo)
              {:halt, true}
            rescue
              _ ->
                {:cont, false}
            end
        end
      end)

    if repo_ready do
      # Configure Ecto Sandbox for concurrent test isolation
      Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
      IO.puts("✅ Database sandbox configured for Prismatic.Repo")
    else
      IO.puts("⚠️  Timeout waiting for Prismatic.Repo to start")
      IO.puts("   Tests requiring database access may fail")
    end

  {:error, {app, reason}} ->
    IO.puts("⚠️  Failed to start #{app}: #{inspect(reason)}")
    IO.puts("   Some tests may fail without full application")
end

# Start Investigations Registry for RunCoordinator tests (not in application.ex)
case Registry.start_link(keys: :unique, name: Prismatic.Investigations.Registry) do
  {:ok, _} -> IO.puts("✅ Investigations Registry started")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  Investigations Registry already running")
  {:error, reason} -> IO.puts("⚠️  Investigations Registry start failed: #{inspect(reason)}")
end

# Start AgentRegistry for NanoPubSub benchmark tests (agent discovery)
case Registry.start_link(keys: :unique, name: Prismatic.AgentRegistry) do
  {:ok, _} -> IO.puts("✅ AgentRegistry started for NanoPubSub tests")
  {:error, {:already_started, _}} -> IO.puts("ℹ️  AgentRegistry already running")
  {:error, reason} -> IO.puts("⚠️  AgentRegistry start failed: #{inspect(reason)}")
end

# Load test support modules
Code.require_file("test/support/llm_test_config.exs", File.cwd!())

# Helper functions for AutoCrawler test suite
defmodule AutoCrawlerTestHelpers do
  @moduledoc """
  Helper functions for AutoCrawler test suite
  """

  def start_test_server(port \\ 4001) do
    # Start simple HTTP server for testing
    {:ok, _} =
      Plug.Cowboy.http(
        TestServer,
        [],
        port: port
      )
  end

  def stop_test_server do
    Plug.Cowboy.shutdown(TestServer.HTTP)
  end

  def generate_test_html(content_type \\ :article) do
    case content_type do
      :article ->
        """
        <!DOCTYPE html>
        <html>
        <head>
          <title>Test Article</title>
          <meta name="description" content="Test article for AutoCrawler validation">
        </head>
        <body>
          <article>
            <h1>Test Article Title</h1>
            <p>This is test content for AutoCrawler validation.</p>
            <p>Multiple paragraphs for better feature extraction.</p>
          </article>
        </body>
        </html>
        """

      :product ->
        """
        <!DOCTYPE html>
        <html>
        <head>
          <title>Test Product</title>
        </head>
        <body>
          <div class="product">
            <h1>Test Product Name</h1>
            <div class="price">$99.99</div>
            <div class="description">Product description here</div>
            <button>Add to Cart</button>
          </div>
        </body>
        </html>
        """

      :search ->
        """
        <!DOCTYPE html>
        <html>
        <head>
          <title>Search Results</title>
        </head>
        <body>
          <form>
            <input type="search" name="q">
            <button type="submit">Search</button>
          </form>
          <div class="results">
            <a href="/result1">Result 1</a>
            <a href="/result2">Result 2</a>
          </div>
        </body>
        </html>
        """
    end
  end

  def cleanup_test_data do
    # Clean up any test data
    try do
      :ets.delete_all_objects(:autocrawler_runs)
      :ets.delete_all_objects(:autocrawler_evidence)
    rescue
      # Tables might not exist
      _ -> :ok
    end
  end

  def wait_for_process(process_name, timeout \\ 5000) do
    end_time = System.monotonic_time(:millisecond) + timeout
    wait_for_process_loop(process_name, end_time)
  end

  defp wait_for_process_loop(process_name, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      {:error, :timeout}
    else
      case Process.whereis(process_name) do
        nil ->
          :timer.sleep(100)
          wait_for_process_loop(process_name, end_time)

        pid when is_pid(pid) ->
          {:ok, pid}
      end
    end
  end
end

# Test server for controlled testing
defmodule TestServer do
  use Plug.Router

  plug(Plug.Logger)
  plug(:match)
  plug(:dispatch)

  get "/" do
    send_resp(conn, 200, AutoCrawlerTestHelpers.generate_test_html(:article))
  end

  get "/product" do
    send_resp(conn, 200, AutoCrawlerTestHelpers.generate_test_html(:product))
  end

  get "/search" do
    send_resp(conn, 200, AutoCrawlerTestHelpers.generate_test_html(:search))
  end

  get "/slow" do
    :timer.sleep(2000)
    send_resp(conn, 200, "Slow response")
  end

  get "/error" do
    send_resp(conn, 500, "Internal Server Error")
  end

  get "/json" do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, ~s({"message": "test data", "timestamp": "#{DateTime.utc_now()}"}))
  end

  match _ do
    send_resp(conn, 404, "Not Found")
  end
end

# Test helper module for database management
defmodule PrismaticTest.DatabaseHelpers do
  @moduledoc """
  Helpers for managing test database state and isolation.
  """

  alias Ecto.Adapters.SQL.Sandbox

  @doc """
  Sets up database sandbox for a test.

  ## Usage

      setup :setup_database
  """
  def setup_database(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    {:ok, []}
  end

  @doc """
  Sets up database sandbox with async mode.

  ## Usage

      setup :setup_database_async
  """
  def setup_database_async(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    Sandbox.mode(Prismatic.Repo, {:shared, self()})
    {:ok, []}
  end

  @doc """
  Truncates all tables in the test database.

  Useful for cleanup between test suites.
  """
  def truncate_all_tables do
    Ecto.Adapters.SQL.query!(
      Prismatic.Repo,
      """
      DO $$ DECLARE
        r RECORD;
      BEGIN
        FOR r IN (SELECT tablename FROM pg_tables WHERE schemaname = 'public') LOOP
          EXECUTE 'TRUNCATE TABLE ' || quote_ident(r.tablename) || ' CASCADE';
        END LOOP;
      END $$;
      """
    )
  end

  @doc """
  Resets the database to a clean state.

  Useful for integration tests or cleanup after failed tests.
  """
  def reset_database do
    import Ecto.Query
    Prismatic.Repo.delete_all(from(t in "storage_data"))
  end
end
