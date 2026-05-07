defmodule Sparkline.Benchmarks.DbBenchmark do
  @moduledoc """
  Database performance benchmarks.
  Tests query optimization and database operations under load.

  Target: All queries < 10ms p95
  """

  import Ecto.Query
  import Sparkline.Factory

  alias Sparkline.{Repo, Auth, Analysis, Workspaces, Billing}
  alias Sparkline.Analysis.Document
  alias Sparkline.Auth.User
  alias Sparkline.Workspaces.Workspace

  def run do
    # Seed test data
    seed_data()

    Benchee.run(
      %{
        "single_user_lookup" => fn ->
          User
          |> where(email: "bench@example.com")
          |> Repo.one()
        end,

        "user_with_workspaces" => fn ->
          User
          |> where(email: "bench@example.com")
          |> preload(:workspaces)
          |> Repo.one()
        end,

        "workspace_stats_query" => fn ->
          workspace_id = Ecto.UUID.generate()

          from(d in Document,
            where: d.workspace_id == ^workspace_id,
            select: %{
              total_documents: count(d.id),
              total_words: sum(d.word_count),
              avg_confidence: avg(fragment("(?>>'overall')::float", d.cached_result))
            }
          )
          |> Repo.one()
        end,

        "paginated_documents" => fn ->
          workspace_id = Ecto.UUID.generate()

          Document
          |> where(workspace_id: ^workspace_id)
          |> order_by([desc: :inserted_at])
          |> limit(20)
          |> offset(0)
          |> Repo.all()
        end,

        "complex_analysis_join" => fn ->
          from(d in Document,
            join: r in Analysis.Result, on: r.document_id == d.id,
            join: w in Workspace, on: w.id == d.workspace_id,
            where: r.analysis_mode == "pro",
            where: r.confidence_scores["overall"] > 0.8,
            preload: [results: r, workspace: w],
            order_by: [desc: r.completed_at],
            limit: 10
          )
          |> Repo.all()
        end,

        "usage_aggregation" => fn ->
          workspace_id = Ecto.UUID.generate()
          start_date = Date.utc_today() |> Date.add(-30)

          from(u in Billing.UsageEvent,
            where: u.workspace_id == ^workspace_id,
            where: u.timestamp >= ^start_date,
            group_by: [fragment("date(?)", u.timestamp)],
            select: %{
              date: fragment("date(?)", u.timestamp),
              count: count(u.id),
              total_quantity: sum(u.quantity)
            },
            order_by: [asc: fragment("date(?)", u.timestamp)]
          )
          |> Repo.all()
        end,

        "batch_insert_documents" => fn ->
          documents = Enum.map(1..100, fn i ->
            %{
              id: Ecto.UUID.generate(),
              workspace_id: Ecto.UUID.generate(),
              user_id: Ecto.UUID.generate(),
              title: "Document #{i}",
              content: "Content for document #{i}",
              word_count: 100 + i,
              inserted_at: DateTime.utc_now(),
              updated_at: DateTime.utc_now()
            }
          end)

          Repo.insert_all(Document, documents, on_conflict: :nothing)
        end,

        "concurrent_reads" => fn ->
          tasks = for _ <- 1..10 do
            Task.async(fn ->
              User
              |> order_by(fragment("RANDOM()"))
              |> limit(1)
              |> Repo.one()
            end)
          end

          Task.await_many(tasks)
        end,

        "index_scan_email" => fn ->
          # Should use email index
          User
          |> where(email: "indexed_user_#{:rand.uniform(1000)}@example.com")
          |> Repo.one()
        end,

        "index_scan_api_key" => fn ->
          # Should use composite index on (key_prefix, workspace_id)
          from(k in Auth.ApiKey,
            where: k.key_prefix == "sk_test_123",
            where: k.workspace_id == ^Ecto.UUID.generate()
          )
          |> Repo.one()
        end,

        "full_text_search" => fn ->
          search_term = "analysis"

          from(d in Document,
            where: fragment("to_tsvector('english', ?) @@ plainto_tsquery('english', ?)",
              d.content, ^search_term),
            order_by: [desc: fragment("ts_rank(to_tsvector('english', ?), plainto_tsquery('english', ?))",
              d.content, ^search_term)],
            limit: 20
          )
          |> Repo.all()
        end,

        "connection_pool_stress" => fn ->
          # Stress test connection pool
          1..50
          |> Task.async_stream(fn _ ->
            Repo.query!("SELECT pg_sleep(0.001)")
          end, max_concurrency: 50)
          |> Enum.to_list()
        end
      },
      time: 10,
      warmup: 2,
      parallel: 2,  # Lower parallelism for DB tests
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmarks/output/db_benchmark.html"},
        {Benchee.Formatters.JSON, file: "benchmarks/output/db_benchmark.json"}
      ],
      save: [path: "benchmarks/saves/db_benchmark.benchee"],
      after_scenario: fn _ ->
        # Clean up test data periodically
        if :rand.uniform() < 0.1 do
          cleanup_test_data()
        end
      end
    )

    analyze_query_performance()
    check_indexes()
  end

  defp seed_data do
    # Create base test data
    users = insert_list(100, :user)

    Enum.each(users, fn user ->
      workspace = insert(:workspace, owner: user)
      insert_list(10, :document, workspace: workspace, user: user)
      insert(:subscription, workspace: workspace)
      insert_list(5, :api_key, workspace: workspace, user: user)
    end)

    # Create specific test user for lookups
    insert(:user, email: "bench@example.com")

    # Create indexed users for index testing
    Enum.each(1..1000, fn i ->
      insert(:user, email: "indexed_user_#{i}@example.com")
    end)

    IO.puts("Test data seeded: 100 users, 100 workspaces, 1000 documents")
  end

  defp cleanup_test_data do
    # Clean up old test data to prevent table bloat
    threshold = DateTime.add(DateTime.utc_now(), -3600, :second)

    from(d in Document, where: d.inserted_at < ^threshold and is_nil(d.processed_at))
    |> Repo.delete_all()
  end

  defp analyze_query_performance do
    IO.puts("\n" <> IO.ANSI.cyan() <> "=== Database Performance Analysis ===" <> IO.ANSI.reset())

    case File.read("benchmarks/output/db_benchmark.json") do
      {:ok, content} ->
        results = Jason.decode!(content)

        IO.puts("\n" <> IO.ANSI.bright() <> "Query Performance (Target: < 10ms p95)" <> IO.ANSI.reset())

        Enum.each(results["scenarios"], fn scenario ->
          name = scenario["name"]
          stats = scenario["run_time_data"]["statistics"]
          p95_ms = Map.get(stats["percentiles"], "95", stats["median"]) / 1_000_000

          status = if p95_ms < 10 do
            IO.ANSI.green() <> "✓" <> IO.ANSI.reset()
          else
            IO.ANSI.red() <> "✗" <> IO.ANSI.reset()
          end

          IO.puts("  #{status} #{String.pad_trailing(name, 35)} #{Float.round(p95_ms, 2)}ms")
        end)

      {:error, _} ->
        IO.puts(IO.ANSI.red() <> "Failed to read benchmark results" <> IO.ANSI.reset())
    end
  end

  defp check_indexes do
    IO.puts("\n" <> IO.ANSI.bright() <> "Index Usage Analysis" <> IO.ANSI.reset())

    # Check for missing indexes
    query = """
    SELECT
      schemaname,
      tablename,
      attname,
      n_distinct,
      correlation
    FROM pg_stats
    WHERE schemaname = 'public'
      AND n_distinct > 100
      AND correlation < 0.1
    ORDER BY n_distinct DESC
    LIMIT 10;
    """

    case Repo.query(query) do
      {:ok, result} ->
        if not Enum.empty?(result.rows) do
          IO.puts(IO.ANSI.yellow() <> "  ⚠ Potential missing indexes detected:" <> IO.ANSI.reset())
          Enum.each(result.rows, fn [schema, table, column, n_distinct, correlation] ->
            IO.puts("    - #{table}.#{column} (distinct: #{n_distinct}, correlation: #{Float.round(correlation, 3)})")
          end)
        else
          IO.puts(IO.ANSI.green() <> "  ✓ No obvious missing indexes detected" <> IO.ANSI.reset())
        end

      {:error, _} ->
        IO.puts(IO.ANSI.red() <> "  ✗ Failed to analyze indexes" <> IO.ANSI.reset())
    end

    # Check index hit rate
    hit_rate_query = """
    SELECT
      sum(idx_blks_hit) / nullif(sum(idx_blks_hit + idx_blks_read), 0) AS index_hit_rate
    FROM pg_statio_user_indexes;
    """

    case Repo.query(hit_rate_query) do
      {:ok, %{rows: [[hit_rate]]}} when not is_nil(hit_rate) ->
        hit_rate_pct = Float.round(hit_rate * 100, 2)
        if hit_rate > 0.99 do
          IO.puts(IO.ANSI.green() <> "  ✓ Index hit rate: #{hit_rate_pct}%" <> IO.ANSI.reset())
        else
          IO.puts(IO.ANSI.yellow() <> "  ⚠ Index hit rate: #{hit_rate_pct}% (consider warming cache)" <> IO.ANSI.reset())
        end

      _ ->
        IO.puts(IO.ANSI.yellow() <> "  ⚠ Could not determine index hit rate" <> IO.ANSI.reset())
    end

    IO.puts(IO.ANSI.cyan() <> "=====================================" <> IO.ANSI.reset())
  end
end

# Run if executed directly
if System.get_env("RUN_BENCHMARK") == "true" do
  Sparkline.Benchmarks.DbBenchmark.run()
end
