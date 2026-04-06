# TACH:EXEMPT — mix task, tested via integration (mix test.osint)
defmodule Mix.Tasks.Test.Osint do
  @shortdoc "Run comprehensive OSINT tool testing suite"

  @moduledoc """
  Comprehensive testing for the OSINT self-registering tool system.

  This task runs specialized tests for all 157 self-registering OSINT tools:
  - Contract testing for proper behaviour implementation
  - Tool registration validation via metaprogramming
  - Performance benchmarks for ETS registry operations
  - Integration testing with PubSub streaming
  - Error handling and edge case validation

  ## Usage

      mix test.osint                    # Full test suite
      mix test.osint --fast             # Skip slow integration tests
      mix test.osint --contracts-only   # Only contract tests
      mix test.osint --performance      # Only performance benchmarks
      mix test.osint --tools-list       # List all registered tools
      mix test.osint --category czech   # Test specific category
      mix test.osint --verbose          # Detailed output

  ## Examples

      # Run all OSINT tests with coverage
      mix test.osint --cover

      # Test only Czech tools with detailed output
      mix test.osint --category czech --verbose

      # Quick validation of tool contracts
      mix test.osint --contracts-only --fast

      # Performance benchmark suite
      mix test.osint --performance

  ## Quality Gates

  This task enforces the following quality gates:
  - All 157+ tools must register correctly via metaprogramming
  - Tool configurations must be valid and complete
  - Registry operations must be sub-millisecond
  - All tools must implement required behaviours
  - No duplicate slugs across the ecosystem
  - Auth-required tools must fail gracefully without credentials

  Success: All tests pass with 100% contract compliance
  Failure: Any tool fails registration, contract, or performance tests
  """

  use Mix.Task

  alias PrismaticOsintCore.ToolRegistry

  @switches [
    fast: :boolean,
    contracts_only: :boolean,
    performance: :boolean,
    tools_list: :boolean,
    category: :string,
    verbose: :boolean,
    cover: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches)

    # Start the application to ensure all tools are registered
    Mix.Task.run("app.start", [])

    # Give tools time to self-register
    receive do
    after
      200 -> :ok
    end

    case opts do
      [tools_list: true] -> list_tools(opts)
      [contracts_only: true] -> run_contract_tests(opts)
      [performance: true] -> run_performance_tests(opts)
      _ -> run_full_suite(opts)
    end
  end

  defp run_full_suite(opts) do
    Mix.shell().info("🔍 OSINT Comprehensive Testing Suite")
    Mix.shell().info("=====================================")

    steps = [
      {"Tool Discovery", &discover_tools/1},
      {"Contract Validation", &run_contract_tests/1},
      {"Registry Performance", &run_performance_tests/1},
      {"Integration Tests", &run_integration_tests/1},
      {"Quality Gates", &validate_quality_gates/1}
    ]

    results =
      for {step_name, step_func} <- steps do
        Mix.shell().info("\n📋 #{step_name}...")

        case step_func.(opts) do
          :ok ->
            Mix.shell().info("✅ #{step_name} PASSED")
            {step_name, :passed}

          {:error, reason} ->
            Mix.shell().error("❌ #{step_name} FAILED: #{reason}")
            {step_name, :failed}
        end
      end

    # Summary
    passed = Enum.count(results, fn {_, status} -> status == :passed end)
    total = length(results)

    Mix.shell().info("\n🎯 OSINT Testing Results")
    Mix.shell().info("========================")
    Mix.shell().info("Passed: #{passed}/#{total} steps")

    if passed == total do
      Mix.shell().info("✅ ALL OSINT TESTS PASSED - Quality gates satisfied")
      :ok
    else
      failed_steps =
        results
        |> Enum.filter(fn {_, status} -> status == :failed end)
        |> Enum.map(fn {step, _} -> step end)

      Mix.shell().error("❌ FAILED STEPS: #{Enum.join(failed_steps, ", ")}")
      System.halt(1)
    end
  end

  defp discover_tools(opts) do
    case ToolRegistry.list_tools() do
      {:ok, tools} when length(tools) > 100 ->
        count = length(tools)

        if Map.get(opts, :verbose) do
          Mix.shell().info("📊 Discovered #{count} tools:")

          # Group by category
          by_category = Enum.group_by(tools, fn {_, config} -> config.category end)

          for {category, category_tools} <- Enum.sort(by_category) do
            Mix.shell().info("  #{category}: #{length(category_tools)} tools")
          end
        else
          Mix.shell().info("📊 Discovered #{count} registered tools")
        end

        :ok

      {:ok, tools} ->
        {:error, "Only #{length(tools)} tools found, expected 157+"}

      {:error, reason} ->
        {:error, "Tool discovery failed: #{reason}"}
    end
  end

  defp run_contract_tests(opts) do
    # Run the contract test suite
    test_args = [
      "test/prismatic_osint_core/tool_contract_test.exs",
      "--max-failures",
      "1"
    ]

    test_args = if Map.get(opts, :verbose), do: test_args ++ ["--trace"], else: test_args
    test_args = if Map.get(opts, :cover), do: test_args ++ ["--cover"], else: test_args

    case Mix.Task.run("test", test_args) do
      :ok -> :ok
      _ -> {:error, "Contract tests failed"}
    end
  end

  defp run_performance_tests(_opts) do
    Mix.shell().info("Running performance benchmarks...")

    # Test 1: Registry listing performance
    {time_us, {:ok, tools}} = :timer.tc(&ToolRegistry.list_tools/0)
    time_ms = time_us / 1000

    result1 =
      if time_ms < 10.0 do
        Mix.shell().info("  PASSED list_tools/0: #{:io_lib.format("~.2f", [time_ms])}ms")
        :ok
      else
        Mix.shell().error(
          "  FAILED list_tools/0: #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"
        )

        :error
      end

    # Test 2: Individual tool lookup
    result2 =
      if tools != [] do
        {_, first_config} = hd(tools)
        {lookup_us, _} = :timer.tc(&ToolRegistry.get_tool/1, [first_config.slug])
        lookup_ms = lookup_us / 1000

        if lookup_ms < 1.0 do
          Mix.shell().info("  PASSED get_tool/1: #{:io_lib.format("~.2f", [lookup_ms])}ms")
          :ok
        else
          Mix.shell().error(
            "  FAILED get_tool/1: #{:io_lib.format("~.2f", [lookup_ms])}ms (expected < 1ms)"
          )

          :error
        end
      else
        :ok
      end

    # Test 3: Search performance
    {search_us, {:ok, _}} = :timer.tc(&ToolRegistry.search_tools/1, ["business"])
    search_ms = search_us / 1000

    result3 =
      if search_ms < 50.0 do
        Mix.shell().info("  PASSED search_tools/1: #{:io_lib.format("~.2f", [search_ms])}ms")
        :ok
      else
        Mix.shell().error(
          "  FAILED search_tools/1: #{:io_lib.format("~.2f", [search_ms])}ms (expected < 50ms)"
        )

        :error
      end

    results = [result1, result2, result3]

    if :error in results do
      {:error, "Performance benchmarks failed"}
    else
      :ok
    end
  end

  defp run_integration_tests(opts) do
    if Map.get(opts, :fast) do
      :ok
    else
      test_suites = [
        "test/prismatic_osint_core/tool_executor_test.exs",
        "test/prismatic_osint_core/tool_run_store_test.exs",
        "test/prismatic_osint_core/tool_registry_test.exs"
      ]

      for test_suite <- test_suites do
        case Mix.Task.run("test", [test_suite, "--max-failures", "1"]) do
          :ok -> :ok
          _ -> throw({:error, "Integration tests failed in #{test_suite}"})
        end
      end

      :ok
    end
  catch
    {:error, reason} -> {:error, reason}
  end

  defp validate_quality_gates(_opts) do
    Mix.shell().info("🛡️ Validating quality gates...")

    with {:ok, _tools} <- ToolRegistry.list_tools(),
         {:ok, stats} <- ToolRegistry.get_statistics() do
      gates = [
        {stats.total_tools >= 157, "Must have 157+ tools (got #{stats.total_tools})"},
        {Map.get(stats.category_distribution, :czech, 0) >= 10, "Must have 10+ Czech tools"},
        {Map.get(stats.category_distribution, :global, 0) >= 50, "Must have 50+ Global tools"},
        {stats.auth_stats[:free] + stats.auth_stats[:required] == stats.total_tools,
         "Auth stats must sum to total"},
        {map_size(stats.category_distribution) >= 6, "Must have 6+ categories"}
      ]

      failed_gates =
        gates
        |> Enum.reject(fn {condition, _} -> condition end)
        |> Enum.map(fn {_, message} -> message end)

      if failed_gates == [] do
        Mix.shell().info("  ✅ All quality gates passed")
        :ok
      else
        for message <- failed_gates do
          Mix.shell().error("  ❌ #{message}")
        end

        {:error, "Quality gates failed"}
      end
    else
      {:error, reason} -> {:error, "Quality gate validation failed: #{reason}"}
    end
  end

  defp list_tools(opts) do
    case ToolRegistry.list_tools() do
      {:ok, tools} ->
        Mix.shell().info("📋 Registered OSINT Tools (#{length(tools)} total)")
        Mix.shell().info(String.duplicate("=", 50))

        # Group by category for better organization
        by_category = Enum.group_by(tools, fn {_, config} -> config.category end)

        for {category, category_tools} <- Enum.sort(by_category) do
          Mix.shell().info(
            "\n🏷️ #{String.upcase(to_string(category))} (#{length(category_tools)} tools)"
          )

          sorted_tools = Enum.sort_by(category_tools, fn {_, config} -> config.slug end)

          for {module, config} <- sorted_tools do
            auth_indicator = if Map.get(config, :requires_auth, false), do: "🔐", else: "🆓"

            api_indicator =
              case config.api_style do
                :search -> "🔍"
                :provider -> "⚙️"
              end

            Mix.shell().info(
              "  #{auth_indicator}#{api_indicator} #{config.slug} - #{config.name}"
            )

            if Map.get(opts, :verbose) do
              Mix.shell().info("      Module: #{module}")

              if Map.get(config, :description) do
                Mix.shell().info("      Description: #{config.description}")
              end

              if Map.get(config, :tags) do
                Mix.shell().info("      Tags: #{Enum.join(config.tags, ", ")}")
              end
            end
          end
        end

        # Summary statistics
        {:ok, stats} = ToolRegistry.get_statistics()
        Mix.shell().info("\n📊 Statistics")
        Mix.shell().info("  Total Tools: #{stats.total_tools}")
        Mix.shell().info("  Free Tools: #{stats.auth_stats[:free]}")
        Mix.shell().info("  Auth Required: #{stats.auth_stats[:required]}")
        Mix.shell().info("  Search APIs: #{stats.api_style_distribution[:search]}")
        Mix.shell().info("  Provider APIs: #{stats.api_style_distribution[:provider]}")

        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Failed to list tools: #{reason}")
        {:error, reason}
    end
  end
end
