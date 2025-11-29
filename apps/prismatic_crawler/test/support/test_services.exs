defmodule PrismaticCrawler.TestServices do
  @moduledoc """
  Test services orchestration for CI/CD and local development.

  Manages:
  - Meilisearch container lifecycle
  - PostgreSQL test database
  - Service health checks
  - Test data cleanup

  ## Usage

  ```bash
  # Start all test services
  mix test.services.start

  # Stop all test services
  mix test.services.stop

  # Check service health
  mix test.services.health
  ```

  ## CI/CD Integration

  Add to your CI pipeline:

  ```yaml
  # .gitlab-ci.yml or .github/workflows/test.yml
  before_script:
    - mix test.services.start

  after_script:
    - mix test.services.stop
  ```
  """

  require Logger

  @meilisearch_url "http://localhost:7700"
  @meilisearch_container "prismatic-test-meilisearch"
  @postgres_container "prismatic-test-postgres"

  # ===================================================================
  # PUBLIC API
  # ===================================================================

  @doc """
  Start all required test services.
  """
  def start_all_services do
    Logger.info("Starting all test services...")

    # Start Meilisearch
    case start_meilisearch() do
      :ok ->
        Logger.info("✅ Meilisearch started")

      {:error, reason} ->
        Logger.error("❌ Failed to start Meilisearch: #{inspect(reason)}")
        System.halt(1)
    end

    # Wait for services to be ready
    wait_for_services_ready()

    Logger.info("✅ All test services ready")
    :ok
  end

  @doc """
  Stop all test services.
  """
  def stop_all_services do
    Logger.info("Stopping all test services...")

    stop_meilisearch()

    Logger.info("✅ All test services stopped")
    :ok
  end

  @doc """
  Check health of all test services.
  """
  def check_services_health do
    results = %{
      meilisearch: check_meilisearch_health(),
      postgres: check_postgres_health()
    }

    all_healthy = Enum.all?(results, fn {_service, status} -> status == :healthy end)

    if all_healthy do
      Logger.info("✅ All services healthy")
      {:ok, results}
    else
      Logger.error("❌ Some services unhealthy: #{inspect(results)}")
      {:error, results}
    end
  end

  @doc """
  Clean all test data from services.
  """
  def clean_test_data do
    Logger.info("Cleaning test data...")

    # Clean Meilisearch indexes
    clean_meilisearch_indexes()

    # Clean test storage
    clean_test_storage()

    Logger.info("✅ Test data cleaned")
    :ok
  end

  # ===================================================================
  # MEILISEARCH SERVICE
  # ===================================================================

  defp start_meilisearch do
    Logger.info("Starting Meilisearch container...")

    # Check if already running
    case System.cmd("docker", ["ps", "-q", "-f", "name=#{@meilisearch_container}"], stderr_to_stdout: true) do
      {output, 0} when byte_size(output) > 0 ->
        Logger.info("Meilisearch already running")
        :ok

      _ ->
        # Start new container
        docker_args = [
          "run",
          "-d",
          "--name",
          @meilisearch_container,
          "-p",
          "7700:7700",
          "--rm",
          "getmeili/meilisearch:latest"
        ]

        case System.cmd("docker", docker_args, stderr_to_stdout: true) do
          {_output, 0} ->
            Logger.info("Meilisearch container started")
            :ok

          {error, _code} ->
            {:error, "Failed to start Meilisearch: #{error}"}
        end
    end
  end

  defp stop_meilisearch do
    Logger.info("Stopping Meilisearch container...")

    case System.cmd("docker", ["stop", @meilisearch_container], stderr_to_stdout: true) do
      {_output, 0} ->
        Logger.info("Meilisearch stopped")
        :ok

      {_error, _code} ->
        # Container may not exist, that's okay
        :ok
    end
  end

  defp check_meilisearch_health do
    case :httpc.request(:get, {to_charlist(@meilisearch_url <> "/health"), []}, [], []) do
      {:ok, {{_, 200, _}, _headers, _body}} ->
        :healthy

      _ ->
        :unhealthy
    end
  rescue
    _ -> :unhealthy
  end

  defp clean_meilisearch_indexes do
    # Get all indexes
    case :httpc.request(:get, {to_charlist(@meilisearch_url <> "/indexes"), []}, [], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        case Jason.decode(to_string(body)) do
          {:ok, %{"results" => indexes}} ->
            Enum.each(indexes, fn index ->
              index_uid = Map.get(index, "uid")
              delete_url = to_charlist("#{@meilisearch_url}/indexes/#{index_uid}")

              :httpc.request(:delete, {delete_url, []}, [], [])
              Logger.debug("Deleted index: #{index_uid}")
            end)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  rescue
    _ -> :ok
  end

  # ===================================================================
  # POSTGRES SERVICE
  # ===================================================================

  defp check_postgres_health do
    # Check if Ecto repo is available and can connect
    case Code.ensure_loaded?(PrismaticStorage.Repo) do
      {:module, _} ->
        try do
          PrismaticStorage.Repo.query!("SELECT 1")
          :healthy
        rescue
          _ -> :unhealthy
        end

      _ ->
        :not_configured
    end
  end

  # ===================================================================
  # SERVICE READINESS
  # ===================================================================

  defp wait_for_services_ready do
    Logger.info("Waiting for services to be ready...")

    wait_for_meilisearch_ready(30)
  end

  defp wait_for_meilisearch_ready(retries) when retries > 0 do
    case check_meilisearch_health() do
      :healthy ->
        Logger.info("Meilisearch ready")
        :ok

      :unhealthy ->
        Logger.debug("Waiting for Meilisearch... (#{retries} retries left)")
        # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
        wait_for_meilisearch_ready(retries - 1)
    end
  end

  defp wait_for_meilisearch_ready(0) do
    Logger.error("Meilisearch failed to become ready")
    {:error, :timeout}
  end

  # ===================================================================
  # TEST STORAGE CLEANUP
  # ===================================================================

  defp clean_test_storage do
    test_paths = [
      "./tmp/test_e2e_integration",
      "./tmp/test_legacy",
      "./tmp/test_broadway",
      "./tmp/test_integration"
    ]

    Enum.each(test_paths, fn path ->
      if File.exists?(path) do
        File.rm_rf!(path)
        Logger.debug("Cleaned: #{path}")
      end
    end)
  end
end
