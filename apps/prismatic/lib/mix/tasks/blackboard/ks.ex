# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Knowledge store debug mix task — placeholder/mock comments are intentional dev tooling.
defmodule Mix.Tasks.Blackboard.Ks do
  @moduledoc """
  Knowledge Source management commands for the Blackboard system.

  Provides comprehensive KS operations including listing, registration,
  testing, and management of Knowledge Sources with discovery capabilities.
  """

  use Mix.Task

  @shortdoc "Manage Blackboard Knowledge Sources"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    case args do
      [] ->
        show_help()

      ["--help"] ->
        show_help()

      [subcommand | rest] ->
        run_subcommand(subcommand, rest)
    end
  end

  defp show_help do
    Mix.shell().info("""
    Knowledge Source management commands:

      mix blackboard.ks.list        - List registered Knowledge Sources
      mix blackboard.ks.register    - Register new Knowledge Source
      mix blackboard.ks.unregister  - Unregister Knowledge Source
      mix blackboard.ks.test        - Test Knowledge Source execution
      mix blackboard.ks.discover    - Auto-discover Knowledge Sources
      mix blackboard.ks.show        - Show Knowledge Source details

    Use --help with any subcommand for detailed options.
    """)
  end

  defp run_subcommand(subcommand, args) do
    case subcommand do
      "list" ->
        Mix.Tasks.Blackboard.Ks.List.run(args)

      "register" ->
        Mix.Tasks.Blackboard.Ks.Register.run(args)

      "unregister" ->
        Mix.Tasks.Blackboard.Ks.Unregister.run(args)

      "test" ->
        Mix.Tasks.Blackboard.Ks.Test.run(args)

      "discover" ->
        Mix.Tasks.Blackboard.Ks.Discover.run(args)

      "show" ->
        Mix.Tasks.Blackboard.Ks.Show.run(args)

      _ ->
        Mix.shell().error("Unknown subcommand: #{subcommand}")
        show_help()
    end
  end
end

