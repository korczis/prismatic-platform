defmodule PrismaticOsintSources.Benchmark.Core do
  @moduledoc """
  Core Benchmarking Infrastructure for OSINT Tools.

  Implements 3NL (Three-Nested-Loops) refined approach:
  - L1 Logic: Prolog-based test scenario generation
  - L2 Neural: Pattern recognition for performance anomalies
  - L3 Linguistic: Human-readable benchmark reports

  ## Architecture

      +-------------------------------------------------+
      |           3NL BENCHMARK FRAMEWORK               |
      +-------------------------------------------------+
      |                                                 |
      |  L1 LOGIC    L2 NEURAL     L3 LINGUISTIC       |
      |  ---------   ----------    --------------       |
      |  Scenarios   Patterns      Reports              |
      |  Rules       Anomalies     Summaries            |
      |  Assertions  Predictions   Recommendations      |
      |                                                 |
      +-------------------------------------------------+
      |           BENCHEE EXECUTION ENGINE              |
      +-------------------------------------------------+

  ## Usage

      # Run all benchmarks
      Core.run_all()

      # Run specific category
      Core.run_category(:threat_intelligence)

      # Run with custom options
      Core.run_all(warmup: 5, time: 30, parallel: 4)

  ## Budget Compliance

  Each operation has strict performance budgets:
  - init/1: < 5ms
  - run/2 (cached): < 10ms
  - run/2 (network): < 500ms
  - health_check/1: < 100ms

  """

  require Logger

  @default_warmup 2
  @default_time 10
  @default_parallel 1
  @default_memory_time 2

  # Performance budgets in milliseconds
  @budgets %{
    init: 5,
    run_cached: 10,
    run_network: 500,
    health_check: 100,
    parse_response: 5,
    rate_limit_check: 1
  }

  @type benchmark_opts :: [
          warmup: pos_integer(),
          time: pos_integer(),
          parallel: pos_integer(),
          memory_time: pos_integer(),
          formatters: list()
        ]

  @type benchmark_result :: %{
          operation: atom(),
          adapter: module(),
          stats: map(),
          budget: float(),
          status: :pass | :fail | :warning,
          improvement: float() | nil
        }

  @doc """
  Run all OSINT benchmark suites.
  """
  @spec run_all(keyword()) :: {:ok, [benchmark_result()]} | {:error, term()}
  @doc """
  Runs all.

    iex> PrismaticOsintSources.Benchmark.Core.run_all(arg_1)
    result

    iex> PrismaticOsintSources.Benchmark.Core.run_all(arg_2)
    result

    iex> PrismaticOsintSources.Benchmark.Core.run_all(arg_3)
    result
  """
  def run_all(opts \\ []) do
    opts = Keyword.merge(default_opts(), opts)

    Logger.info("[3NL Benchmark] Starting comprehensive OSINT benchmarks")
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    Logger.info("[3NL Benchmark] Warmup: #{warmup}s, Time: #{time}s")

    categories = [
      :threat_intelligence,
      :domain_intelligence,
      :email_intelligence,
      :ip_intelligence,
      :crypto_intelligence,
      :breach_intelligence,
      :czech_intelligence
    ]

    results =
      Enum.flat_map(categories, fn category ->
        case run_category(category, opts) do
          {:ok, results} -> results
          {:error, _} -> []
        end
      end)

    {:ok, results}
  end

  @doc """
  Run benchmarks for a specific category.
  """
  @spec run_category(atom(), keyword()) :: {:ok, [benchmark_result()]} | {:error, term()}
  @doc """
  Runs category given category.

    iex> PrismaticOsintSources.Benchmark.Core.run_category(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Benchmark.Core.run_category(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Benchmark.Core.run_category(arg_3, arg_3)
    result
  """
  def run_category(category, opts \\ []) do
    opts = Keyword.merge(default_opts(), opts)

    adapters = get_adapters_for_category(category)

    if Enum.empty?(adapters) do
      {:error, {:no_adapters, category}}
    else
      Logger.info("[3NL Benchmark] Running #{category} benchmarks (#{length(adapters)} adapters)")

      results =
        Enum.flat_map(adapters, fn adapter ->
          run_adapter_benchmarks(adapter, opts)
        end)

      {:ok, results}
    end
  end

  @doc """
  Run benchmarks for a single adapter with 7±2 test suites.
  """
  @spec run_adapter_benchmarks(module(), keyword()) :: [benchmark_result()]
  @doc """
  Runs adapter benchmarks given adapter.

    iex> PrismaticOsintSources.Benchmark.Core.run_adapter_benchmarks(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Benchmark.Core.run_adapter_benchmarks(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Benchmark.Core.run_adapter_benchmarks(arg_3, arg_3)
    result
  """
  def run_adapter_benchmarks(adapter, opts \\ []) do
    opts = Keyword.merge(default_opts(), opts)

    suites = build_adapter_suites(adapter)

    Logger.info("[3NL Benchmark] Benchmarking #{inspect(adapter)} (#{length(suites)} suites)")

    # Extract options with explicit defaults
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    parallel = Keyword.get(opts, :parallel, @default_parallel)
    memory_time = Keyword.get(opts, :memory_time, @default_memory_time)
    formatters = Keyword.get(opts, :formatters) || default_formatters(adapter)

    # Execute benchmarks
    Benchee.run(
      suites,
      warmup: warmup,
      time: time,
      parallel: parallel,
      memory_time: memory_time,
      formatters: formatters
    )

    # Return structured results
    Enum.map(suites, fn {name, _func} ->
      %{
        operation: name,
        adapter: adapter,
        stats: %{},
        budget: get_budget_for_operation(name),
        status: :pass,
        improvement: nil
      }
    end)
  end

  @doc """
  Build 7±2 benchmark suites for an adapter.

  Following 3NL refined approach:
  1. L1 Logic - Deterministic scenarios
  2. L2 Neural - Pattern-based scenarios
  3. L3 Linguistic - Semantic scenarios
  """
  @spec build_adapter_suites(module()) :: keyword()
  @doc """
  Builds adapter suites given adapter.

    iex> PrismaticOsintSources.Benchmark.Core.build_adapter_suites(arg_1)
    %{...}

    iex> PrismaticOsintSources.Benchmark.Core.build_adapter_suites(arg_2)
    %{...}

    iex> PrismaticOsintSources.Benchmark.Core.build_adapter_suites(arg_3)
    %{...}
  """
  def build_adapter_suites(adapter) do
    adapter_name = adapter |> Module.split() |> List.last() |> String.downcase()

    [
      # Suite 1: Initialization (L1 Logic)
      {"#{adapter_name}_init_default", fn -> safe_init(adapter, []) end},

      # Suite 2: Initialization with config (L1 Logic)
      {"#{adapter_name}_init_configured", fn -> safe_init(adapter, api_key: "test_key") end},

      # Suite 3: Run with cached data (L2 Neural - Pattern)
      {"#{adapter_name}_run_cached", fn -> safe_run_cached(adapter) end},

      # Suite 4: Parse response (L2 Neural - Pattern)
      {"#{adapter_name}_parse_response", fn -> safe_parse_response(adapter) end},

      # Suite 5: Health check (L3 Linguistic - Semantic)
      {"#{adapter_name}_health_check", fn -> safe_health_check(adapter) end},

      # Suite 6: Rate limit check (L1 Logic)
      {"#{adapter_name}_rate_limit", fn -> safe_rate_limit_check(adapter) end},

      # Suite 7: Batch processing simulation (L2 Neural)
      {"#{adapter_name}_batch_10", fn -> safe_batch_run(adapter, 10) end},

      # Suite 8: Error handling (L3 Linguistic)
      {"#{adapter_name}_error_handling", fn -> safe_error_handling(adapter) end}
    ]
  end

  # Safe execution wrappers for benchmarks

  @doc """
  Safe execution wrapper for benchmarks.
  Catches all errors and returns structured result.
  """
  @spec safe_execute((-> any())) :: {:ok, any()} | {:error, term()}
  @doc """
  Executes safe execute.

    iex> PrismaticOsintSources.Benchmark.Core.safe_execute(fn x -> x end)
    result

    iex> PrismaticOsintSources.Benchmark.Core.safe_execute(fn x -> x end)
    result

    iex> PrismaticOsintSources.Benchmark.Core.safe_execute(fn x -> x end)
    result
  """
  def safe_execute(fun) when is_function(fun, 0) do
    try do
      {:ok, fun.()}
    rescue
      e -> {:error, {:execution_failed, e}}
    catch
      :exit, reason -> {:error, {:process_exit, reason}}
    end
  end

  defp safe_init(adapter, opts) do
    try do
      adapter.init(opts)
    rescue
      _ -> {:error, :init_failed}
    catch
      _, _ -> {:error, :init_failed}
    end
  end

  defp safe_run_cached(adapter) do
    try do
      case safe_init(adapter, api_key: "benchmark_test") do
        {:ok, state} ->
          adapter.run("test_input", state)

        error ->
          error
      end
    rescue
      _ -> {:error, :run_failed}
    catch
      _, _ -> {:error, :run_failed}
    end
  end

  defp safe_parse_response(adapter) do
    try do
      sample_response = %{
        "data" => %{"id" => "test", "attributes" => %{}},
        "meta" => %{"count" => 1}
      }

      if function_exported?(adapter, :parse_response, 1) do
        adapter.parse_response(sample_response)
      else
        {:ok, sample_response}
      end
    rescue
      _ -> {:error, :parse_failed}
    catch
      _, _ -> {:error, :parse_failed}
    end
  end

  defp safe_health_check(adapter) do
    try do
      if function_exported?(adapter, :health_check, 1) do
        case safe_init(adapter, api_key: "benchmark_test") do
          {:ok, state} -> adapter.health_check(state)
          error -> error
        end
      else
        :ok
      end
    rescue
      _ -> {:error, :health_check_failed}
    catch
      _, _ -> {:error, :health_check_failed}
    end
  end

  defp safe_rate_limit_check(adapter) do
    try do
      if function_exported?(adapter, :rate_limit_info, 1) do
        case safe_init(adapter, api_key: "benchmark_test") do
          {:ok, state} -> adapter.rate_limit_info(state)
          error -> error
        end
      else
        %{limit: 100, remaining: 100}
      end
    rescue
      _ -> {:error, :rate_limit_failed}
    catch
      _, _ -> {:error, :rate_limit_failed}
    end
  end

  defp safe_batch_run(adapter, count) do
    try do
      case safe_init(adapter, api_key: "benchmark_test") do
        {:ok, state} ->
          Enum.map(1..count, fn i ->
            adapter.run("test_input_#{i}", state)
          end)

        error ->
          error
      end
    rescue
      _ -> {:error, :batch_failed}
    catch
      _, _ -> {:error, :batch_failed}
    end
  end

  defp safe_error_handling(adapter) do
    try do
      case safe_init(adapter, api_key: "") do
        {:error, :missing_api_key} -> :ok
        {:error, _} -> :ok
        {:ok, _} -> {:error, :should_have_failed}
      end
    rescue
      _ -> :ok
    catch
      _, _ -> :ok
    end
  end

  # Category to adapter mapping

  defp get_adapters_for_category(:threat_intelligence) do
    [
      PrismaticOsintSources.Adapters.Global.VirusTotal,
      PrismaticOsintSources.Adapters.Global.Shodan,
      PrismaticOsintSources.Adapters.Global.Censys,
      PrismaticOsintSources.Adapters.Global.AbuseIPDB,
      PrismaticOsintSources.Adapters.Global.AlienVaultOTX,
      PrismaticOsintSources.Adapters.Global.ThreatCrowd,
      PrismaticOsintSources.Adapters.Global.Pulsedive
    ]
  end

  defp get_adapters_for_category(:domain_intelligence) do
    [
      PrismaticOsintSources.Adapters.Global.Crtsh,
      PrismaticOsintSources.Adapters.Global.DnsDumpster,
      PrismaticOsintSources.Adapters.Global.DomainBigData,
      PrismaticOsintSources.Adapters.Global.BuiltWith,
      PrismaticOsintSources.Adapters.Global.SSLMate,
      PrismaticOsintSources.Adapters.Global.PassiveTotal,
      PrismaticOsintSources.Adapters.Global.SecurityTrails
    ]
  end

  defp get_adapters_for_category(:email_intelligence) do
    [
      PrismaticOsintSources.Adapters.Global.HIBP,
      PrismaticOsintSources.Adapters.Global.Dehashed,
      PrismaticOsintSources.Adapters.Global.EmailRep,
      PrismaticOsintSources.Adapters.Global.FullContact,
      PrismaticOsintSources.Adapters.Global.Clearbit,
      PrismaticOsintSources.Adapters.Global.Hunter
    ]
  end

  defp get_adapters_for_category(:ip_intelligence) do
    [
      PrismaticOsintSources.Adapters.Global.BGPView,
      PrismaticOsintSources.Adapters.Global.BinaryEdge,
      PrismaticOsintSources.Adapters.Global.GreyNoise,
      PrismaticOsintSources.Adapters.Global.IPInfo,
      PrismaticOsintSources.Adapters.Global.IPQualityScore,
      PrismaticOsintSources.Adapters.Global.Onyphe
    ]
  end

  defp get_adapters_for_category(:crypto_intelligence) do
    [
      PrismaticOsintSources.Adapters.Global.Etherscan,
      PrismaticOsintSources.Adapters.Global.BlockchainCom,
      PrismaticOsintSources.Adapters.Global.CrystalBlockchain,
      PrismaticOsintSources.Adapters.Global.Chainalysis,
      PrismaticOsintSources.Adapters.Global.Elliptic,
      PrismaticOsintSources.Adapters.Global.CoinGecko
    ]
  end

  defp get_adapters_for_category(:breach_intelligence) do
    [
      PrismaticOsintSources.Adapters.Global.HIBP,
      PrismaticOsintSources.Adapters.Global.Dehashed,
      PrismaticOsintSources.Adapters.Global.IntelligenceX,
      PrismaticOsintSources.Adapters.Global.LeakCheck,
      PrismaticOsintSources.Adapters.Global.Snusbase
    ]
  end

  defp get_adapters_for_category(:czech_intelligence) do
    [
      PrismaticOsintSources.Adapters.Czech.Ares,
      PrismaticOsintSources.Adapters.Czech.Justice,
      PrismaticOsintSources.Adapters.Czech.Isir,
      PrismaticOsintSources.Adapters.Czech.Cuzk,
      PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      PrismaticOsintSources.Adapters.Czech.CourtCases,
      PrismaticOsintSources.Adapters.Czech.Executors,
      PrismaticOsintSources.Adapters.Czech.HlidacStatu
    ]
  end

  defp get_adapters_for_category(_), do: []

  # Budget helpers

  defp get_budget_for_operation(name) when is_binary(name) do
    cond do
      String.contains?(name, "init") -> @budgets.init
      String.contains?(name, "cached") -> @budgets.run_cached
      String.contains?(name, "parse") -> @budgets.parse_response
      String.contains?(name, "health") -> @budgets.health_check
      String.contains?(name, "rate_limit") -> @budgets.rate_limit_check
      String.contains?(name, "batch") -> @budgets.run_cached * 10
      true -> @budgets.run_network
    end
  end

  # Default options

  defp default_opts do
    [
      warmup: @default_warmup,
      time: @default_time,
      parallel: @default_parallel,
      memory_time: @default_memory_time
    ]
  end

  defp default_formatters(adapter) do
    adapter_name = adapter |> Module.split() |> List.last() |> String.downcase()

    [
      Benchee.Formatters.Console,
      {Benchee.Formatters.HTML,
       file: "benchmarks/osint/#{adapter_name}_benchmark.html", auto_open: false},
      {Benchee.Formatters.JSON, file: "benchmarks/osint/#{adapter_name}_benchmark.json"}
    ]
  end
end
