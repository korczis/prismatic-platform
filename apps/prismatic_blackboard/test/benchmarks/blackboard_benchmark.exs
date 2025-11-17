defmodule PrismaticBlackboard.Benchmark do
  @moduledoc """
  Benchee performance benchmarks for PrismaticBlackboard.

  Run with: mix run test/benchmarks/blackboard_benchmark.exs
  """

  alias PrismaticBlackboard
  alias PrismaticBlackboard.Query.Builder

  # Setup blackboard for benchmarks
  {:ok, blackboard} = PrismaticBlackboard.start_link(name: :benchmark_blackboard)

  # Pre-populate with test data for read benchmarks
  IO.puts("Preparing benchmark data...")

  for i <- 1..10_000 do
    frame = %{
      id: "bench-#{i}",
      type: Enum.random(["task", "investigation", "event", "metric"]),
      content: %{
        value: i,
        category: "category-#{rem(i, 10)}",
        status: Enum.random(["active", "pending", "completed"])
      },
      metadata: %{
        priority: Enum.random(["low", "medium", "high", "critical"]),
        tags: Enum.take_random(["urgent", "review", "automated"], 2)
      }
    }

    PrismaticBlackboard.put(blackboard, frame)
  end

  IO.puts("Benchmark data prepared. Running benchmarks...\n")

  # Run benchmarks
  Benchee.run(
    %{
      # Memory Operation Benchmarks
      "put: single frame" => fn ->
        frame = %{
          id: "single-#{:rand.uniform(1_000_000)}",
          type: "task",
          content: %{status: "active"},
          metadata: %{}
        }

        PrismaticBlackboard.put(blackboard, frame)
      end,
      "get: existing frame (hot tier)" => fn ->
        id = "bench-#{:rand.uniform(10_000)}"
        PrismaticBlackboard.get(blackboard, id)
      end,
      "get: non-existent frame" => fn ->
        PrismaticBlackboard.get(blackboard, "non-existent-#{:rand.uniform(1_000_000)}")
      end,

      # Query Benchmarks
      "query: simple equality" => fn ->
        query = Builder.new() |> Builder.where(:type, "task")
        PrismaticBlackboard.query(blackboard, query)
      end,
      "query: multiple conditions" => fn ->
        query =
          Builder.new()
          |> Builder.where(:type, "task")
          |> Builder.where(:status, "active")

        PrismaticBlackboard.query(blackboard, query)
      end,
      "query: with limit (10)" => fn ->
        query = Builder.new() |> Builder.where(:type, "task") |> Builder.limit(10)
        PrismaticBlackboard.query(blackboard, query)
      end,
      "query: with limit (100)" => fn ->
        query = Builder.new() |> Builder.where(:type, "task") |> Builder.limit(100)
        PrismaticBlackboard.query(blackboard, query)
      end,
      "query: with ordering" => fn ->
        query =
          Builder.new()
          |> Builder.where(:type, "task")
          |> Builder.order_by(:created_at, :desc)
          |> Builder.limit(50)

        PrismaticBlackboard.query(blackboard, query)
      end,
      "query: complex logical (OR)" => fn ->
        query =
          Builder.new()
          |> Builder.or_where([
            Builder.condition(:type, :eq, "task"),
            Builder.condition(:type, :eq, "investigation")
          ])
          |> Builder.limit(50)

        PrismaticBlackboard.query(blackboard, query)
      end,
      "query: temporal filter (last hour)" => fn ->
        query =
          Builder.new()
          |> Builder.where(:type, "task")
          |> Builder.within_hours(1)

        PrismaticBlackboard.query(blackboard, query)
      end,

      # Monitoring Benchmarks
      "health: get health status" => fn ->
        PrismaticBlackboard.health(blackboard)
      end,
      "stats: get memory stats" => fn ->
        PrismaticBlackboard.memory_stats(blackboard)
      end,
      "metrics: get all metrics" => fn ->
        PrismaticBlackboard.metrics(blackboard)
      end,

      # Builder Benchmarks
      "builder: create simple query" => fn ->
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.where(:status, "active")
      end,
      "builder: create complex query" => fn ->
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.or_where([
          Builder.condition(:priority, :eq, "high"),
          Builder.condition(:priority, :eq, "critical")
        ])
        |> Builder.memory_tier(:hot)
        |> Builder.within_hours(24)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(100)
      end,
      "builder: compile query" => fn ->
        query =
          Builder.new()
          |> Builder.where(:type, "task")
          |> Builder.where(:status, "active")
          |> Builder.limit(50)

        Builder.compile(query)
      end,
      "builder: to_string" => fn ->
        query =
          Builder.new()
          |> Builder.where(:type, "task")
          |> Builder.order_by(:created_at, :desc)
          |> Builder.limit(100)

        Builder.to_string(query)
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true},
      {Benchee.Formatters.HTML, file: "benchmarks/output/blackboard_benchmark.html"}
    ],
    print: [
      fast_warning: false
    ]
  )

  IO.puts("\n\n=== Throughput Benchmarks ===\n")

  # Throughput benchmarks
  Benchee.run(
    %{
      "throughput: 100 sequential puts" => fn ->
        for i <- 1..100 do
          frame = %{
            id: "throughput-put-#{i}-#{:rand.uniform(1_000_000)}",
            type: "task",
            content: %{},
            metadata: %{}
          }

          PrismaticBlackboard.put(blackboard, frame)
        end
      end,
      "throughput: 100 sequential gets" => fn ->
        for _ <- 1..100 do
          id = "bench-#{:rand.uniform(10_000)}"
          PrismaticBlackboard.get(blackboard, id)
        end
      end,
      "throughput: 50 mixed operations" => fn ->
        for i <- 1..50 do
          if rem(i, 2) == 0 do
            frame = %{
              id: "mixed-#{i}-#{:rand.uniform(1_000_000)}",
              type: "task",
              content: %{},
              metadata: %{}
            }

            PrismaticBlackboard.put(blackboard, frame)
          else
            id = "bench-#{:rand.uniform(10_000)}"
            PrismaticBlackboard.get(blackboard, id)
          end
        end
      end,
      "throughput: 20 queries" => fn ->
        for _ <- 1..20 do
          query = Builder.new() |> Builder.where(:type, "task") |> Builder.limit(10)
          PrismaticBlackboard.query(blackboard, query)
        end
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ]
  )

  IO.puts("\n\n=== Concurrency Benchmarks ===\n")

  # Concurrency benchmarks
  Benchee.run(
    %{
      "concurrent: 10 parallel gets" => fn ->
        tasks =
          for _ <- 1..10 do
            Task.async(fn ->
              id = "bench-#{:rand.uniform(10_000)}"
              PrismaticBlackboard.get(blackboard, id)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 50 parallel gets" => fn ->
        tasks =
          for _ <- 1..50 do
            Task.async(fn ->
              id = "bench-#{:rand.uniform(10_000)}"
              PrismaticBlackboard.get(blackboard, id)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 100 parallel gets" => fn ->
        tasks =
          for _ <- 1..100 do
            Task.async(fn ->
              id = "bench-#{:rand.uniform(10_000)}"
              PrismaticBlackboard.get(blackboard, id)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 10 parallel puts" => fn ->
        tasks =
          for i <- 1..10 do
            Task.async(fn ->
              frame = %{
                id: "concurrent-put-#{i}-#{:rand.uniform(1_000_000)}",
                type: "task",
                content: %{},
                metadata: %{}
              }

              PrismaticBlackboard.put(blackboard, frame)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 10 parallel queries" => fn ->
        tasks =
          for _ <- 1..10 do
            Task.async(fn ->
              query = Builder.new() |> Builder.where(:type, "task") |> Builder.limit(10)
              PrismaticBlackboard.query(blackboard, query)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: mixed 20 ops (gets/puts)" => fn ->
        tasks =
          for i <- 1..20 do
            if rem(i, 2) == 0 do
              Task.async(fn ->
                frame = %{
                  id: "concurrent-mixed-#{i}-#{:rand.uniform(1_000_000)}",
                  type: "task",
                  content: %{},
                  metadata: %{}
                }

                PrismaticBlackboard.put(blackboard, frame)
              end)
            else
              Task.async(fn ->
                id = "bench-#{:rand.uniform(10_000)}"
                PrismaticBlackboard.get(blackboard, id)
              end)
            end
          end

        Task.await_many(tasks)
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ]
  )

  IO.puts("\n\n=== Data Size Benchmarks ===\n")

  # Data size benchmarks
  Benchee.run(
    %{
      "data_size: tiny frame (10 bytes)" => fn ->
        frame = %{
          id: "tiny-#{:rand.uniform(1_000_000)}",
          type: "t",
          content: %{v: 1},
          metadata: %{}
        }

        PrismaticBlackboard.put(blackboard, frame)
      end,
      "data_size: small frame (1 KB)" => fn ->
        content = %{data: String.duplicate("x", 1_000)}

        frame = %{
          id: "small-#{:rand.uniform(1_000_000)}",
          type: "task",
          content: content,
          metadata: %{}
        }

        PrismaticBlackboard.put(blackboard, frame)
      end,
      "data_size: medium frame (10 KB)" => fn ->
        content = %{data: String.duplicate("x", 10_000)}

        frame = %{
          id: "medium-#{:rand.uniform(1_000_000)}",
          type: "task",
          content: content,
          metadata: %{}
        }

        PrismaticBlackboard.put(blackboard, frame)
      end,
      "data_size: large frame (100 KB)" => fn ->
        content = %{data: String.duplicate("x", 100_000)}

        frame = %{
          id: "large-#{:rand.uniform(1_000_000)}",
          type: "task",
          content: content,
          metadata: %{}
        }

        PrismaticBlackboard.put(blackboard, frame)
      end
    },
    time: 3,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ]
  )

  IO.puts("\n✅ All benchmarks completed!")
  IO.puts("HTML report saved to: benchmarks/output/blackboard_benchmark.html")
end