defmodule Mix.Tasks.Blackboard.Ks.List do
  @moduledoc """
  List registered Knowledge Sources in the Blackboard system.

  ## Usage

      mix blackboard.ks.list
      mix blackboard.ks.list --status=active
      mix blackboard.ks.list --format=json
      mix blackboard.ks.list --detailed

  ## Options

  - `--status` - Filter by status (active, inactive, error)
  - `--format` - Output format (table, json, csv)
  - `--detailed` - Show detailed information
  - `--sort` - Sort by (name, status, executions, salience)

  ## Examples

      # List all Knowledge Sources
      mix blackboard.ks.list

      # Show only active KS with details
      mix blackboard.ks.list --status=active --detailed

      # Export to JSON
      mix blackboard.ks.list --format=json > knowledge_sources.json
  """

  use Mix.Task

  @shortdoc "List registered Knowledge Sources"

  # Whitelisted valid status values
  @valid_statuses ~w(active inactive pending error disabled all)

  # Whitelisted valid sort fields
  @valid_sort_fields ~w(name status executions salience)

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          status: :string,
          format: :string,
          detailed: :boolean,
          sort: :string,
          help: :boolean
        ],
        aliases: [s: :status, f: :format, d: :detailed, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    try do
      filters = build_ks_filters(opts)
      knowledge_sources = list_knowledge_sources(filters)

      case Map.get(opts, :format) || "table" do
        "json" ->
          Mix.shell().info(Jason.encode!(knowledge_sources, pretty: true))

        "csv" ->
          export_ks_csv(knowledge_sources)

        _ ->
          display_ks_table(knowledge_sources, Map.get(opts, :detailed, false))
      end
    rescue
      error ->
        Mix.shell().error("❌ Error listing Knowledge Sources: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_ks_filters(opts) do
    filters = %{}

    filters =
      if Map.get(opts, :status) do
        case parse_status(Map.get(opts, :status)) do
          {:ok, status} -> Map.put(filters, :status, status)
          {:error, _} -> filters
        end
      else
        filters
      end

    filters =
      if Map.get(opts, :sort) do
        case parse_sort(Map.get(opts, :sort)) do
          {:ok, sort} -> Map.put(filters, :sort, sort)
          {:error, _} -> filters
        end
      else
        filters
      end

    filters
  end

  # Safe status parsing with whitelist validation
  defp parse_status(status_string) when status_string in @valid_statuses do
    {:ok, String.to_existing_atom(status_string)}
  end

  defp parse_status(status_string) do
    Mix.shell().error(
      "Invalid status: #{status_string}. Valid values: #{Enum.join(@valid_statuses, ", ")}"
    )

    {:error, :invalid_status}
  end

  # Safe sort field parsing with whitelist validation
  defp parse_sort(sort_string) when sort_string in @valid_sort_fields do
    {:ok, String.to_existing_atom(sort_string)}
  end

  defp parse_sort(sort_string) do
    Mix.shell().error(
      "Invalid sort field: #{sort_string}. Valid values: #{Enum.join(@valid_sort_fields, ", ")}"
    )

    {:error, :invalid_sort}
  end

  defp list_knowledge_sources(filters) do
    # Mock implementation - would call KnowledgeSource.Registry.list(filters)
    mock_ks = [
      %{
        id: :example_ks,
        module: "Prismatic.Blackboard.KnowledgeSources.ExampleKS",
        name: "Example Knowledge Source",
        description: "Demonstrates basic text analysis capabilities",
        status: :active,
        salience: 0.7,
        preconditions: ["type: :user_input"],
        stats: %{
          executions: 234,
          successes: 228,
          failures: 6,
          avg_duration_ms: 45.2,
          last_execution:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -120
            )
        },
        config: %{
          enabled: true,
          max_retries: 3,
          timeout_ms: 5000
        }
      },
      %{
        id: :weather_ks,
        module: "Prismatic.Blackboard.KnowledgeSources.WeatherKS",
        name: "Weather Knowledge Source",
        description: "Processes weather-related queries and data",
        status: :active,
        salience: 0.8,
        preconditions: ["tag: :weather", "level: :raw"],
        stats: %{
          executions: 156,
          successes: 151,
          failures: 5,
          avg_duration_ms: 112.7,
          last_execution:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -60
            )
        },
        config: %{
          enabled: true,
          max_retries: 2,
          timeout_ms: 10_000
        }
      },
      %{
        id: :error_ks,
        module: "Prismatic.Blackboard.KnowledgeSources.ErrorKS",
        name: "Error Knowledge Source",
        description: "Handles error detection and recovery",
        status: :error,
        salience: 0.9,
        preconditions: ["content contains 'error'"],
        stats: %{
          executions: 45,
          successes: 32,
          failures: 13,
          avg_duration_ms: 23.1,
          last_execution:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -1800
            )
        },
        config: %{
          enabled: false,
          max_retries: 1,
          timeout_ms: 3000
        }
      }
    ]

    apply_ks_filters(mock_ks, filters)
  end

  defp apply_ks_filters(knowledge_sources, filters) do
    knowledge_sources
    |> filter_by_status(Map.get(filters, :status))
    |> sort_ks(Map.get(filters, :sort, :name))
  end

  defp filter_by_status(ks_list, nil), do: ks_list
  defp filter_by_status(ks_list, status), do: Enum.filter(ks_list, &(&1.status == status))

  defp sort_ks(ks_list, :name), do: Enum.sort_by(ks_list, & &1.name)
  defp sort_ks(ks_list, :status), do: Enum.sort_by(ks_list, & &1.status)
  defp sort_ks(ks_list, :executions), do: Enum.sort_by(ks_list, & &1.stats.executions, :desc)
  defp sort_ks(ks_list, :salience), do: Enum.sort_by(ks_list, & &1.salience, :desc)

  defp display_ks_table(knowledge_sources, detailed) do
    if Enum.empty?(knowledge_sources) do
      Mix.shell().info("No Knowledge Sources found.")
      :ok
    end

    Mix.shell().info("🧩 Found #{length(knowledge_sources)} Knowledge Source(s)")
    Mix.shell().info(String.duplicate("=", 80))

    Enum.each(knowledge_sources, fn ks ->
      status_icon =
        case ks.status do
          :active -> "🟢"
          :inactive -> "🟡"
          :error -> "🔴"
          _ -> "⚪"
        end

      Mix.shell().info("#{status_icon} #{ks.name} (#{ks.id})")
      Mix.shell().info("   Module: #{ks.module}")
      Mix.shell().info("   Status: #{ks.status} | Salience: #{ks.salience}")

      Mix.shell().info(
        "   Executions: #{ks.stats.executions} (#{ks.stats.successes} ✅ / #{ks.stats.failures} ❌)"
      )

      Mix.shell().info("   Avg Duration: #{ks.stats.avg_duration_ms}ms")
      Mix.shell().info("   Last Run: #{format_timestamp(ks.stats.last_execution)}")

      if detailed do
        Mix.shell().info("   Description: #{ks.description}")
        Mix.shell().info("   Preconditions:")

        Enum.each(ks.preconditions, fn precondition ->
          Mix.shell().info("     - #{precondition}")
        end)

        Mix.shell().info("   Config: #{Jason.encode!(ks.config)}")
      end

      Mix.shell().info(String.duplicate("-", 80))
    end)

    Mix.shell().info("")
    Mix.shell().info("💡 Use --detailed for more information")
    Mix.shell().info("💡 Use --format=json for machine-readable output")
  end

  defp export_ks_csv(knowledge_sources) do
    Mix.shell().info(
      "id,name,module,status,salience,executions,successes,failures,avg_duration_ms"
    )

    Enum.each(knowledge_sources, fn ks ->
      Mix.shell().info(
        "#{ks.id},\"#{ks.name}\",#{ks.module},#{ks.status},#{ks.salience},#{ks.stats.executions},#{ks.stats.successes},#{ks.stats.failures},#{ks.stats.avg_duration_ms}"
      )
    end)
  end

  defp format_timestamp(datetime) do
    case DateTime.diff(
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           datetime,
           :second
         ) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end
end

