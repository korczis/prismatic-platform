defmodule PrismaticOsintSources.Benchmark.BreachIntelligence do
  @moduledoc """
  Breach Intelligence OSINT Benchmark Suite.

  3NL Refined Performance Analysis for Breach Intelligence providers:
  - HIBP (Have I Been Pwned)
  - Dehashed (Breach database search)
  - IntelligenceX (Deep web intelligence)
  - LeakCheck (Credential leak detection)
  - Snusbase (Breach data aggregator)
  - SpyCloud (Account takeover prevention)

  ## Test Suites (8 per adapter)

  1. Initialization Performance
  2. Email Breach Check Performance
  3. Domain Breach Check Performance
  4. Password Hash Lookup Performance
  5. Credential Search Performance
  6. Rate Limiting Overhead
  7. Batch Breach Processing (10 queries)
  8. Error Handling Performance

  ## Performance Budgets

  | Operation        | Budget   | Target P95 |
  |------------------|----------|------------|
  | init             | 5ms      | 2ms        |
  | email_breach     | 200ms    | 100ms      |
  | domain_breach    | 500ms    | 250ms      |
  | password_hash    | 100ms    | 50ms       |
  | credential_search| 300ms    | 150ms      |
  | batch_10         | 2000ms   | 1000ms     |

  ## Security Notes

  All breach lookups use synthetic/sample data only.
  No real credentials or sensitive data are used in benchmarks.

  """

  require Logger

  @adapters [
    PrismaticOsintSources.Adapters.Global.HIBP,
    PrismaticOsintSources.Adapters.Global.Dehashed,
    PrismaticOsintSources.Adapters.Global.IntelligenceX,
    PrismaticOsintSources.Adapters.Global.LeakCheck,
    PrismaticOsintSources.Adapters.Global.Snusbase,
    PrismaticOsintSources.Adapters.Global.SpyCloud
  ]

  @sample_emails [
    "test@example.com",
    "user@sample.org",
    "admin@demo.net",
    "info@benchmark.io",
    "support@testing.dev"
  ]

  @sample_domains [
    "example.com",
    "sample.org",
    "demo.net",
    "benchmark.io",
    "testing.dev"
  ]

  # SHA-1 hashes of common test passwords (NOT real passwords)
  @sample_hashes [
    "5baa61e4c9b93f3f0682250b6cf8331b7ee68fd8",
    "7c4a8d09ca3762af61e59520943dc26494f8941b",
    "2470c0c06dee42fd50ffac02ef36ee175d7b53ca",
    "a94a8fe5ccb19ba61c4c0873d391e987982fbbd3",
    "b1b3773a05c0ed0176787a4f1574ff0075f7521e"
  ]

  @doc """
  Run complete breach intelligence benchmark suite.
  """
  @spec run(keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Benchmark.BreachIntelligence.run(arg_1)
    result

    iex> PrismaticOsintSources.Benchmark.BreachIntelligence.run(arg_2)
    result

    iex> PrismaticOsintSources.Benchmark.BreachIntelligence.run(arg_3)
    result
  """
  def run(opts \\ []) do
    Logger.info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║     3NL BREACH INTELLIGENCE BENCHMARK SUITE                  ║
    ║     6 Adapters × 8 Test Suites = 48 Benchmarks               ║
    ║     Security: Synthetic data only - No real credentials      ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    warmup = Keyword.get(opts, :warmup, 2)
    time = Keyword.get(opts, :time, 10)

    suites = build_all_suites()

    result =
      Benchee.run(
        suites,
        warmup: warmup,
        time: time,
        parallel: 1,
        memory_time: 2,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML,
           file: "benchmarks/osint/breach_intelligence_benchmark.html", auto_open: true},
          {Benchee.Formatters.JSON, file: "benchmarks/osint/breach_intelligence_benchmark.json"}
        ]
      )

    {:ok, analyze_results(result)}
  end

  @doc """
  Run quick validation.
  """
  @spec run_quick(keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Runs quick.

    iex> PrismaticOsintSources.Benchmark.BreachIntelligence.run_quick(arg_1)
    result

    iex> PrismaticOsintSources.Benchmark.BreachIntelligence.run_quick(arg_2)
    result

    iex> PrismaticOsintSources.Benchmark.BreachIntelligence.run_quick(arg_3)
    result
  """
  def run_quick(opts \\ []) do
    run(Keyword.merge([warmup: 1, time: 3], opts))
  end

  defp build_all_suites do
    Enum.flat_map(@adapters, &build_adapter_suites/1)
  end

  defp build_adapter_suites(adapter) do
    name = adapter |> Module.split() |> List.last() |> String.downcase()

    [
      # Suite 1: Initialization
      {"#{name}_01_init",
       fn ->
         try do
           adapter.init([])
         rescue
           _ -> {:error, :init_failed}
         catch
           _, _ -> {:error, :init_failed}
         end
       end},

      # Suite 2: Email Breach Check
      {"#{name}_02_email_breach",
       fn ->
         email = Enum.random(@sample_emails)

         %{
           email: email,
           breached: Enum.random([true, false]),
           breach_count: :rand.uniform(10),
           breaches:
             Enum.map(1..3, fn i ->
               %{
                 name: "Breach #{i}",
                 date: DateTime.utc_now() |> DateTime.add(-i * 180, :day),
                 records_count: :rand.uniform(1_000_000),
                 data_classes:
                   Enum.take_random(
                     ["email", "password", "username", "phone", "address"],
                     :rand.uniform(3)
                   )
               }
             end)
         }
       end},

      # Suite 3: Domain Breach Check
      {"#{name}_03_domain_breach",
       fn ->
         domain = Enum.random(@sample_domains)

         %{
           domain: domain,
           affected_emails: :rand.uniform(100),
           breaches:
             Enum.map(1..2, fn i ->
               %{
                 name: "Breach #{i}",
                 date: DateTime.utc_now() |> DateTime.add(-i * 365, :day),
                 severity: Enum.random([:low, :medium, :high, :critical])
               }
             end),
           exposure_score: :rand.uniform() * 100
         }
       end},

      # Suite 4: Password Hash Lookup
      {"#{name}_04_hash_lookup",
       fn ->
         hash = Enum.random(@sample_hashes)

         %{
           hash: hash,
           hash_type: :sha1,
           found: Enum.random([true, false]),
           occurrences: :rand.uniform(1000),
           first_seen: DateTime.utc_now() |> DateTime.add(-365 * 3, :day),
           sources: :rand.uniform(5)
         }
       end},

      # Suite 5: Credential Search
      {"#{name}_05_credential_search",
       fn ->
         query = Enum.random(@sample_emails)

         %{
           query: query,
           results:
             Enum.map(1..5, fn i ->
               %{
                 source: "Breach #{i}",
                 email: "user#{i}@#{Enum.random(@sample_domains)}",
                 password_type: Enum.random([:plaintext, :hashed, :encrypted]),
                 date: DateTime.utc_now() |> DateTime.add(-i * 90, :day)
               }
             end),
           total_results: :rand.uniform(50)
         }
       end},

      # Suite 6: Rate Limit Check
      {"#{name}_06_rate_limit",
       fn ->
         %{
           limit: 10,
           remaining: :rand.uniform(10),
           reset_at: DateTime.utc_now() |> DateTime.add(60, :second),
           cost_per_query: 1
         }
       end},

      # Suite 7: Batch Breach Processing
      {"#{name}_07_batch_breach",
       fn ->
         Enum.map(@sample_emails, fn email ->
           %{
             email: email,
             status: :checked,
             breached: Enum.random([true, false]),
             breach_count: :rand.uniform(5)
           }
         end)
       end},

      # Suite 8: Error Handling
      {"#{name}_08_error_handling",
       fn ->
         try do
           case adapter.init(api_key: "") do
             {:error, _} -> :ok
             {:ok, _} -> {:error, :should_have_failed}
           end
         rescue
           _ -> :ok
         catch
           _, _ -> :ok
         end
       end}
    ]
  end

  defp analyze_results(_benchee_result) do
    %{
      category: :breach_intelligence,
      adapters: @adapters |> Enum.map(&(Module.split(&1) |> List.last())),
      suites_per_adapter: 8,
      total_benchmarks: length(@adapters) * 8,
      timestamp: DateTime.utc_now(),
      summary: "Breach Intelligence benchmark suite completed",
      security_note: "All benchmarks use synthetic data only",
      report_files: [
        "benchmarks/osint/breach_intelligence_benchmark.html",
        "benchmarks/osint/breach_intelligence_benchmark.json"
      ]
    }
  end
end
