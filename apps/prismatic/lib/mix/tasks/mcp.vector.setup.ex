defmodule Mix.Tasks.Mcp.Vector.Setup do
  @moduledoc """
  Bootstrap Meilisearch vector memory indexes.

  Creates all required indexes with proper settings, RBAC permissions,
  and vector embedding configurations.

  ## Usage

      # Setup all indexes
      mix mcp.vector.setup

      # Setup specific indexes only
      mix mcp.vector.setup --indexes mcp_blackboard,societies

      # Force recreate (delete and recreate)
      mix mcp.vector.setup --force

      # Dry run (show what would be done)
      mix mcp.vector.setup --dry-run

  ## What it does

  1. Checks Meilisearch connectivity
  2. Creates indexes with proper settings
  3. Configures searchable/filterable attributes
  4. Sets up ranking rules
  5. Verifies index health

  ## Requirements

  - Meilisearch must be running
  - MEILI_HOST and MEILI_API_KEY must be configured
  - MEILI_MEMORY_ENABLED=true in environment
  """

  use Mix.Task
  require Logger

  alias Prismatic.Storage.Meilisearch.Adapter, as: MeiliAdapter

  alias Prismatic.Search.Indexes.{
    LLMMemory,
    MCPBlackboard,
    MCPExecutions,
    MCPTools,
    Societies
  }

  @shortdoc "Bootstrap Meilisearch vector memory indexes"

  @index_modules %{
    "mcp_blackboard" => MCPBlackboard,
    "mcp_tools" => MCPTools,
    "mcp_executions" => MCPExecutions,
    "societies" => Societies,
    "llm_memory" => LLMMemory
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          indexes: :string,
          force: :boolean,
          dry_run: :boolean
        ]
      )

    # Parse options
    indexes = parse_indexes(Map.get(opts, :indexes))
    force = Map.get(opts, :force, false)
    dry_run = Map.get(opts, :dry_run, false)

    Mix.shell().info("🚀 Meilisearch Vector Memory Setup")
    Mix.shell().info("=" |> String.duplicate(60))

    # Check prerequisites
    unless check_prerequisites() do
      Mix.shell().error("❌ Prerequisites not met. Exiting.")
      System.halt(1)
    end

    # Setup indexes
    results =
      Enum.map(indexes, fn index_name ->
        setup_index(index_name, force, dry_run)
      end)

    # Summary
    Mix.shell().info("\n📊 Setup Summary")
    Mix.shell().info("=" |> String.duplicate(60))

    success_count = Enum.count(results, &(&1 == :ok))
    failure_count = length(results) - success_count

    Mix.shell().info("✅ Successful: #{success_count}")

    if failure_count > 0 do
      Mix.shell().error("❌ Failed: #{failure_count}")
    end

    if success_count == length(results) do
      Mix.shell().info("\n✨ All indexes setup successfully!")
      :ok
    else
      Mix.shell().error("\n⚠️  Some indexes failed to setup.")
      System.halt(1)
    end
  end

  ## Private Functions

  defp parse_indexes(nil), do: Map.keys(@index_modules)

  defp parse_indexes(indexes_str) do
    indexes_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&Map.has_key?(@index_modules, &1))
  end

  defp check_prerequisites do
    Mix.shell().info("\n🔍 Checking Prerequisites...")

    # Check environment variables
    unless System.get_env("MEILI_HOST") do
      Mix.shell().error("❌ MEILI_HOST not configured")
      false
    else
      unless System.get_env("MEILI_API_KEY") do
        Mix.shell().error("❌ MEILI_API_KEY not configured")
        false
      else
        # Check Meilisearch connectivity
        case MeiliAdapter.health() do
          :ok ->
            Mix.shell().info("✅ Meilisearch is healthy")
            true

          {:error, reason} ->
            Mix.shell().error("❌ Meilisearch health check failed: #{inspect(reason)}")
            false
        end
      end
    end
  end

  defp setup_index(index_name, force, dry_run) do
    Mix.shell().info("\n📦 Setting up index: #{index_name}")
    Mix.shell().info("-" |> String.duplicate(60))

    index_module = Map.get(@index_modules, index_name)

    if dry_run do
      Mix.shell().info("🔍 DRY RUN - Would create index with settings:")
      settings = index_module.settings()
      Mix.shell().info(Jason.encode!(settings, pretty: true))
      :ok
    else
      # Check if index exists
      exists =
        case MeiliAdapter.get_index(index_name) do
          {:ok, _} -> true
          {:error, _} -> false
        end

      cond do
        exists and force ->
          Mix.shell().info("♻️  Deleting existing index...")

          case MeiliAdapter.delete_index(index_name) do
            :ok ->
              Mix.shell().info("✅ Index deleted")
              create_index(index_name, index_module)

            {:error, reason} ->
              Mix.shell().error("❌ Failed to delete index: #{inspect(reason)}")
              :error
          end

        exists ->
          Mix.shell().info("ℹ️  Index already exists (use --force to recreate)")
          update_index_settings(index_name, index_module)

        true ->
          create_index(index_name, index_module)
      end
    end
  end

  defp create_index(index_name, index_module) do
    Mix.shell().info("🔨 Creating index...")

    settings = index_module.settings()

    case MeiliAdapter.create_index(index_name, settings) do
      {:ok, _} ->
        Mix.shell().info("✅ Index created successfully")

        # Wait for index to be ready with health checks
        wait_for_index_ready(index_name, max_attempts: 20, delay: 100)

        # Configure index settings
        case MeiliAdapter.update_settings(index_name, settings) do
          {:ok, _} ->
            Mix.shell().info("✅ Settings applied successfully")

            # Verify
            verify_index(index_name)
            :ok

          {:error, reason} ->
            Mix.shell().error("❌ Failed to apply settings: #{inspect(reason)}")
            :error
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to create index: #{inspect(reason)}")
        :error
    end
  end

  defp update_index_settings(index_name, index_module) do
    Mix.shell().info("🔧 Updating index settings...")

    settings = index_module.settings()

    case MeiliAdapter.update_settings(index_name, settings) do
      {:ok, _} ->
        Mix.shell().info("✅ Settings updated successfully")
        verify_index(index_name)
        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Failed to update settings: #{inspect(reason)}")
        :error
    end
  end

  defp verify_index(index_name) do
    Mix.shell().info("🔎 Verifying index...")

    case MeiliAdapter.get_index(index_name) do
      {:ok, index_info} ->
        Mix.shell().info("✅ Index verified")
        Mix.shell().info("   Primary Key: #{index_info["primaryKey"]}")
        Mix.shell().info("   Created At: #{index_info["createdAt"]}")

      {:error, reason} ->
        Mix.shell().error("❌ Verification failed: #{inspect(reason)}")
    end
  end

  defp wait_for_index_ready(index_name, opts) do
    max_attempts = Keyword.get(opts, :max_attempts, 20)
    delay = Keyword.get(opts, :delay, 100)

    wait_for_index_ready(index_name, max_attempts, delay, 0)
  end

  defp wait_for_index_ready(_index_name, max_attempts, _delay, attempt)
       when attempt >= max_attempts do
    Mix.shell().error("⚠️  Index did not become ready within #{max_attempts} attempts")
    :timeout
  end

  defp wait_for_index_ready(index_name, max_attempts, delay, attempt) do
    case MeiliAdapter.get_index(index_name) do
      {:ok, _index_info} ->
        Mix.shell().info("✅ Index ready after #{attempt + 1} attempts")
        :ok

      {:error, _reason} ->
        # Use Process.send_after for non-blocking delay
        Process.send_after(self(), :continue_wait, delay)

        receive do
          :continue_wait -> :ok
        after
          # Timeout fallback
          delay + 50 -> :ok
        end

        wait_for_index_ready(index_name, max_attempts, delay, attempt + 1)
    end
  end
end
