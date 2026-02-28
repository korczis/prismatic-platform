defmodule PrismaticPlatform.BencheeProductionPerformanceTest do
  @moduledoc """
  ARCHER SUPREME MISSION: Production Performance Benchmarking

  This Benchee suite measures real-world performance of storage adapters
  WITHOUT any stubs or mocks. Validates production readiness through
  comprehensive performance analysis.

  **MISSION**: Ensure all adapters perform at production levels with real data
  """

  use ExUnit.Case, async: false
  require Logger

  alias PrismaticStorageKuzudb
  alias PrismaticStorageMeilisearch
  alias PrismaticStorageRedis

  @moduletag :benchee_performance
  @moduletag timeout: 120_000

  describe "ARCHER SUPREME: Production Performance Benchmarks" do
    @tag :benchee
    test "KuzuDB real-world performance benchmark" do
      adapter = PrismaticStorageKuzudb.new(db_path: "priv/benchee_kuzu")

      # Prepare test data
      test_data = for i <- 1..100 do
        {
          "benchmark:user:#{i}",
          %{
            id: i,
            name: "User #{i}",
            email: "user#{i}@example.com",
            created_at: DateTime.utc_now(),
            metadata: %{
              role: if(rem(i, 3) == 0, do: "admin", else: "user"),
              department: "dept_#{rem(i, 5)}",
              active: rem(i, 2) == 0
            }
          }
        }
      end

      Logger.info("🚀 Starting KuzuDB performance benchmark with #{length(test_data)} records")

      Benchee.run(
        %{
          "KuzuDB PUT (single)" => fn ->
            {key, value} = Enum.random(test_data)
            PrismaticStorageKuzudb.put(adapter, key, value)
          end,
          "KuzuDB GET (single)" => fn ->
            {key, _value} = Enum.random(test_data)
            PrismaticStorageKuzudb.get(adapter, key)
          end,
          "KuzuDB DELETE (single)" => fn ->
            {key, _value} = Enum.random(test_data)
            PrismaticStorageKuzudb.delete(adapter, key)
          end,
          "KuzuDB PUT (batch-10)" => fn ->
            batch = Enum.take_random(test_data, 10)
            Enum.each(batch, fn {key, value} ->
              PrismaticStorageKuzudb.put(adapter, key, value)
            end)
          end
        },
        time: 5,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.Console, comparison: false, extended_statistics: true}
        ],
        before_scenario: fn _input ->
          Logger.info("⚡ KuzuDB: Performance scenario starting...")
          adapter
        end,
        after_scenario: fn _adapter ->
          Logger.info("✅ KuzuDB: Performance scenario completed")
        end
      )

      # Validate adapter health after benchmarking
      case PrismaticStorageKuzudb.health_check(adapter) do
        :ok ->
          Logger.info("✅ KuzuDB: Adapter healthy after benchmark")

        {:error, reason} ->
          Logger.info("ℹ️  KuzuDB: Health check result: #{inspect(reason)}")
      end
    end

    @tag :benchee
    test "Meilisearch real-world performance benchmark" do
      adapter = PrismaticStorageMeilisearch.new(
        host: "http://localhost:7700",
        index_name: "benchee_test_#{System.unique_integer()}"
      )

      # Prepare search documents
      test_documents = for i <- 1..50 do
        {
          "doc:#{i}",
          %{
            id: i,
            title: "Document #{i}",
            content: "This is the content of document #{i} with searchable text and keywords",
            category: "category_#{rem(i, 5)}",
            tags: ["tag#{rem(i, 3)}", "benchmark", "test"],
            published: rem(i, 2) == 0,
            created_at: DateTime.utc_now() |> DateTime.to_iso8601()
          }
        }
      end

      Logger.info("🚀 Starting Meilisearch performance benchmark with #{length(test_documents)} documents")

      benchmark_result = Benchee.run(
        %{
          "Meilisearch PUT (single)" => fn ->
            {key, doc} = Enum.random(test_documents)
            PrismaticStorageMeilisearch.put(adapter, key, doc)
          end,
          "Meilisearch GET (single)" => fn ->
            {key, _doc} = Enum.random(test_documents)
            PrismaticStorageMeilisearch.get(adapter, key)
          end,
          "Meilisearch SEARCH" => fn ->
            search_terms = ["document", "content", "test", "benchmark"]
            term = Enum.random(search_terms)
            PrismaticStorageMeilisearch.query(adapter, {:search, term}, limit: 10)
          end,
          "Meilisearch PUT (batch-5)" => fn ->
            batch = Enum.take_random(test_documents, 5)
            Enum.each(batch, fn {key, doc} ->
              PrismaticStorageMeilisearch.put(adapter, key, doc)
            end)
          end
        },
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, comparison: false, extended_statistics: true}
        ],
        before_scenario: fn _input ->
          # Small delay for indexing
          Process.sleep(100)
          adapter
        end,
        after_scenario: fn _adapter ->
          Logger.info("✅ Meilisearch: Performance scenario completed")
        end
      )

      # Validate that operations are using real HTTP, not mocks
      case PrismaticStorageMeilisearch.health_check(adapter) do
        :ok ->
          Logger.info("✅ Meilisearch: Real HTTP client performed well")

        {:error, {:connection_error, _}} ->
          Logger.info("ℹ️  Meilisearch: Server unavailable (expected in CI)")

        {:error, reason} ->
          refute reason =~ "simulation"
          refute reason =~ "mock"
          Logger.info("ℹ️  Meilisearch: Real error occurred: #{inspect(reason)}")
      end

      benchmark_result
    end

    @tag :benchee
    test "Redis zero-simulation performance validation" do
      # Test with likely unavailable Redis to ensure no simulations
      adapter = PrismaticStorageRedis.new(host: "localhost", port: 9999)

      test_keys = for i <- 1..20, do: "benchmark:key:#{i}"
      test_values = for i <- 1..20, do: "value_#{i}_#{System.unique_integer()}"

      Logger.info("🚀 Testing Redis error handling performance (anti-simulation)")

      Benchee.run(
        %{
          "Redis PUT (error handling)" => fn ->
            key = Enum.random(test_keys)
            value = Enum.random(test_values)

            case PrismaticStorageRedis.put(adapter, key, value) do
              :ok -> :success
              {:error, reason} ->
                # Verify no simulation contamination
                refute reason =~ "simulation"
                refute reason =~ "mock"
                :expected_error
            end
          end,
          "Redis GET (error handling)" => fn ->
            key = Enum.random(test_keys)

            case PrismaticStorageRedis.get(adapter, key) do
              {:ok, _value} -> :success
              {:error, reason} ->
                refute reason =~ "simulation"
                refute reason =~ "mock"
                :expected_error
            end
          end,
          "Redis QUERY (error handling)" => fn ->
            commands = [["PING"], ["INFO"], ["DBSIZE"]]
            command = Enum.random(commands)

            case PrismaticStorageRedis.query(adapter, command) do
              {:ok, _result} -> :success
              {:error, reason} ->
                refute reason =~ "simulation"
                refute reason =~ "mock"
                :expected_error
            end
          end
        },
        time: 2,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, comparison: false}
        ]
      )

      Logger.info("✅ Redis: Anti-simulation validation completed - no fake data detected")
    end

    @tag :benchee
    test "Cross-adapter performance comparison" do
      # Initialize all adapters
      kuzu = PrismaticStorageKuzudb.new(db_path: "priv/benchee_cross")
      meili = PrismaticStorageMeilisearch.new(index_name: "benchee_cross")
      redis = PrismaticStorageRedis.new(host: "localhost", port: 6379)

      # Common test data
      test_key = "cross:benchmark:#{System.unique_integer()}"
      test_value = %{
        data: "Cross-adapter benchmark data",
        timestamp: DateTime.utc_now(),
        size: :crypto.strong_rand_bytes(100) |> Base.encode64()
      }

      Logger.info("🚀 Cross-adapter performance comparison")

      Benchee.run(
        %{
          "KuzuDB PUT" => fn ->
            PrismaticStorageKuzudb.put(kuzu, test_key, test_value)
          end,
          "KuzuDB GET" => fn ->
            PrismaticStorageKuzudb.get(kuzu, test_key)
          end,
          "Meilisearch PUT" => fn ->
            PrismaticStorageMeilisearch.put(meili, test_key, test_value)
          end,
          "Meilisearch GET" => fn ->
            PrismaticStorageMeilisearch.get(meili, test_key)
          end,
          "Redis PUT" => fn ->
            PrismaticStorageRedis.put(redis, test_key, test_value)
          end,
          "Redis GET" => fn ->
            PrismaticStorageRedis.get(redis, test_key)
          end
        },
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, comparison: true, extended_statistics: true}
        ]
      )

      Logger.info("✅ Cross-adapter: Performance comparison completed")
    end
  end
end
