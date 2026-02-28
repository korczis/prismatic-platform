defmodule PrismaticStorageMeilisearch.Test.RealBackends do
  @moduledoc """
  Test backend setup and teardown for real Meilisearch integration testing.

  Provides utilities for spinning up and managing a real Meilisearch instance
  for integration testing. This module manages Docker containers or connects
  to a locally running Meilisearch instance.

  Note: This module uses a Meilisearch-specific namespace to avoid conflicts
  with identically-named modules in other storage adapter test suites.
  """

  require Logger

  @doc """
  Sets up a real Meilisearch instance for testing.

  Returns connection parameters that can be used to create an adapter.

  ## Options

  - `:use_docker` - Use Docker container (default: true)
  - `:host` - Meilisearch host (default: "http://localhost")
  - `:port` - Meilisearch port (default: 7700)
  - `:master_key` - Master key for authentication (default: "test_master_key")
  - `:index_name` - Index name for tests (default: "test_index")

  ## Returns

  - `{:ok, connection_params}` - Connection parameters map
  - `{:error, reason}` - If setup fails

  ## Examples

      {:ok, params} = RealBackends.setup_meilisearch()
      adapter = PrismaticStorageMeilisearch.new(params)

  """
  @spec setup_meilisearch(keyword()) :: {:ok, map()} | {:error, term()}
  def setup_meilisearch(opts \\ []) do
    use_docker = Keyword.get(opts, :use_docker, false)
    host = Keyword.get(opts, :host, "http://localhost")
    port = Keyword.get(opts, :port, 7700)
    master_key = Keyword.get(opts, :master_key, "test_master_key")
    index_name = Keyword.get(opts, :index_name, "test_index_#{System.unique_integer([:positive])}")

    if use_docker do
      setup_meilisearch_docker(host, port, master_key, index_name)
    else
      setup_meilisearch_local(host, port, master_key, index_name)
    end
  end

  @doc """
  Sets up ETS backend for testing.

  Creates a new ETS table with unique name.
  """
  @spec setup_ets(keyword()) :: {:ok, map()}
  def setup_ets(opts \\ []) do
    table_name = Keyword.get(opts, :table_name, :"test_table_#{System.unique_integer([:positive])}")
    table_type = Keyword.get(opts, :table_type, :set)

    {:ok,
     %{
       table_name: table_name,
       table_type: table_type,
       read_concurrency: true,
       write_concurrency: true
     }}
  end

  @doc """
  Cleans up all test backends.

  Should be called in on_exit callbacks to ensure proper cleanup.
  Stops and removes Docker containers if they were started.
  """
  @spec cleanup_all() :: :ok
  def cleanup_all do
    # Cleanup is handled per-backend in their specific teardown functions
    :ok
  end

  @doc """
  Cleans up a specific Meilisearch Docker container.

  Should be called when connection params include `:container_name`.
  """
  @spec cleanup_meilisearch(map()) :: :ok
  def cleanup_meilisearch(%{container_name: container_name}) when is_binary(container_name) do
    case System.cmd("docker", ["rm", "-f", container_name], stderr_to_stdout: true) do
      {_output, 0} ->
        Logger.info("Stopped Meilisearch Docker container: #{container_name}")
        :ok

      {error, _} ->
        Logger.warning("Failed to stop container #{container_name}: #{error}")
        :ok
    end
  end

  def cleanup_meilisearch(_params), do: :ok

  # Private functions

  defp setup_meilisearch_docker(host, port, master_key, index_name) do
    # Docker container management for Meilisearch testing
    #
    # This function attempts to start a Meilisearch Docker container for testing.
    # If Docker is not available or startup fails, it falls back to local instance.
    #
    # Container naming: Uses unique index_name to avoid conflicts with parallel tests
    # Port mapping: Uses provided port (default 7700)
    # Cleanup: Container removed automatically via --rm flag

    container_name = "meilisearch_test_#{index_name}"

    # Check if Docker is available
    case System.cmd("docker", ["--version"], stderr_to_stdout: true) do
      {_, 0} ->
        start_docker_container(container_name, host, port, master_key, index_name)

      {output, _} ->
        Logger.warning("Docker not available: #{output}. Falling back to local instance")
        setup_meilisearch_local(host, port, master_key, index_name)
    end
  rescue
    error ->
      Logger.warning(
        "Docker startup error: #{inspect(error)}. Falling back to local instance"
      )

      setup_meilisearch_local(host, port, master_key, index_name)
  end

  defp start_docker_container(container_name, host, port, master_key, index_name) do
    # Stop existing container if running
    System.cmd("docker", ["rm", "-f", container_name], stderr_to_stdout: true)

    # Start Meilisearch container
    docker_args = [
      "run",
      "-d",
      "--rm",
      "--name",
      container_name,
      "-p",
      "#{port}:7700",
      "-e",
      "MEILI_MASTER_KEY=#{master_key}",
      "-e",
      "MEILI_ENV=development",
      "getmeili/meilisearch:latest"
    ]

    case System.cmd("docker", docker_args, stderr_to_stdout: true) do
      {_container_id, 0} ->
        # Wait for container to be healthy
        case wait_for_meilisearch_health(host, port, max_attempts: 30) do
          {:ok, base_url} ->
            Logger.info("Started Meilisearch Docker container: #{container_name}")

            {:ok,
             %{
               host: host,
               base_url: base_url,
               api_key: master_key,
               index_name: index_name,
               timeout: 5000,
               primary_key: "id",
               container_name: container_name
             }}

          {:error, :timeout} ->
            # Cleanup failed container
            System.cmd("docker", ["rm", "-f", container_name])

            Logger.error("Meilisearch container failed health check. Falling back to local")
            setup_meilisearch_local(host, port, master_key, index_name)
        end

      {error, _} ->
        Logger.error("Failed to start Docker container: #{error}. Falling back to local")
        setup_meilisearch_local(host, port, master_key, index_name)
    end
  end

  defp wait_for_meilisearch_health(host, port, opts \\ []) do
    max_attempts = Keyword.get(opts, :max_attempts, 30)
    base_url = "#{host}:#{port}"

    Enum.reduce_while(1..max_attempts, nil, fn attempt, _acc ->
      case HTTPoison.get("#{base_url}/health") do
        {:ok, %{status_code: 200}} ->
          {:halt, {:ok, base_url}}

        _error ->
          if attempt < max_attempts do
            :timer.sleep(1000)
            {:cont, nil}
          else
            {:halt, {:error, :timeout}}
          end
      end
    end)
  end

  defp setup_meilisearch_local(host, port, master_key, index_name) do
    base_url = "#{host}:#{port}"

    # Check if Meilisearch is running
    case HTTPoison.get("#{base_url}/health") do
      {:ok, %{status_code: 200}} ->
        Logger.info("Connected to local Meilisearch at #{base_url}")

        {:ok,
         %{
           host: host,
           base_url: base_url,
           api_key: master_key,
           index_name: index_name,
           timeout: 5000,
           primary_key: "id"
         }}

      {:error, %{reason: :econnrefused}} ->
        Logger.error("""
        Meilisearch is not running at #{base_url}.

        To run integration tests, start Meilisearch:
          docker run -d -p 7700:7700 \\
            -e MEILI_MASTER_KEY=test_master_key \\
            getmeili/meilisearch:latest

        Or skip integration tests:
          mix test --exclude integration
        """)

        {:error, :meilisearch_not_running}

      {:error, reason} ->
        Logger.error("Failed to connect to Meilisearch: #{inspect(reason)}")
        {:error, {:connection_failed, reason}}
    end
  end
end