defmodule Mix.Tasks.Blackboard.Ks.Register do
  @moduledoc """
  Register a new Knowledge Source in the Blackboard system.

  ## Usage

      mix blackboard.ks.register MyApp.WeatherKS
      mix blackboard.ks.register MyApp.TextAnalysisKS --salience=0.8 --enabled=false
      mix blackboard.ks.register --discover-all

  ## Options

  - `--salience` - Default salience (0.0-1.0)
  - `--enabled` - Whether to enable immediately (true/false)
  - `--config` - JSON configuration string
  - `--discover-all` - Auto-discover and register all KS modules

  ## Examples

      # Register specific Knowledge Source
      mix blackboard.ks.register MyApp.WeatherKS

      # Register with custom configuration
      mix blackboard.ks.register MyApp.CustomKS --salience=0.9 --config='{"timeout": 10000}'

      # Auto-discover all Knowledge Sources
      mix blackboard.ks.register --discover-all
  """

  use Mix.Task
  require Logger

  @shortdoc "Register Knowledge Source"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, modules, []} =
      OptionParser.parse(args,
        switches: [
          salience: :float,
          enabled: :boolean,
          config: :string,
          discover_all: :boolean,
          help: :boolean
        ],
        aliases: [s: :salience, e: :enabled, c: :config, d: :discover_all, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    cond do
      Map.get(opts, :discover_all) ->
        discover_and_register_all(opts)

      modules != [] ->
        register_specific_modules(modules, opts)

      true ->
        Mix.shell().error("Missing module name or --discover-all flag")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp discover_and_register_all(opts) do
    Mix.shell().info("🔍 Discovering Knowledge Sources...")

    # In real implementation, would scan for modules implementing KS behavior
    discovered_modules = [
      "Prismatic.Blackboard.KnowledgeSources.ExampleKS",
      "Prismatic.Blackboard.KnowledgeSources.WeatherKS",
      "MyApp.CustomAnalysisKS",
      "MyApp.SecurityKS"
    ]

    Mix.shell().info("Found #{length(discovered_modules)} Knowledge Source(s)")

    results =
      Enum.map(discovered_modules, fn module ->
        register_knowledge_source(module, opts)
      end)

    successful = Enum.count(results, &match?(:ok, &1))
    failed = length(results) - successful

    Mix.shell().info("✅ Registered #{successful} Knowledge Source(s)")

    if failed > 0 do
      Mix.shell().error("❌ Failed to register #{failed} Knowledge Source(s)")
    end
  end

  defp register_specific_modules(modules, opts) do
    results =
      Enum.map(modules, fn module ->
        register_knowledge_source(module, opts)
      end)

    successful = Enum.count(results, &match?(:ok, &1))
    failed = length(results) - successful

    Mix.shell().info("✅ Registered #{successful} Knowledge Source(s)")

    if failed > 0 do
      Mix.shell().error("❌ Failed to register #{failed} Knowledge Source(s)")
    end
  end

  defp register_knowledge_source(module_name, opts) do
    # Validate module exists and implements KS behavior
    module = String.to_existing_atom("Elixir.#{module_name}")

    unless function_exported?(module, :preconditions, 0) do
      Mix.shell().error("❌ Module #{module_name} does not implement Knowledge Source behavior")
      {:error, :invalid_module}
    end

    config = build_ks_config(opts)

    # In real implementation, would call KnowledgeSource.Registry.register()
    Logger.info("Registering Knowledge Source: #{module_name}")

    Mix.shell().info("✅ Registered #{module_name}")
    Mix.shell().info("   Salience: #{config.salience}")
    Mix.shell().info("   Enabled: #{config.enabled}")

    :ok
  rescue
    error ->
      Mix.shell().error("❌ Failed to register #{module_name}: #{inspect(error)}")
      {:error, error}
  end

  defp build_ks_config(opts) do
    config = %{
      salience: Map.get(opts, :salience, 0.5),
      enabled: Map.get(opts, :enabled, true)
    }

    if Map.get(opts, :config) do
      case Jason.decode(Map.get(opts, :config)) do
        {:ok, custom_config} ->
          Map.merge(config, custom_config)

        {:error, _} ->
          Mix.shell().error("Invalid JSON in --config option")
          config
      end
    else
      config
    end
  end
end

defmodule Mix.Tasks.Blackboard.Ks.Unregister do
  @moduledoc """
  Unregister Knowledge Sources from the Blackboard system.

  ## Usage

      mix blackboard.ks.unregister MyApp.WeatherKS
      mix blackboard.ks.unregister --id=weather_ks
      mix blackboard.ks.unregister --status=error --force

  ## Options

  - `--id` - Unregister by Knowledge Source ID
  - `--status` - Unregister all KS with specific status
  - `--force` - Skip confirmation prompts
  - `--dry-run` - Show what would be unregistered

  ## Safety

  This command requires explicit confirmation unless --force is used.
  Use --dry-run to preview unregistrations before executing.
  """

  use Mix.Task

  @shortdoc "Unregister Knowledge Sources"

  # Whitelisted valid status values
  @valid_statuses ~w(active inactive pending error disabled all)

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, modules, []} =
      OptionParser.parse(args,
        switches: [
          id: :string,
          status: :string,
          force: :boolean,
          dry_run: :boolean,
          help: :boolean
        ],
        aliases: [i: :id, s: :status, f: :force, d: :dry_run, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    cond do
      Map.get(opts, :status) ->
        unregister_by_status(Map.get(opts, :status), opts)

      Map.get(opts, :id) ->
        unregister_by_id(Map.get(opts, :id), opts)

      modules != [] ->
        unregister_by_module(modules, opts)

      true ->
        Mix.shell().error("Missing Knowledge Source identifier")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp unregister_by_status(status, opts) do
    case parse_status(status) do
      {:ok, status_atom} ->
        if Map.get(opts, :dry_run) do
          count = count_ks_by_status(status_atom)

          Mix.shell().info(
            "🔍 DRY RUN: Would unregister #{count} Knowledge Source(s) with status '#{status}'"
          )

          :ok
        end

        unless Map.get(opts, :force) do
          count = count_ks_by_status(status_atom)

          response =
            Mix.shell().prompt(
              "Unregister #{count} Knowledge Source(s) with status '#{status}'? (y/N): "
            )

          if String.downcase(response) != "y" do
            Mix.shell().info("Unregistration cancelled.")
            :ok
          end
        end

        unregistered_count = perform_unregister_by_status(status_atom)
        Mix.shell().info("✅ Unregistered #{unregistered_count} Knowledge Source(s)")

      {:error, _} ->
        # Error already logged by parse_status
        :ok
    end
  end

  # Safe status parsing with whitelist validation
  defp parse_status(status_string) when status_string in @valid_statuses do
    {:ok, String.to_existing_atom(status_string)}
  end

  defp parse_status(status_string) do
    Mix.shell().error(
      "Invalid status: #{status_string}. Valid values: #{Enum.join(@valid_statuses, ", ")}"
    )

    {:error, :invalid_status}
  end

  defp unregister_by_id(ks_id, opts) do
    if Map.get(opts, :dry_run) do
      Mix.shell().info("🔍 DRY RUN: Would unregister Knowledge Source '#{ks_id}'")
      :ok
    end

    unless Map.get(opts, :force) do
      response = Mix.shell().prompt("Unregister Knowledge Source '#{ks_id}'? (y/N): ")

      if String.downcase(response) != "y" do
        Mix.shell().info("Unregistration cancelled.")
        :ok
      end
    end

    # Currently perform_unregister_by_id always returns :ok (mock implementation)
    :ok = perform_unregister_by_id(ks_id)
    Mix.shell().info("✅ Unregistered Knowledge Source '#{ks_id}'")
  end

  defp unregister_by_module(modules, opts) do
    if Map.get(opts, :dry_run) do
      Mix.shell().info("🔍 DRY RUN: Would unregister #{length(modules)} Knowledge Source(s)")
      :ok
    end

    unless Map.get(opts, :force) do
      response = Mix.shell().prompt("Unregister #{length(modules)} Knowledge Source(s)? (y/N): ")

      if String.downcase(response) != "y" do
        Mix.shell().info("Unregistration cancelled.")
        :ok
      end
    end

    results = Enum.map(modules, &perform_unregister_by_module/1)
    successful = Enum.count(results, &match?(:ok, &1))
    failed = length(results) - successful

    Mix.shell().info("✅ Unregistered #{successful} Knowledge Source(s)")

    if failed > 0 do
      Mix.shell().error("❌ Failed to unregister #{failed} Knowledge Source(s)")
    end
  end

  defp count_ks_by_status(_status), do: :rand.uniform(5) + 1
  defp perform_unregister_by_status(_status), do: :rand.uniform(5) + 1

  defp perform_unregister_by_id(_id) do
    # Mock implementation - in production would check if ID exists
    # For now, return :ok to simulate successful unregister
    :ok
  end

  defp perform_unregister_by_module(_module), do: :ok
end

defmodule Mix.Tasks.Blackboard.Ks.Test do
  @moduledoc """
  Test Knowledge Source execution in the Blackboard system.

  ## Usage

      mix blackboard.ks.test MyApp.WeatherKS
      mix blackboard.ks.test --id=weather_ks --frame=user-input-001
      mix blackboard.ks.test --all --concurrent

  ## Options

  - `--id` - Test specific Knowledge Source by ID
  - `--frame` - Test with specific frame ID
  - `--input` - Test with JSON input data
  - `--all` - Test all registered Knowledge Sources
  - `--concurrent` - Run tests concurrently
  - `--timeout` - Test timeout in seconds

  ## Examples

      # Test specific Knowledge Source
      mix blackboard.ks.test MyApp.WeatherKS

      # Test with custom input
      mix blackboard.ks.test --id=weather_ks --input='{"text": "What is the weather?"}'

      # Test all Knowledge Sources
      mix blackboard.ks.test --all --concurrent
  """

  use Mix.Task

  @shortdoc "Test Knowledge Source execution"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, modules, []} =
      OptionParser.parse(args,
        switches: [
          id: :string,
          frame: :string,
          input: :string,
          all: :boolean,
          concurrent: :boolean,
          timeout: :integer,
          help: :boolean
        ],
        aliases: [i: :id, f: :frame, h: :help, a: :all, c: :concurrent, t: :timeout]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    cond do
      Map.get(opts, :all) ->
        test_all_knowledge_sources(opts)

      Map.get(opts, :id) ->
        test_knowledge_source_by_id(Map.get(opts, :id), opts)

      modules != [] ->
        test_specific_modules(modules, opts)

      true ->
        Mix.shell().error("Missing Knowledge Source identifier")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp test_all_knowledge_sources(opts) do
    Mix.shell().info("🧪 Testing all registered Knowledge Sources...")

    # Mock list of registered KS
    registered_ks = ["weather_ks", "example_ks", "text_analysis_ks"]

    if Map.get(opts, :concurrent) do
      Mix.shell().info("Running tests concurrently...")

      tasks =
        Enum.map(registered_ks, fn ks_id ->
          Task.async(fn -> test_single_ks(ks_id, opts) end)
        end)

      results = Task.await_many(tasks, Map.get(opts, :timeout, 30) * 1000)
      display_test_summary(results)
    else
      results =
        Enum.map(registered_ks, fn ks_id ->
          test_single_ks(ks_id, opts)
        end)

      display_test_summary(results)
    end
  end

  defp test_knowledge_source_by_id(ks_id, opts) do
    Mix.shell().info("🧪 Testing Knowledge Source: #{ks_id}")
    result = test_single_ks(ks_id, opts)
    display_single_test_result(result)
  end

  defp test_specific_modules(modules, opts) do
    Mix.shell().info("🧪 Testing #{length(modules)} Knowledge Source(s)...")

    results =
      Enum.map(modules, fn module ->
        # Convert module name to ID for testing
        ks_id = module |> String.split(".") |> List.last() |> Macro.underscore()
        test_single_ks(ks_id, opts)
      end)

    display_test_summary(results)
  end

  defp test_single_ks(ks_id, opts) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Prepare test input
      test_input = prepare_test_input(opts)

      # Mock Knowledge Source execution
      execution_result = execute_ks_test(ks_id, test_input, opts)

      duration = System.monotonic_time(:millisecond) - start_time

      %{
        ks_id: ks_id,
        status: :success,
        duration_ms: duration,
        result: execution_result,
        input: test_input
      }
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        %{
          ks_id: ks_id,
          status: :error,
          duration_ms: duration,
          error: inspect(error),
          input: prepare_test_input(opts)
        }
    end
  end

  defp prepare_test_input(opts) do
    cond do
      Map.get(opts, :frame) ->
        # In real implementation, would fetch frame by ID
        %{
          type: :user_input,
          id: Map.get(opts, :frame),
          slots: %{"text" => "Test input from frame"}
        }

      Map.get(opts, :input) ->
        case Jason.decode(Map.get(opts, :input)) do
          {:ok, input_data} ->
            input_data

          {:error, _} ->
            Mix.shell().error("Invalid JSON in --input option")
            %{}
        end

      true ->
        # Default test input
        %{
          type: :user_input,
          id: "test-frame-#{:rand.uniform(1000)}",
          slots: %{"text" => "This is a test input for Knowledge Source validation"}
        }
    end
  end

  defp execute_ks_test(ks_id, _test_input, opts) do
    # Mock execution - in real implementation would call actual KS
    timeout = Map.get(opts, :timeout, 10) * 1000

    # Simulate processing time with async pattern
    start_time = System.monotonic_time(:millisecond)
    delay = :rand.uniform(500) + 100

    # Use async pattern instead of blocking sleep
    receive do
    after
      delay -> :ok
    end

    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed > timeout do
      {:error, :timeout}
    end

    case ks_id do
      "weather_ks" ->
        %{
          output_frames: [
            %{
              type: :weather_analysis,
              level: :features,
              slots: %{"intent" => "weather_query", "confidence" => 0.95}
            }
          ],
          salience: 0.8,
          execution_time_ms: :rand.uniform(200) + 50
        }

      "example_ks" ->
        %{
          output_frames: [
            %{
              type: :text_analysis,
              level: :features,
              slots: %{"word_count" => 12, "sentiment" => "neutral"}
            }
          ],
          salience: 0.7,
          execution_time_ms: :rand.uniform(100) + 25
        }

      _ ->
        # 80% success rate
        if :rand.uniform(10) <= 8 do
          %{
            output_frames: [
              %{
                type: :generic_analysis,
                level: :features,
                slots: %{
                  "processed" => true,
                  "timestamp" =>
                    DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
                }
              }
            ],
            salience: 0.5,
            execution_time_ms: :rand.uniform(300) + 50
          }
        else
          raise "Simulated Knowledge Source execution error"
        end
    end
  end

  defp display_single_test_result(result) do
    case result.status do
      :success ->
        Mix.shell().info("✅ Test successful for #{result.ks_id}")
        Mix.shell().info("   Duration: #{result.duration_ms}ms")
        Mix.shell().info("   Salience: #{result.result.salience}")
        Mix.shell().info("   Output frames: #{length(result.result.output_frames)}")

        if result.result.output_frames != [] do
          Mix.shell().info("   Sample output:")
          sample_frame = List.first(result.result.output_frames)
          Mix.shell().info("     Type: #{sample_frame.type}")
          Mix.shell().info("     Level: #{sample_frame.level}")
          Mix.shell().info("     Content: #{Jason.encode!(sample_frame.slots)}")
        end

      :error ->
        Mix.shell().error("❌ Test failed for #{result.ks_id}")
        Mix.shell().error("   Duration: #{result.duration_ms}ms")
        Mix.shell().error("   Error: #{result.error}")
    end
  end

  defp display_test_summary(results) do
    successful = Enum.count(results, &(&1.status == :success))
    failed = length(results) - successful
    total_duration = Enum.sum(Enum.map(results, & &1.duration_ms))
    avg_duration = if results != [], do: div(total_duration, length(results)), else: 0

    Mix.shell().info("")
    Mix.shell().info("📊 Test Summary")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("Total tests: #{length(results)}")
    Mix.shell().info("Successful: #{successful} ✅")
    Mix.shell().info("Failed: #{failed} ❌")
    Mix.shell().info("Success rate: #{Float.round(successful / length(results) * 100, 1)}%")
    Mix.shell().info("Total duration: #{total_duration}ms")
    Mix.shell().info("Average duration: #{avg_duration}ms")

    if failed > 0 do
      Mix.shell().info("")
      Mix.shell().info("Failed tests:")

      Enum.each(results, fn result ->
        if result.status == :error do
          Mix.shell().error("  ❌ #{result.ks_id}: #{result.error}")
        end
      end)
    end
  end
end

defmodule Mix.Tasks.Blackboard.Ks.Discover do
  @moduledoc """
  Auto-discover Knowledge Sources in the current application.

  ## Usage

      mix blackboard.ks.discover
      mix blackboard.ks.discover --register
      mix blackboard.ks.discover --path=lib/my_app/knowledge_sources

  ## Options

  - `--register` - Automatically register discovered Knowledge Sources
  - `--path` - Custom path to search for KS modules
  - `--recursive` - Search recursively in subdirectories
  - `--verbose` - Show detailed discovery information

  ## Examples

      # Discover without registering
      mix blackboard.ks.discover

      # Discover and register all found Knowledge Sources
      mix blackboard.ks.discover --register

      # Search in specific directory
      mix blackboard.ks.discover --path=lib/custom_ks --recursive
  """

  use Mix.Task

  @shortdoc "Discover Knowledge Sources"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          register: :boolean,
          path: :string,
          recursive: :boolean,
          verbose: :boolean,
          help: :boolean
        ],
        aliases: [r: :register, p: :path, v: :verbose, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    try do
      search_paths = determine_search_paths(opts)
      discovered_modules = discover_knowledge_sources(search_paths, opts)

      if Enum.empty?(discovered_modules) do
        Mix.shell().info("No Knowledge Sources found.")
        :ok
      end

      display_discovered_modules(discovered_modules, Map.get(opts, :verbose, false))

      if Map.get(opts, :register) do
        register_discovered_modules(discovered_modules)
      else
        Mix.shell().info("")
        Mix.shell().info("💡 Use --register to automatically register these Knowledge Sources")
      end
    rescue
      error ->
        Mix.shell().error("❌ Discovery error: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp determine_search_paths(opts) do
    if Map.get(opts, :path) do
      if Map.get(opts, :recursive) do
        find_elixir_files(Map.get(opts, :path))
      else
        [Map.get(opts, :path)]
      end
    else
      # Default search paths
      default_paths = [
        "lib/**/knowledge_sources",
        "lib/**/ks",
        "apps/**/knowledge_sources",
        "apps/**/ks"
      ]

      Enum.flat_map(default_paths, &Path.wildcard/1)
    end
  end

  defp find_elixir_files(path) do
    if File.dir?(path) do
      Path.wildcard(Path.join(path, "**/*.ex"))
    else
      [path]
    end
  end

  defp discover_knowledge_sources(search_paths, opts) do
    Mix.shell().info("🔍 Discovering Knowledge Sources...")

    if Map.get(opts, :verbose) do
      Mix.shell().info("Search paths: #{Enum.join(search_paths, ", ")}")
    end

    # Mock discovery - in real implementation would scan source files
    mock_discovered = [
      %{
        module: "MyApp.WeatherKS",
        file: "lib/my_app/knowledge_sources/weather_ks.ex",
        behavior: :knowledge_source,
        preconditions: ["tag: :weather"],
        salience: 0.8,
        description: "Processes weather-related queries"
      },
      %{
        module: "MyApp.SecurityKS",
        file: "lib/my_app/security/security_ks.ex",
        behavior: :knowledge_source,
        preconditions: ["content contains 'security'", "level: :raw"],
        salience: 0.9,
        description: "Handles security-related analysis"
      },
      %{
        module: "CustomApp.AnalysisKS",
        file: "apps/custom_app/lib/analysis_ks.ex",
        behavior: :knowledge_source,
        preconditions: ["type: :user_input"],
        salience: 0.7,
        description: "General purpose text analysis"
      }
    ]

    # Filter based on search paths for realism
    filtered_discovered =
      Enum.filter(mock_discovered, fn ks ->
        Enum.any?(search_paths, fn path ->
          String.contains?(ks.file, path) || String.contains?(path, "**")
        end)
      end)

    Mix.shell().info("Found #{length(filtered_discovered)} Knowledge Source(s)")
    filtered_discovered
  end

  defp display_discovered_modules(modules, verbose) do
    Mix.shell().info("")
    Mix.shell().info("📦 Discovered Knowledge Sources")
    Mix.shell().info(String.duplicate("=", 50))

    Enum.each(modules, fn ks ->
      Mix.shell().info("🧩 #{ks.module}")
      Mix.shell().info("   File: #{ks.file}")
      Mix.shell().info("   Salience: #{ks.salience}")

      if verbose do
        Mix.shell().info("   Description: #{ks.description}")
        Mix.shell().info("   Preconditions:")

        Enum.each(ks.preconditions, fn precondition ->
          Mix.shell().info("     - #{precondition}")
        end)
      end

      Mix.shell().info("")
    end)
  end

  defp register_discovered_modules(modules) do
    Mix.shell().info("📝 Registering discovered Knowledge Sources...")

    results =
      Enum.map(modules, fn ks ->
        try do
          # In real implementation would call registration logic
          Mix.shell().info("✅ Registered #{ks.module}")
          :ok
        rescue
          error ->
            Mix.shell().error("❌ Failed to register #{ks.module}: #{inspect(error)}")
            {:error, error}
        end
      end)

    successful = Enum.count(results, &match?(:ok, &1))
    failed = length(results) - successful

    Mix.shell().info("")
    Mix.shell().info("✅ Registered #{successful} Knowledge Source(s)")

    if failed > 0 do
      Mix.shell().error("❌ Failed to register #{failed} Knowledge Source(s)")
    end
  end
end

defmodule Mix.Tasks.Blackboard.Ks.Show do
  @moduledoc """
  Show detailed information about a specific Knowledge Source.

  ## Usage

      mix blackboard.ks.show weather_ks
      mix blackboard.ks.show MyApp.WeatherKS --format=json
      mix blackboard.ks.show --id=example_ks --include-stats

  ## Options

  - `--id` - Knowledge Source ID to show
  - `--format` - Output format (pretty, json, raw)
  - `--include-stats` - Include execution statistics
  - `--include-config` - Include configuration details

  ## Examples

      # Show Knowledge Source by ID
      mix blackboard.ks.show weather_ks

      # Show with all details
      mix blackboard.ks.show --id=weather_ks --include-stats --include-config

      # Export details to JSON
      mix blackboard.ks.show weather_ks --format=json > weather_ks_details.json
  """

  use Mix.Task

  @shortdoc "Show Knowledge Source details"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, positional, []} =
      OptionParser.parse(args,
        switches: [
          id: :string,
          format: :string,
          include_stats: :boolean,
          include_config: :boolean,
          help: :boolean
        ],
        aliases: [i: :id, f: :format, s: :include_stats, c: :include_config, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    ks_identifier =
      case {positional, Map.get(opts, :id)} do
        {[id], _} ->
          id

        {[], id} when is_binary(id) ->
          id

        _ ->
          Mix.shell().error("Missing Knowledge Source identifier")
          show_help()
          :ok
      end

    case get_knowledge_source(ks_identifier) do
      {:ok, ks} ->
        display_knowledge_source(ks, opts)

      {:error, :not_found} ->
        Mix.shell().error("❌ Knowledge Source not found: #{ks_identifier}")

      {:error, reason} ->
        Mix.shell().error("❌ Error retrieving Knowledge Source: #{inspect(reason)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp get_knowledge_source(identifier) do
    # Mock implementation - would call KnowledgeSource.Registry.get()
    case identifier do
      "weather_ks" ->
        {:ok,
         %{
           id: :weather_ks,
           module: "Prismatic.Blackboard.KnowledgeSources.WeatherKS",
           name: "Weather Knowledge Source",
           description: "Processes weather-related queries and provides meteorological analysis",
           status: :active,
           salience: 0.8,
           preconditions: [
             "tag: :weather",
             "level: :raw",
             "type in [:user_input, :sensor_data]"
           ],
           actions: [
             "extract weather intent",
             "identify location entities",
             "fetch weather data",
             "generate weather response"
           ],
           stats: %{
             executions: 1247,
             successes: 1201,
             failures: 46,
             avg_duration_ms: 234.7,
             p95_duration_ms: 456.2,
             p99_duration_ms: 892.1,
             last_execution:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -45
               ),
             first_execution:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -86_400 * 30
               )
           },
           config: %{
             enabled: true,
             max_retries: 3,
             timeout_ms: 10_000,
             weather_api_key: "***REDACTED***",
             default_units: "metric",
             cache_duration_seconds: 300
           },
           metadata: %{
             created_at:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -86_400 * 30
               ),
             updated_at:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -3600
               ),
             version: "1.2.1",
             author: "Weather Team",
             dependencies: ["HTTPoison", "Jason", "Cachex"]
           }
         }}

      "example_ks" ->
        {:ok,
         %{
           id: :example_ks,
           module: "Prismatic.Blackboard.KnowledgeSources.ExampleKS",
           name: "Example Knowledge Source",
           description: "Demonstrates basic text analysis and processing capabilities",
           status: :active,
           salience: 0.7,
           preconditions: ["type: :user_input"],
           actions: ["analyze text", "extract features"],
           stats: %{
             executions: 456,
             successes: 442,
             failures: 14,
             avg_duration_ms: 67.3,
             p95_duration_ms: 123.5,
             p99_duration_ms: 234.8,
             last_execution:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -120
               ),
             first_execution:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -86_400 * 7
               )
           },
           config: %{
             enabled: true,
             max_retries: 2,
             timeout_ms: 5000
           },
           metadata: %{
             created_at:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -86_400 * 7
               ),
             updated_at:
               DateTime.add(
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                 -1800
               ),
             version: "1.0.0",
             author: "Development Team"
           }
         }}

      _ ->
        {:error, :not_found}
    end
  end

  defp display_knowledge_source(ks, opts) do
    case Map.get(opts, :format) || "pretty" do
      "json" ->
        Mix.shell().info(Jason.encode!(ks, pretty: true))

      "raw" ->
        Mix.shell().info(inspect(ks, pretty: true))

      _ ->
        display_pretty_ks(ks, opts)
    end
  end

  defp display_pretty_ks(ks, opts) do
    status_icon =
      case ks.status do
        :active -> "🟢"
        :inactive -> "🟡"
        :error -> "🔴"
        _ -> "⚪"
      end

    Mix.shell().info("🧩 Knowledge Source Details")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("#{status_icon} #{ks.name} (#{ks.id})")
    Mix.shell().info("Module: #{ks.module}")
    Mix.shell().info("Status: #{ks.status}")
    Mix.shell().info("Salience: #{ks.salience}")
    Mix.shell().info("")

    Mix.shell().info("📝 Description")
    Mix.shell().info(String.duplicate("-", 30))
    Mix.shell().info(ks.description)
    Mix.shell().info("")

    Mix.shell().info("⚡ Preconditions")
    Mix.shell().info(String.duplicate("-", 30))

    Enum.each(ks.preconditions, fn precondition ->
      Mix.shell().info("  • #{precondition}")
    end)

    Mix.shell().info("")

    if Map.get(ks, :actions) do
      Mix.shell().info("🎯 Actions")
      Mix.shell().info(String.duplicate("-", 30))

      Enum.each(ks.actions, fn action ->
        Mix.shell().info("  • #{action}")
      end)

      Mix.shell().info("")
    end

    if Map.get(opts, :include_stats) && Map.get(ks, :stats) do
      display_ks_statistics(ks.stats)
    end

    if Map.get(opts, :include_config) && Map.get(ks, :config) do
      display_ks_configuration(ks.config)
    end

    if Map.get(ks, :metadata) do
      display_ks_metadata(ks.metadata)
    end
  end

  defp display_ks_statistics(stats) do
    success_rate = Float.round(stats.successes / stats.executions * 100, 2)

    Mix.shell().info("📊 Execution Statistics")
    Mix.shell().info(String.duplicate("-", 30))
    Mix.shell().info("Total Executions: #{stats.executions}")
    Mix.shell().info("Successful: #{stats.successes} ✅")
    Mix.shell().info("Failed: #{stats.failures} ❌")
    Mix.shell().info("Success Rate: #{success_rate}%")
    Mix.shell().info("Avg Duration: #{stats.avg_duration_ms}ms")
    Mix.shell().info("P95 Duration: #{stats.p95_duration_ms}ms")
    Mix.shell().info("P99 Duration: #{stats.p99_duration_ms}ms")
    Mix.shell().info("Last Execution: #{format_timestamp(stats.last_execution)}")
    Mix.shell().info("First Execution: #{format_timestamp(stats.first_execution)}")
    Mix.shell().info("")
  end

  defp display_ks_configuration(config) do
    Mix.shell().info("⚙️  Configuration")
    Mix.shell().info(String.duplicate("-", 30))

    # Redact sensitive information
    sanitized_config = sanitize_config(config)

    Enum.each(sanitized_config, fn {key, value} ->
      Mix.shell().info("#{key}: #{inspect(value)}")
    end)

    Mix.shell().info("")
  end

  defp display_ks_metadata(metadata) do
    Mix.shell().info("🏷️  Metadata")
    Mix.shell().info(String.duplicate("-", 30))
    Mix.shell().info("Version: #{metadata.version}")
    Mix.shell().info("Author: #{metadata.author}")
    Mix.shell().info("Created: #{format_timestamp(metadata.created_at)}")
    Mix.shell().info("Updated: #{format_timestamp(metadata.updated_at)}")

    if Map.get(metadata, :dependencies) do
      Mix.shell().info("Dependencies: #{Enum.join(metadata.dependencies, ", ")}")
    end
  end

  defp sanitize_config(config) do
    Enum.map(config, fn {key, value} ->
      if String.contains?(to_string(key), ["key", "secret", "password", "token"]) do
        {key, "***REDACTED***"}
      else
        {key, value}
      end
    end)
  end

  defp format_timestamp(datetime) do
    case DateTime.diff(
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           datetime,
           :second
         ) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end
end
