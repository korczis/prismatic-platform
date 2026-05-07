defmodule PrismaticOsintSources.Adapters.Czech.BenchmarksCzechRegistriesTest do
  @moduledoc """
  Benchee performance benchmarks for Czech business registry adapters.

  Measures real-world performance characteristics:
  - API response times
  - Cache hit/miss performance
  - Parsing throughput
  - Rate limiter overhead
  - Circuit breaker impact

  Run with: mix test test/adapters/czech/benchmarks_czech_registries_test.exs --include benchmark
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback
  alias PrismaticOsintSources.Adapters.Czech.Justice
  alias PrismaticOsintSources.Adapters.Czech.OrRegistry

  @moduletag :benchmark
  @moduletag timeout: 300_000

  # Real Czech company IČOs for benchmarking
  @benchmark_icos [
    # ČEZ
    "45274649",
    # Google CZ
    "27074358",
    # Škoda Auto
    "60193336",
    # Alza
    "25788001",
    # Microsoft
    "47114983"
  ]

  @benchmark_names [
    "ČEZ",
    "Microsoft",
    "Škoda",
    "Google",
    "Alza"
  ]

  # Sample HTML for parsing benchmarks
  @sample_search_html """
  <table class="search-results">
    <tbody>
      <tr data-ico="45274649">
        <td>ČEZ, a. s.</td>
        <td>45274649</td>
        <td>Praha 4, Duhová 2/1444</td>
        <td>AKTIVNÍ</td>
      </tr>
      <tr data-ico="27074358">
        <td>Google Czech Republic, s.r.o.</td>
        <td>27074358</td>
        <td>Praha 5, Stroupežnického 3191/17</td>
        <td>AKTIVNÍ</td>
      </tr>
    </tbody>
  </table>
  """

  @sample_detail_html """
  <div class="company-detail">
    <h1>ČEZ, a. s.</h1>
    <div class="ico">IČO: 45274649</div>
    <div class="address">Praha 4, Duhová 2/1444, PSČ 14053</div>
    <div class="legal-form">Akciová společnost</div>
    <div class="registration-date">Datum vzniku: 6. 5. 1992</div>
    <div class="share-capital">Základní kapitál: 53 798 975 900 Kč</div>
    <div class="status">Stav: AKTIVNÍ</div>
    <div class="shareholders">
      <h3>Akcionáři</h3>
      <ul>
        <li>Česká republika - Ministerstvo financí (69.78%)</li>
      </ul>
    </div>
    <div class="statutory-body">
      <h3>Představenstvo</h3>
      <ul>
        <li>Ing. Daniel Beneš, MBA - předseda představenstva</li>
      </ul>
    </div>
  </div>
  """

  # ============================================================================
  # ARES BENCHMARKS
  # ============================================================================

  describe "ARES Performance Benchmarks" do
    setup do
      Ares.ensure_cache_table()
      :ok
    end

    @tag :benchmark
    test "benchmark cache operations" do
      # Warm up cache with test data
      test_entries =
        for i <- 1..100 do
          ico = "test_#{String.pad_leading(Integer.to_string(i), 8, "0")}"
          data = %{ico: ico, name: "Test Company #{i}", timestamp: DateTime.utc_now()}
          :ets.insert(:ares_cache, {ico, data, DateTime.utc_now()})
          ico
        end

      # Benchmark cache reads
      cache_read_times =
        for ico <- test_entries do
          {time, _} = :timer.tc(fn -> :ets.lookup(:ares_cache, ico) end)
          time
        end

      avg_read_time = Enum.sum(cache_read_times) / length(cache_read_times)
      max_read_time = Enum.max(cache_read_times)
      min_read_time = Enum.min(cache_read_times)

      IO.puts("\n=== ARES Cache Read Performance ===")
      IO.puts("Average: #{Float.round(avg_read_time, 2)}μs")
      IO.puts("Min: #{min_read_time}μs")
      IO.puts("Max: #{max_read_time}μs")
      IO.puts("Reads: #{length(cache_read_times)}")

      # Performance assertions
      assert avg_read_time < 100,
             "Average cache read should be under 100μs, got #{avg_read_time}μs"

      assert max_read_time < 1000, "Max cache read should be under 1000μs, got #{max_read_time}μs"

      # Cleanup
      for ico <- test_entries, do: :ets.delete(:ares_cache, ico)
    end

    @tag :benchmark
    test "benchmark rate limit checking" do
      iterations = 1000

      rate_limit_times =
        for _ <- 1..iterations do
          {time, _} = :timer.tc(fn -> Ares.rate_limit_info() end)
          time
        end

      avg_time = Enum.sum(rate_limit_times) / iterations
      p99_time = Enum.sort(rate_limit_times) |> Enum.at(round(iterations * 0.99))

      IO.puts("\n=== ARES Rate Limit Check Performance ===")
      IO.puts("Average: #{Float.round(avg_time, 2)}μs")
      IO.puts("P99: #{p99_time}μs")
      IO.puts("Iterations: #{iterations}")

      # Performance assertions
      assert avg_time < 1000, "Average rate limit check should be under 1ms"
      assert p99_time < 5000, "P99 rate limit check should be under 5ms"
    end

    @tag :benchmark
    @tag :integration
    test "benchmark real API calls (with rate limiting)" do
      # Only run a few to avoid hammering the API
      sample_icos = Enum.take(@benchmark_icos, 2)

      api_times =
        for ico <- sample_icos do
          # Add delay between calls to respect rate limits
          Process.sleep(1000)
          {time, result} = :timer.tc(fn -> Ares.get_by_ico(ico) end)

          case result do
            {:ok, _} -> {:success, time}
            {:error, :rate_limited} -> {:rate_limited, 0}
            {:error, _} -> {:error, time}
          end
        end

      successful_times =
        api_times
        |> Enum.filter(fn {status, _} -> status == :success end)
        |> Enum.map(fn {_, time} -> time end)

      if successful_times != [] do
        # Convert to ms
        avg_api_time = Enum.sum(successful_times) / length(successful_times) / 1000

        IO.puts("\n=== ARES API Call Performance ===")
        IO.puts("Average: #{Float.round(avg_api_time, 2)}ms")
        IO.puts("Successful calls: #{length(successful_times)}/#{length(sample_icos)}")

        # API calls should complete within 5 seconds
        assert avg_api_time < 5000, "Average API call should be under 5 seconds"
      else
        IO.puts("\n=== ARES API Call Performance ===")
        IO.puts("All calls rate limited or failed - skipping benchmark")
      end
    end
  end

  # ============================================================================
  # JUSTICE.CZ BENCHMARKS
  # ============================================================================

  describe "Justice.cz Performance Benchmarks" do
    setup do
      Justice.init()
      Justice.reset_circuit_breaker()
      :ok
    end

    @tag :benchmark
    test "benchmark circuit breaker operations" do
      iterations = 1000

      # Benchmark circuit breaker checks
      cb_check_times =
        for _ <- 1..iterations do
          {time, _} = :timer.tc(fn -> Justice.check_circuit_breaker() end)
          time
        end

      avg_time = Enum.sum(cb_check_times) / iterations

      IO.puts("\n=== Justice Circuit Breaker Performance ===")
      IO.puts("Average check: #{Float.round(avg_time, 2)}μs")
      IO.puts("Iterations: #{iterations}")

      # Circuit breaker check should be very fast
      assert avg_time < 500, "Circuit breaker check should be under 500μs"
    end

    @tag :benchmark
    test "benchmark date parsing" do
      test_dates = [
        "15. 3. 2024",
        "1.1.2024",
        "31.12.2024",
        "5. 12. 2023",
        "28.2.2024"
      ]

      iterations = 1000

      parse_times =
        for _ <- 1..iterations, date_str <- test_dates do
          {time, _} = :timer.tc(fn -> Justice.parse_czech_date(date_str) end)
          time
        end

      avg_time = Enum.sum(parse_times) / length(parse_times)

      IO.puts("\n=== Justice Date Parsing Performance ===")
      IO.puts("Average: #{Float.round(avg_time, 2)}μs")
      IO.puts("Total parses: #{length(parse_times)}")

      # Date parsing should be very fast
      assert avg_time < 100, "Date parsing should be under 100μs"
    end

    @tag :benchmark
    test "benchmark share capital parsing" do
      test_amounts = [
        "200 000 Kč",
        "1 000 000 CZK",
        "53 798 975 900 Kč",
        "500000 Kč",
        "2 500 000 EUR"
      ]

      iterations = 1000

      parse_times =
        for _ <- 1..iterations, amount <- test_amounts do
          {time, _} = :timer.tc(fn -> Justice.parse_share_capital_amount(amount) end)
          time
        end

      avg_time = Enum.sum(parse_times) / length(parse_times)

      IO.puts("\n=== Justice Share Capital Parsing Performance ===")
      IO.puts("Average: #{Float.round(avg_time, 2)}μs")
      IO.puts("Total parses: #{length(parse_times)}")

      # Currency parsing should be fast
      assert avg_time < 200, "Share capital parsing should be under 200μs"
    end
  end

  # ============================================================================
  # COMMERCIAL REGISTER FALLBACK BENCHMARKS
  # ============================================================================

  describe "Commercial Register Fallback Benchmarks" do
    @tag :benchmark
    test "benchmark HTML parsing - search results" do
      iterations = 100

      parse_times =
        for _ <- 1..iterations do
          {time, _result} =
            :timer.tc(fn ->
              {:ok, doc} = Floki.parse_document(@sample_search_html)
              Floki.find(doc, "table.search-results tbody tr")
            end)

          time
        end

      avg_time = Enum.sum(parse_times) / iterations

      IO.puts("\n=== Commercial Register HTML Parsing Performance ===")
      IO.puts("Average search parse: #{Float.round(avg_time, 2)}μs")
      IO.puts("Iterations: #{iterations}")

      # HTML parsing should be reasonably fast
      assert avg_time < 5000, "HTML parsing should be under 5ms"
    end

    @tag :benchmark
    test "benchmark HTML parsing - company details" do
      iterations = 100

      parse_times =
        for _ <- 1..iterations do
          {time, _result} =
            :timer.tc(fn ->
              {:ok, doc} = Floki.parse_document(@sample_detail_html)

              %{
                name: Floki.find(doc, "h1") |> Floki.text(),
                ico: Floki.find(doc, ".ico") |> Floki.text(),
                address: Floki.find(doc, ".address") |> Floki.text(),
                legal_form: Floki.find(doc, ".legal-form") |> Floki.text()
              }
            end)

          time
        end

      avg_time = Enum.sum(parse_times) / iterations

      IO.puts("\n=== Commercial Register Detail Parsing Performance ===")
      IO.puts("Average detail parse: #{Float.round(avg_time, 2)}μs")
      IO.puts("Iterations: #{iterations}")

      # Detail parsing should complete quickly
      assert avg_time < 10_000, "Detail parsing should be under 10ms"
    end
  end

  # ============================================================================
  # CROSS-ADAPTER BENCHMARKS
  # ============================================================================

  describe "Cross-Adapter Comparison Benchmarks" do
    setup do
      Ares.ensure_cache_table()
      Justice.init()
      :ok
    end

    @tag :benchmark
    test "benchmark rate limit info across all adapters" do
      adapters = [
        {"ARES", fn -> Ares.rate_limit_info() end},
        {"Justice", fn -> Justice.rate_limit_info() end},
        {"OrRegistry", fn -> OrRegistry.rate_limit_info() end},
        {"CommercialFallback", fn -> CommercialRegisterFallback.rate_limit_info() end}
      ]

      iterations = 100

      IO.puts("\n=== Cross-Adapter Rate Limit Performance ===")

      for {name, func} <- adapters do
        times =
          for _ <- 1..iterations do
            {time, _} = :timer.tc(func)
            time
          end

        avg_time = Enum.sum(times) / iterations
        IO.puts("#{name}: #{Float.round(avg_time, 2)}μs avg")

        assert avg_time < 5000, "#{name} rate limit check should be under 5ms"
      end
    end

    @tag :benchmark
    test "benchmark health checks across all adapters" do
      adapters = [
        {"ARES", fn -> Ares.health_check() end},
        {"Justice", fn -> Justice.health_check() end},
        {"OrRegistry", fn -> OrRegistry.health_check() end},
        {"CommercialFallback", fn -> CommercialRegisterFallback.health_check() end}
      ]

      IO.puts("\n=== Cross-Adapter Health Check Performance ===")

      for {name, func} <- adapters do
        {time, result} = :timer.tc(func)

        status =
          case result do
            :ok -> "OK"
            {:error, _} -> "ERROR"
            {:degraded, _} -> "DEGRADED"
          end

        IO.puts("#{name}: #{div(time, 1000)}ms - #{status}")
      end
    end
  end

  # ============================================================================
  # THROUGHPUT BENCHMARKS
  # ============================================================================

  describe "Throughput Benchmarks" do
    @tag :benchmark
    test "measure cache throughput" do
      Ares.ensure_cache_table()

      # Generate test data
      test_data =
        for i <- 1..1000 do
          ico = "throughput_#{String.pad_leading(Integer.to_string(i), 8, "0")}"
          {ico, %{ico: ico, name: "Company #{i}"}, DateTime.utc_now()}
        end

      # Measure write throughput
      {write_time, _} =
        :timer.tc(fn ->
          for {ico, data, ts} <- test_data do
            :ets.insert(:ares_cache, {ico, data, ts})
          end
        end)

      write_throughput = length(test_data) / (write_time / 1_000_000)

      # Measure read throughput
      icos = Enum.map(test_data, fn {ico, _, _} -> ico end)

      {read_time, _} =
        :timer.tc(fn ->
          for ico <- icos do
            :ets.lookup(:ares_cache, ico)
          end
        end)

      read_throughput = length(icos) / (read_time / 1_000_000)

      IO.puts("\n=== Cache Throughput Benchmarks ===")
      IO.puts("Write throughput: #{Float.round(write_throughput, 0)} ops/sec")
      IO.puts("Read throughput: #{Float.round(read_throughput, 0)} ops/sec")
      IO.puts("Total operations: #{length(test_data) * 2}")

      # Assert minimum throughput
      assert write_throughput > 10_000, "Write throughput should exceed 10k ops/sec"
      assert read_throughput > 50_000, "Read throughput should exceed 50k ops/sec"

      # Cleanup
      for ico <- icos, do: :ets.delete(:ares_cache, ico)
    end

    @tag :benchmark
    test "measure concurrent access performance" do
      Ares.ensure_cache_table()

      # Pre-populate cache
      for i <- 1..100 do
        ico = "concurrent_#{String.pad_leading(Integer.to_string(i), 8, "0")}"
        :ets.insert(:ares_cache, {ico, %{ico: ico, name: "Company #{i}"}, DateTime.utc_now()})
      end

      # Spawn concurrent readers
      concurrent_tasks = 50

      {time, results} =
        :timer.tc(fn ->
          tasks =
            for _ <- 1..concurrent_tasks do
              Task.async(fn ->
                for i <- 1..100 do
                  ico = "concurrent_#{String.pad_leading(Integer.to_string(i), 8, "0")}"
                  :ets.lookup(:ares_cache, ico)
                end
              end)
            end

          Task.await_many(tasks, 10_000)
        end)

      total_reads = concurrent_tasks * 100
      reads_per_second = total_reads / (time / 1_000_000)

      IO.puts("\n=== Concurrent Access Performance ===")
      IO.puts("Concurrent tasks: #{concurrent_tasks}")
      IO.puts("Total reads: #{total_reads}")
      IO.puts("Time: #{div(time, 1000)}ms")
      IO.puts("Reads/second: #{Float.round(reads_per_second, 0)}")

      assert reads_per_second > 100_000, "Concurrent read throughput should exceed 100k ops/sec"

      # Cleanup
      for i <- 1..100 do
        ico = "concurrent_#{String.pad_leading(Integer.to_string(i), 8, "0")}"
        :ets.delete(:ares_cache, ico)
      end
    end
  end

  # ============================================================================
  # MEMORY BENCHMARKS
  # ============================================================================

  describe "Memory Usage Benchmarks" do
    @tag :benchmark
    test "measure cache memory usage" do
      Ares.ensure_cache_table()

      initial_memory = :ets.info(:ares_cache, :memory) * :erlang.system_info(:wordsize)

      # Insert 1000 entries
      for i <- 1..1000 do
        ico = "memory_#{String.pad_leading(Integer.to_string(i), 8, "0")}"

        data = %{
          ico: ico,
          name: "Test Company #{i} with a reasonably long name",
          address: %{
            street: "Test Street #{i}",
            city: "Prague",
            postal_code: "10000"
          },
          legal_form: "s.r.o.",
          status: "AKTIVNÍ",
          registered: DateTime.utc_now()
        }

        :ets.insert(:ares_cache, {ico, data, DateTime.utc_now()})
      end

      final_memory = :ets.info(:ares_cache, :memory) * :erlang.system_info(:wordsize)
      memory_used = final_memory - initial_memory
      memory_per_entry = memory_used / 1000

      IO.puts("\n=== Cache Memory Usage ===")
      IO.puts("Initial memory: #{Float.round(initial_memory / 1024, 2)} KB")
      IO.puts("Final memory: #{Float.round(final_memory / 1024, 2)} KB")
      IO.puts("Memory used: #{Float.round(memory_used / 1024, 2)} KB")
      IO.puts("Memory per entry: #{Float.round(memory_per_entry, 2)} bytes")

      # Memory per entry should be reasonable (under 2KB per entry)
      assert memory_per_entry < 2048, "Memory per entry should be under 2KB"

      # Cleanup
      for i <- 1..1000 do
        ico = "memory_#{String.pad_leading(Integer.to_string(i), 8, "0")}"
        :ets.delete(:ares_cache, ico)
      end
    end
  end
end
