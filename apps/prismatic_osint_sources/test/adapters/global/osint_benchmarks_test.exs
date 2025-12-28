defmodule PrismaticOsintSources.Adapters.Global.OsintBenchmarksTest do
  @moduledoc """
  Comprehensive Benchee benchmark suite for ALL 84 global OSINT adapters.

  Measures initialization time, run time, and memory usage for each adapter.

  ## Running Benchmarks

      # Run all benchmarks
      mix test test/adapters/global/osint_benchmarks_test.exs --include benchmark

      # Run specific category
      mix test test/adapters/global/osint_benchmarks_test.exs --include threat_intel

  NMND Doctrine: Complete implementation, production-ready benchmarks.
  """

  use ExUnit.Case, async: false

  @moduletag :benchmark
  @moduletag timeout: 300_000

  # ============================================================================
  # Adapter Definitions by Category
  # ============================================================================

  @threat_intelligence [
    {PrismaticOsintSources.Adapters.Global.Shodan, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Censys,
     [api_id: "bench-id", api_secret: "bench-secret"]},
    {PrismaticOsintSources.Adapters.Global.VirusTotal, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.GreyNoise, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.URLScan, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.IntelligenceX, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.AlienVaultOTX, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Pulsedive, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.ThreatCrowd, []},
    {PrismaticOsintSources.Adapters.Global.ThreatFox, []}
  ]

  @domain_dns [
    {PrismaticOsintSources.Adapters.Global.SecurityTrails, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.DNSDumpster, []},
    {PrismaticOsintSources.Adapters.Global.Robtex, []},
    {PrismaticOsintSources.Adapters.Global.ViewDNS, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.CrtSh, []},
    {PrismaticOsintSources.Adapters.Global.DomainBigData, []},
    {PrismaticOsintSources.Adapters.Global.Whoisology, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.BuiltWith, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.PassiveTotal,
     [api_key: "bench-key", username: "bench"]},
    {PrismaticOsintSources.Adapters.Global.PublicWWW, [api_key: "bench-key"]}
  ]

  @email_social [
    {PrismaticOsintSources.Adapters.Global.HIBP, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Hunter, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.EmailRep, []},
    {PrismaticOsintSources.Adapters.Global.Dehashed,
     [api_key: "bench-key", email: "bench@example.com"]},
    {PrismaticOsintSources.Adapters.Global.SocialSearcher, [api_key: "bench-key"]}
  ]

  @ip_network [
    {PrismaticOsintSources.Adapters.Global.IPInfo, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.IPStack, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.IPData, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.IP2Location, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.IPQualityScore, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.AbuseIPDB, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Spamhaus, []},
    {PrismaticOsintSources.Adapters.Global.TeamCymru, []},
    {PrismaticOsintSources.Adapters.Global.BGPView, []},
    {PrismaticOsintSources.Adapters.Global.RIPEStat, []}
  ]

  @malware_phishing [
    {PrismaticOsintSources.Adapters.Global.URLHaus, []},
    {PrismaticOsintSources.Adapters.Global.PhishTank, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.MalwareBazaar, []},
    {PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing, [api_key: "bench-key"]}
  ]

  @code_vulnerability [
    {PrismaticOsintSources.Adapters.Global.GitHubCode, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.GitLabCode, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.NPMRegistry, []},
    {PrismaticOsintSources.Adapters.Global.PyPI, []},
    {PrismaticOsintSources.Adapters.Global.ExploitDB, []},
    {PrismaticOsintSources.Adapters.Global.NVD, []},
    {PrismaticOsintSources.Adapters.Global.Snyk, [api_key: "bench-key"]}
  ]

  @crypto_darkweb [
    {PrismaticOsintSources.Adapters.Global.Etherscan, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.BlockchainCom, []},
    {PrismaticOsintSources.Adapters.Global.WalletExplorer, []},
    {PrismaticOsintSources.Adapters.Global.CoinGecko, []},
    {PrismaticOsintSources.Adapters.Global.CoinMarketCap, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.BitcoinAbuse, []},
    {PrismaticOsintSources.Adapters.Global.Chainalysis, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.CrystalBlockchain, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Elliptic, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Ahmia, []}
  ]

  @geo_certificate [
    {PrismaticOsintSources.Adapters.Global.MaxMind, [api_key: "bench-key", account_id: "bench"]},
    {PrismaticOsintSources.Adapters.Global.BinaryEdge, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Onyphe, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.ZoomEye, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.SSLMate, []},
    {PrismaticOsintSources.Adapters.Global.WaybackMachine, []},
    {PrismaticOsintSources.Adapters.Global.CommonCrawl, []}
  ]

  @phone_image_search [
    {PrismaticOsintSources.Adapters.Global.Numverify, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.TwilioLookup,
     [account_sid: "bench-sid", auth_token: "bench-token"]},
    {PrismaticOsintSources.Adapters.Global.PhoneReputation, []},
    {PrismaticOsintSources.Adapters.Global.GoogleVision, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.TinEye, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.BingVisualSearch, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.ExifTool, []},
    {PrismaticOsintSources.Adapters.Global.GoogleCustomSearch,
     [api_key: "bench-key", cx: "bench-cx"]},
    {PrismaticOsintSources.Adapters.Global.DuckDuckGo, []},
    {PrismaticOsintSources.Adapters.Global.SpyOnWeb, [api_key: "bench-key"]}
  ]

  @company_news_person [
    {PrismaticOsintSources.Adapters.Global.Crunchbase, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.OpenCorporates, [api_token: "bench-token"]},
    {PrismaticOsintSources.Adapters.Global.Clearbit, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.Pipl, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.FullContact, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.NewsAPI, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.GDELT, []},
    {PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator, [access_token: "bench-token"]},
    {PrismaticOsintSources.Adapters.Global.ZoomInfo, [api_key: "bench-key"]},
    {PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry, []},
    {PrismaticOsintSources.Adapters.Global.CourtRecords, []}
  ]

  @all_adapters @threat_intelligence ++
                  @domain_dns ++
                  @email_social ++
                  @ip_network ++
                  @malware_phishing ++
                  @code_vulnerability ++
                  @crypto_darkweb ++
                  @geo_certificate ++
                  @phone_image_search ++
                  @company_news_person

  # ============================================================================
  # Benchmark: Initialization Performance
  # ============================================================================

  describe "Initialization Benchmarks" do
    @tag :benchmark
    @tag :init_bench
    test "benchmark init/1 for all adapters" do
      # Build benchmark map
      init_benchmarks =
        @all_adapters
        |> Enum.map(fn {adapter, opts} ->
          name = adapter.name() |> Atom.to_string()
          {name, fn -> adapter.init(opts) end}
        end)
        |> Enum.into(%{})

      # Run Benchee
      Benchee.run(
        init_benchmarks,
        warmup: 0.1,
        time: 0.5,
        memory_time: 0.2,
        parallel: 1,
        print: %{
          benchmarking: true,
          configuration: false,
          fast_warning: false
        },
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true},
          {Benchee.Formatters.HTML, file: "bench/osint_init_benchmarks.html", auto_open: false}
        ]
      )
    end
  end

  # ============================================================================
  # Benchmark: Threat Intelligence Category
  # ============================================================================

  describe "Threat Intelligence Benchmarks" do
    @tag :benchmark
    @tag :threat_intel
    test "benchmark threat intelligence adapters" do
      benchmarks =
        @threat_intelligence
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)
        |> Enum.map(fn {adapter, opts} ->
          {:ok, state} = adapter.init(opts)
          name = adapter.name() |> Atom.to_string()
          {name, fn -> adapter.run("8.8.8.8", state) end}
        end)
        |> Enum.into(%{})

      unless Enum.empty?(benchmarks) do
        Benchee.run(
          benchmarks,
          warmup: 0.1,
          time: 0.3,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end
    end
  end

  # ============================================================================
  # Benchmark: Domain/DNS Category
  # ============================================================================

  describe "Domain/DNS Benchmarks" do
    @tag :benchmark
    @tag :domain_dns
    test "benchmark domain/DNS adapters" do
      benchmarks =
        @domain_dns
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)
        |> Enum.map(fn {adapter, opts} ->
          {:ok, state} = adapter.init(opts)
          name = adapter.name() |> Atom.to_string()
          {name, fn -> adapter.run("example.com", state) end}
        end)
        |> Enum.into(%{})

      unless Enum.empty?(benchmarks) do
        Benchee.run(
          benchmarks,
          warmup: 0.1,
          time: 0.3,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end
    end
  end

  # ============================================================================
  # Benchmark: Email/Social Category
  # ============================================================================

  describe "Email/Social Benchmarks" do
    @tag :benchmark
    @tag :email_social
    test "benchmark email/social adapters" do
      benchmarks =
        @email_social
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)
        |> Enum.map(fn {adapter, opts} ->
          {:ok, state} = adapter.init(opts)
          name = adapter.name() |> Atom.to_string()
          {name, fn -> adapter.run("test@example.com", state) end}
        end)
        |> Enum.into(%{})

      unless Enum.empty?(benchmarks) do
        Benchee.run(
          benchmarks,
          warmup: 0.1,
          time: 0.3,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end
    end
  end

  # ============================================================================
  # Benchmark: IP/Network Category
  # ============================================================================

  describe "IP/Network Benchmarks" do
    @tag :benchmark
    @tag :ip_network
    test "benchmark IP/network adapters" do
      benchmarks =
        @ip_network
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)
        |> Enum.map(fn {adapter, opts} ->
          {:ok, state} = adapter.init(opts)
          name = adapter.name() |> Atom.to_string()
          {name, fn -> adapter.run("8.8.8.8", state) end}
        end)
        |> Enum.into(%{})

      unless Enum.empty?(benchmarks) do
        Benchee.run(
          benchmarks,
          warmup: 0.1,
          time: 0.3,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end
    end
  end

  # ============================================================================
  # Benchmark: Crypto/DarkWeb Category
  # ============================================================================

  describe "Crypto/DarkWeb Benchmarks" do
    @tag :benchmark
    @tag :crypto_darkweb
    test "benchmark crypto/darkweb adapters" do
      benchmarks =
        @crypto_darkweb
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)
        |> Enum.map(fn {adapter, opts} ->
          {:ok, state} = adapter.init(opts)
          name = adapter.name() |> Atom.to_string()

          subject =
            case adapter.name() do
              :etherscan -> "0x742d35Cc6634C0532925a3b844Bc9e7595f6c291"
              :blockchain_com -> "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa"
              :coingecko -> "bitcoin"
              _ -> "bitcoin"
            end

          {name, fn -> adapter.run(subject, state) end}
        end)
        |> Enum.into(%{})

      unless Enum.empty?(benchmarks) do
        Benchee.run(
          benchmarks,
          warmup: 0.1,
          time: 0.3,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end
    end
  end

  # ============================================================================
  # Benchmark: Company/News/Person Category
  # ============================================================================

  describe "Company/News/Person Benchmarks" do
    @tag :benchmark
    @tag :company_news
    test "benchmark company/news/person adapters" do
      benchmarks =
        @company_news_person
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)
        |> Enum.map(fn {adapter, opts} ->
          {:ok, state} = adapter.init(opts)
          name = adapter.name() |> Atom.to_string()

          subject =
            case adapter.name() do
              :crunchbase -> "stripe"
              :open_corporates -> "Apple Inc"
              :clearbit -> "elon@tesla.com"
              :newsapi -> "technology"
              :gdelt -> "Ukraine"
              _ -> "John Smith"
            end

          {name, fn -> adapter.run(subject, state) end}
        end)
        |> Enum.into(%{})

      unless Enum.empty?(benchmarks) do
        Benchee.run(
          benchmarks,
          warmup: 0.1,
          time: 0.3,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end
    end
  end

  # ============================================================================
  # Benchmark: All Adapters Combined
  # ============================================================================

  describe "All Adapters Combined Benchmark" do
    @tag :benchmark
    @tag :all_adapters
    @tag timeout: 600_000
    test "comprehensive benchmark of all 84 adapters" do
      # Initialize all adapters that can be initialized
      initialized =
        @all_adapters
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} -> true
            _ -> false
          end
        end)

      IO.puts(
        "\n📊 Running comprehensive benchmarks for #{length(initialized)}/#{length(@all_adapters)} adapters\n"
      )

      # Group by whether they require real API or can run offline
      {free_adapters, paid_adapters} =
        initialized
        |> Enum.split_with(fn {adapter, _opts} ->
          adapter.name() in [
            :threatcrowd,
            :threatfox,
            :dnsdumpster,
            :robtex,
            :crtsh,
            :domainbigdata,
            :emailrep,
            :spamhaus,
            :team_cymru,
            :bgpview,
            :ripestat,
            :urlhaus,
            :malware_bazaar,
            :npm_registry,
            :pypi,
            :exploit_db,
            :nvd,
            :blockchain_com,
            :walletexplorer,
            :coingecko,
            :bitcoinabuse,
            :ahmia,
            :sslmate,
            :wayback_machine,
            :common_crawl,
            :phone_reputation,
            :exif_tool,
            :duckduckgo,
            :gdelt,
            :beneficial_ownership_registry,
            :court_records
          ]
        end)

      # Benchmark free (no-auth) adapters
      if length(free_adapters) > 0 do
        IO.puts("🆓 Benchmarking #{length(free_adapters)} free (no-auth) adapters...")

        free_benchmarks =
          free_adapters
          |> Enum.map(fn {adapter, opts} ->
            {:ok, state} = adapter.init(opts)
            name = "#{adapter.name()}"
            {name, fn -> adapter.run("test-subject", state) end}
          end)
          |> Enum.into(%{})

        Benchee.run(
          free_benchmarks,
          warmup: 0.05,
          time: 0.2,
          memory_time: 0.1,
          parallel: 1,
          print: %{benchmarking: true, configuration: false}
        )
      end

      # Report paid adapters (require real API keys)
      if length(paid_adapters) > 0 do
        IO.puts(
          "\n💰 #{length(paid_adapters)} adapters require API keys (benchmark with real credentials):"
        )

        for {adapter, _opts} <- paid_adapters do
          IO.puts("   • #{adapter.name()}")
        end
      end

      # Final summary
      IO.puts("\n📈 Benchmark Summary:")
      IO.puts("   Total adapters: #{length(@all_adapters)}")
      IO.puts("   Free (benchmarked): #{length(free_adapters)}")
      IO.puts("   Paid (require API keys): #{length(paid_adapters)}")
    end
  end

  # ============================================================================
  # Memory Profile Tests
  # ============================================================================

  describe "Memory Profile Tests" do
    @tag :benchmark
    @tag :memory
    test "measure memory footprint of adapter states" do
      memory_profiles =
        @all_adapters
        |> Enum.map(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, state} ->
              size = :erts_debug.size(state) * :erlang.system_info(:wordsize)
              {adapter.name(), size}

            {:error, _} ->
              {adapter.name(), 0}
          end
        end)
        |> Enum.sort_by(fn {_name, size} -> -size end)

      IO.puts("\n📊 Memory Footprint per Adapter State:")
      IO.puts("─────────────────────────────────────")

      for {name, size} <- memory_profiles do
        size_kb = Float.round(size / 1024, 2)
        bar = String.duplicate("█", min(trunc(size / 100), 50))

        IO.puts(
          "#{String.pad_trailing(Atom.to_string(name), 30)} #{String.pad_leading("#{size_kb}KB", 10)} #{bar}"
        )
      end

      total_memory = Enum.sum(Enum.map(memory_profiles, fn {_, size} -> size end))
      IO.puts("─────────────────────────────────────")
      IO.puts("Total: #{Float.round(total_memory / 1024, 2)}KB")
    end
  end

  # ============================================================================
  # Throughput Tests
  # ============================================================================

  describe "Throughput Tests" do
    @tag :benchmark
    @tag :throughput
    test "measure throughput of free adapters" do
      free_adapters =
        @all_adapters
        |> Enum.filter(fn {adapter, opts} ->
          case adapter.init(opts) do
            {:ok, _} ->
              adapter.name() in [
                :threatcrowd,
                :duckduckgo,
                :gdelt,
                :npm_registry,
                :pypi
              ]

            _ ->
              false
          end
        end)

      if length(free_adapters) > 0 do
        IO.puts("\n⚡ Throughput Test (operations per second):")

        for {adapter, opts} <- free_adapters do
          {:ok, state} = adapter.init(opts)

          # Measure how many operations in 1 second
          start_time = System.monotonic_time(:millisecond)
          count = count_ops_in_time(adapter, state, 1000, 0)
          elapsed = System.monotonic_time(:millisecond) - start_time

          ops_per_sec = Float.round(count / (elapsed / 1000), 2)
          IO.puts("   #{adapter.name()}: #{ops_per_sec} ops/sec")
        end
      end
    end

    defp count_ops_in_time(adapter, state, max_time_ms, count) do
      start = System.monotonic_time(:millisecond)
      _result = adapter.run("test", state)
      elapsed = System.monotonic_time(:millisecond) - start

      if elapsed < max_time_ms do
        count_ops_in_time(adapter, state, max_time_ms - elapsed, count + 1)
      else
        count + 1
      end
    end
  end
end
