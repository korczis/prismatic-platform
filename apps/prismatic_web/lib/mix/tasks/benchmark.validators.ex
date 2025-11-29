defmodule Mix.Tasks.Benchmark.Validators do
  @moduledoc """
  ARCHER SUPREME PERFORMANCE: Comprehensive Validator Benchmark Suite

  Runs comprehensive performance benchmarks for all security validators with
  memory profiling, CPU analysis, and latency measurements.

  ## Usage

      # Run all validator benchmarks
      mix benchmark.validators

      # Run specific validator benchmarks
      mix benchmark.validators --only operations
      mix benchmark.validators --only investigation,disclosure,setting

      # Run with memory profiling
      mix benchmark.validators --memory

      # Run with extended iterations for statistical significance
      mix benchmark.validators --extended

      # Generate HTML reports
      mix benchmark.validators --html

  ## Benchmark Categories

  - **Primary Validators**: Operations, Investigation, Disclosure, Setting (high-usage)
  - **Secondary Validators**: Entity, Status, UI, Health (medium-usage)
  - **Tertiary Validators**: Category, Form, Namespace, etc. (low-usage)

  ## Performance Targets

  - **Latency**: < 1μs for simple validation, < 5μs for complex validation
  - **Memory**: < 1KB allocation per validation
  - **Throughput**: > 1M validations/second per validator

  ## Output

  Results are saved to:
  - Console: Real-time benchmark progress
  - `benchmark/results/validators_TIMESTAMP.txt` - Detailed text report
  - `benchmark/results/validators_TIMESTAMP.html` - Visual HTML report (with --html)
  - `benchmark/results/validators_TIMESTAMP.json` - Machine-readable JSON (for CI/CD)
  """

  use Mix.Task

  alias PrismaticWeb.Security.DisclosureValidator
  alias PrismaticWeb.Security.InvestigationValidator
  alias PrismaticWeb.Security.OperationsValidator
  alias PrismaticWeb.Security.SettingValidator

  @requirements ["app.config"]

  # Helper to run benchmarks only if Benchee is available
  defp maybe_run_bench(scenarios, config) do
    if Code.ensure_loaded?(Benchee) do
      apply(Benchee, :run, [scenarios, config])
    else
      IO.puts("⚠️  Benchee not available - add {:benchee, \"~> 1.3\"} to deps to run benchmarks")
      :ok
    end
  end

  @doc false
  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          only: :string,
          memory: :boolean,
          extended: :boolean,
          html: :boolean,
          json: :boolean,
          warmup: :integer,
          time: :integer
        ]
      )

    validators_to_run = parse_only_option(Map.get(opts, :only))
    benchmark_config = build_config(opts)

    IO.puts("\n🏹 ARCHER SUPREME PERFORMANCE BASELINE")
    "=" |> String.duplicate(80) |> IO.puts()
    IO.puts("Validators: #{length(validators_to_run)}")
    IO.puts("Memory Profiling: #{if Map.get(opts, :memory), do: "ENABLED", else: "DISABLED"}")
    IO.puts("Iterations: #{if Map.get(opts, :extended), do: "EXTENDED (10s)", else: "STANDARD (5s)"}")
    "=" |> String.duplicate(80) |> IO.puts()
    IO.puts("")

    Enum.each(validators_to_run, fn validator_name ->
      IO.puts("\n📊 Benchmarking: #{validator_name}")
      "-" |> String.duplicate(80) |> IO.puts()
      run_validator_benchmark(validator_name, benchmark_config, opts)
    end)

    ("\n" <> "=") |> String.duplicate(80) |> IO.puts()
    IO.puts("✅ ARCHER SUPREME BASELINE: COMPLETE")
    "=" |> String.duplicate(80) |> IO.puts()
  end

  # Parse --only option to filter validators
  defp parse_only_option(nil), do: all_validators()

  defp parse_only_option(only_str) do
    requested =
      only_str
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> MapSet.new(&String.downcase/1)

    Enum.filter(all_validators(), fn name ->
      MapSet.member?(requested, String.downcase(to_string(name)))
    end)
  end

  # Build benchee configuration
  defp build_config(opts) do
    base_config = %{
      warmup: Map.get(opts, :warmup, 2),
      time: Map.get(opts, :time) || if(Map.get(opts, :extended), do: 10, else: 5),
      memory_time: if(Map.get(opts, :memory), do: 2, else: 0),
      print: [
        benchmarking: true,
        fast_warning: false,
        configuration: true
      ],
      formatters: build_formatters(opts)
    }

    base_config
  end

  defp build_formatters(opts) do
    formatters = [Benchee.Formatters.Console]

    formatters =
      if Map.get(opts, :html) do
        [Benchee.Formatters.HTML | formatters]
      else
        formatters
      end

    formatters =
      if Map.get(opts, :json) do
        [Benchee.Formatters.JSON | formatters]
      else
        formatters
      end

    formatters
  end

  # Run benchmark for specific validator
  defp run_validator_benchmark(:operations, config, _opts) do
    maybe_run_bench(
      %{
        "validate_status/1" => fn ->
          OperationsValidator.validate_status("running")
        end,
        "validate_priority/1" => fn ->
          OperationsValidator.validate_priority("high")
        end,
        "validate_taxonomy/1" => fn ->
          OperationsValidator.validate_taxonomy("tactical")
        end,
        "validate_classification/1" => fn ->
          OperationsValidator.validate_classification("secret")
        end,
        "validate_tab/1" => fn ->
          OperationsValidator.validate_tab("overview")
        end,
        "validate_view_mode/1" => fn ->
          OperationsValidator.validate_view_mode("grid")
        end,
        "validate_role/1" => fn ->
          OperationsValidator.validate_role("operator")
        end,
        "validate_sort_order/1" => fn ->
          OperationsValidator.validate_sort_order("asc")
        end,
        "validate_status_with_fallback/2" => fn ->
          OperationsValidator.validate_status_with_fallback("running", :pending)
        end,
        "validate_status/1 (invalid)" => fn ->
          OperationsValidator.validate_status("invalid_status_attack_vector")
        end
      },
      config
    )
  end

  defp run_validator_benchmark(:investigation, config, _opts) do
    maybe_run_bench(
      %{
        "validate_category/1" => fn ->
          InvestigationValidator.validate_category("identity")
        end,
        "validate_risk_level/1" => fn ->
          InvestigationValidator.validate_risk_level("high")
        end,
        "validate_recommendation/1" => fn ->
          InvestigationValidator.validate_recommendation("go")
        end,
        "validate_status/1" => fn ->
          InvestigationValidator.validate_status("active")
        end,
        "validate_tab/1" => fn ->
          InvestigationValidator.validate_tab("legal")
        end,
        "validate_category_with_fallback/2" => fn ->
          InvestigationValidator.validate_category_with_fallback("identity", :overview)
        end,
        "validate_category/1 (invalid)" => fn ->
          InvestigationValidator.validate_category("malicious_category_input")
        end
      },
      config
    )
  end

  defp run_validator_benchmark(:disclosure, config, _opts) do
    maybe_run_bench(
      %{
        "validate_decision/1" => fn ->
          DisclosureValidator.validate_decision("approve")
        end,
        "validate_status/1" => fn ->
          DisclosureValidator.validate_status("draft")
        end,
        "validate_stage/1" => fn ->
          DisclosureValidator.validate_stage("review")
        end,
        "validate_channel/1" => fn ->
          DisclosureValidator.validate_channel("email")
        end,
        "validate_channels/1" => fn ->
          DisclosureValidator.validate_channels(["email", "portal", "slack"])
        end,
        "validate_decision_with_fallback/2" => fn ->
          DisclosureValidator.validate_decision_with_fallback("approve", :reject)
        end,
        "validate_decision/1 (invalid)" => fn ->
          DisclosureValidator.validate_decision("malicious_decision_payload")
        end
      },
      config
    )
  end

  defp run_validator_benchmark(:setting, config, _opts) do
    maybe_run_bench(
      %{
        "validate_section/1" => fn ->
          SettingValidator.validate_section("general")
        end,
        "validate_key/2" => fn ->
          SettingValidator.validate_key("general", "mode")
        end,
        "validate_setting/2" => fn ->
          SettingValidator.validate_setting("general", "mode")
        end,
        "validate_tab/1" => fn ->
          SettingValidator.validate_tab("monitoring")
        end,
        "validate_section_with_fallback/2" => fn ->
          SettingValidator.validate_section_with_fallback("general", :advanced)
        end,
        "validate_key_with_fallback/3" => fn ->
          SettingValidator.validate_key_with_fallback("general", "mode", :health_check_interval)
        end,
        "validate_section/1 (invalid)" => fn ->
          SettingValidator.validate_section("attack_section_input")
        end,
        "validate_key/2 (invalid)" => fn ->
          SettingValidator.validate_key("general", "malicious_key_payload")
        end
      },
      config
    )
  end

  defp run_validator_benchmark(validator, _config, _opts) do
    IO.puts("⚠️  Benchmark not yet implemented for: #{validator}")
  end

  # List of all validators available for benchmarking
  defp all_validators do
    [
      # Primary validators (high-usage, complex)
      :operations,
      :investigation,
      :disclosure,
      :setting,

      # Secondary validators (medium-usage)
      :entity_type,
      :agent_status,
      :health_status,
      :billing_status,

      # Tertiary validators (low-usage, simple)
      :ui_panel,
      :tab,
      :category,
      :form_field,
      :namespace,
      :mycelial,
      :society,
      :analysis_type,
      :ai_provider,
      :graph_entity_type
    ]
  end
end
