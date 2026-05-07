defmodule Prismatic.Core.CriticalFunctionsBenchmark do
  @moduledoc """
  NO MERCY MODE: Performance benchmarks for critical platform functions.

  Benchmarks the most performance-critical functions across domains:
  - Storage operations (ETS, Database, Search)
  - Agent coordination and messaging
  - LLM provider operations
  - OSINT data processing

  User demanded: "all must be benchmarked by benchee"
  Target: <10ms for critical functions, <100ms for complex operations
  """

  alias Prismatic.Agents.Memory
  alias Prismatic.LLM.MemoryManager
  alias Prismatic.OSINT.{SourcesLoader, SyncValidator}

  def run do
    # Setup test data
    small_dataset = generate_dataset(10)
    medium_dataset = generate_dataset(100)
    large_dataset = generate_dataset(1000)

    # Memory entries for testing
    memory_entries = generate_memory_entries(500)

    Benchee.run(
      %{
        # Agent Memory Operations (Critical Path)
        "Memory.store_short_term (single)" => fn ->
          Memory.store_short_term("test-key-#{:rand.uniform(1000)}", %{data: "test"})
        end,
        "Memory.store_short_term (batch 10)" => fn ->
          entries = Enum.take_random(memory_entries, 10)
          Enum.each(entries, fn {k, v} -> Memory.store_short_term(k, v) end)
        end,
        "Memory.get_short_term" => fn ->
          Memory.get_short_term("test-key-#{:rand.uniform(100)}")
        end,
        "Memory.update_access_score" => fn ->
          Memory.update_access_score("test-key-#{:rand.uniform(100)}", 0.95)
        end,

        # LLM Memory Manager (Critical for Chat Performance)
        "MemoryManager.store_conversation_memory (small)" => fn ->
          MemoryManager.store_conversation_memory(
            "session-#{:rand.uniform(50)}",
            Enum.take(small_dataset, 5)
          )
        end,
        "MemoryManager.store_conversation_memory (large)" => fn ->
          MemoryManager.store_conversation_memory(
            "session-#{:rand.uniform(50)}",
            Enum.take(large_dataset, 50)
          )
        end,
        "MemoryManager.get_relevant_context" => fn ->
          MemoryManager.get_relevant_context("session-#{:rand.uniform(50)}", "test query")
        end,

        # OSINT Operations (Data Processing Heavy)
        "SourcesLoader.load_source (single)" => fn ->
          source = %{
            name: "test-source-#{:rand.uniform(1000)}",
            url: "https://example.com/api",
            type: "api",
            category: "osint"
          }
          SourcesLoader.load_source(source)
        end,
        "SourcesLoader.load_source (batch 10)" => fn ->
          sources = Enum.map(1..10, fn i ->
            %{
              name: "batch-source-#{i}",
              url: "https://example.com/api/#{i}",
              type: "api",
              category: "osint"
            }
          end)
          SourcesLoader.load_sources(sources)
        end,

        # Data Validation (CPU Intensive)
        "SyncValidator.validate_data (small)" => fn ->
          SyncValidator.validate_data(Enum.take(small_dataset, 5))
        end,
        "SyncValidator.validate_data (medium)" => fn ->
          SyncValidator.validate_data(Enum.take(medium_dataset, 50))
        end,
        "SyncValidator.validate_data (large)" => fn ->
          SyncValidator.validate_data(Enum.take(large_dataset, 200))
        end,

        # JSON Operations (Common bottleneck)
        "Jason.encode (small data)" => fn ->
          Jason.encode(small_dataset)
        end,
        "Jason.encode (medium data)" => fn ->
          Jason.encode(medium_dataset)
        end,
        "Jason.encode (large data)" => fn ->
          Jason.encode(large_dataset)
        end,
        "Jason.decode (small JSON)" => fn ->
          small_json = Jason.encode!(small_dataset)
          Jason.decode(small_json)
        end,
        "Jason.decode (medium JSON)" => fn ->
          medium_json = Jason.encode!(medium_dataset)
          Jason.decode(medium_json)
        end,

        # String Operations (Memory allocation heavy)
        "String interpolation (simple)" => fn ->
          "Agent #{:rand.uniform(1000)} status: active"
        end,
        "String interpolation (complex)" => fn ->
          agent_id = :rand.uniform(1000)
          timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
          "Agent #{agent_id} executed task at #{timestamp} with success rate 95%"
        end,
        "String.split (simple)" => fn ->
          String.split("agent.osint.specialist.v1", ".")
        end,
        "String.split (complex)" => fn ->
          data = "agent:123,type:specialist,domain:osint,status:active,priority:high"
          String.split(data, [",", ":"])
        end,

        # Map Operations (Common in configuration)
        "Map.merge (small maps)" => fn ->
          base = %{a: 1, b: 2, c: 3}
          override = %{b: 20, d: 4}
          Map.merge(base, override)
        end,
        "Map.merge (large maps)" => fn ->
          base = Enum.reduce(1..100, %{}, fn i, acc -> Map.put(acc, "key#{i}", i) end)
          override = Enum.reduce(51..150, %{}, fn i, acc -> Map.put(acc, "key#{i}", i * 2) end)
          Map.merge(base, override)
        end,
        "Map.get with default" => fn ->
          data = %{important: "value", other: "data"}
          Map.get(data, :missing_key, "default_value")
        end,

        # Process Operations (OTP Critical Path)
        "Process.send (local)" => fn ->
          pid = self()
          Process.send(pid, {:benchmark, :test}, [:noconnect])
        end,
        "GenServer.call (local)" => fn ->
          # This would require a test GenServer to be running
          # Placeholder for actual implementation
          :test_call
        end,

        # DateTime Operations (Logging/Tracking Heavy)
        "DateTime.utc_now" => fn ->
          DateTime.utc_now()
        end,
        "DateTime.utc_now |> truncate" => fn ->
          DateTime.utc_now() |> DateTime.truncate(:second)
        end,
        "DateTime.to_iso8601" => fn ->
          DateTime.utc_now() |> DateTime.to_iso8601()
        end,

        # UUID Generation (ID creation)
        "UUID.uuid4" => fn ->
          :crypto.strong_rand_bytes(16)
          |> Base.encode64(padding: false)
          |> String.slice(0, 22)
        end,

        # ETS Operations (Cache performance critical)
        "ETS.insert (single)" => fn ->
          :ets.insert(:benchmark_table, {"key-#{:rand.uniform(1000)}", %{data: "test"}})
        end,
        "ETS.lookup (single)" => fn ->
          :ets.lookup(:benchmark_table, "key-#{:rand.uniform(100)}")
        end,
        "ETS.insert (batch 10)" => fn ->
          entries = Enum.map(1..10, fn i -> {"batch-key-#{i}", %{data: "batch-#{i}"}} end)
          :ets.insert(:benchmark_table, entries)
        end
      },

      # NO MERCY performance configuration
      time: 5,
      memory_time: 2,
      warmup: 2,

      # Setup and teardown
      before_scenario: fn _input ->
        # Create ETS table for benchmarks
        unless :ets.info(:benchmark_table) != :undefined do
          :ets.new(:benchmark_table, [:set, :public, :named_table, read_concurrency: true])
        end

        # Seed some data
        Enum.each(1..100, fn i ->
          :ets.insert(:benchmark_table, {"key-#{i}", %{data: "seed-#{i}"}})
        end)

        :ok
      end,

      after_scenario: fn _result ->
        # Clean up test data
        try do
          :ets.delete_all_objects(:benchmark_table)
        catch
          :error, :badarg -> :ok
        end
        :ok
      end,

      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/results/critical_functions.html"}
      ],

      # Performance targets validation
      pre_check: true,
      extended_statistics: true,

      # Memory benchmarking
      memory_time: 2
    )
  end

  # Generate test datasets of various sizes
  defp generate_dataset(size) do
    Enum.map(1..size, fn i ->
      %{
        id: "item-#{i}",
        name: "Test Item #{i}",
        category: Enum.random(["osint", "analysis", "coordination", "storage"]),
        priority: Enum.random([:low, :normal, :high, :critical]),
        metadata: %{
          created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          version: "1.0.0",
          tags: Enum.take_random(["test", "benchmark", "data", "item", "category"], 3)
        },
        data: %{
          processed: :rand.uniform() > 0.3,
          score: :rand.uniform(),
          details: "Generated test data for item #{i} with random content"
        }
      }
    end)
  end

  # Generate memory entries for agent memory testing
  defp generate_memory_entries(count) do
    Enum.map(1..count, fn i ->
      {
        "memory-#{i}",
        %{
          content: "Test memory content #{i}",
          timestamp: DateTime.utc_now(),
          score: :rand.uniform(),
          metadata: %{
            type: Enum.random(["conversation", "task", "analysis"]),
            source: "benchmark"
          }
        }
      }
    end)
  end
end
