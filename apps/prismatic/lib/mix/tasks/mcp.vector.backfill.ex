defmodule Mix.Tasks.Mcp.Vector.Backfill do
  @moduledoc """
  Backfill historical data into vector memory indexes.

  Migrates existing MCP, Societies, and LLM data into Meilisearch indexes
  with vector embeddings for semantic search.

  ## Usage

      # Backfill all indexes
      mix mcp.vector.backfill

      # Backfill specific indexes
      mix mcp.vector.backfill --indexes llm_memory,societies

      # Backfill with date range
      mix mcp.vector.backfill --from 2025-01-01 --to 2025-10-04

      # Control batch size and concurrency
      mix mcp.vector.backfill --batch-size 50 --concurrency 4

      # Dry run (count records without migrating)
      mix mcp.vector.backfill --dry-run

  ## What it does

  1. Queries source data from PostgreSQL/ETS
  2. Generates embeddings for each document
  3. Transforms to index document format
  4. Batch inserts into Meilisearch
  5. Tracks progress with detailed metrics

  ## Performance

  - Batch processing with configurable size (default: 100)
  - Parallel embedding generation (default: 4 workers)
  - Estimated time: ~50 docs/second (depends on embedding API)

  ## Requirements

  - Indexes must be created first (run mix mcp.vector.setup)
  - Embedding provider must be available
  - Sufficient API quota for embedding generation
  """

  use Mix.Task
  require Logger

  alias Prismatic.Embeddings.Client, as: EmbeddingsClient

  alias Prismatic.Search.Indexes.{
    MCPBlackboard,
    MCPTools,
    MCPExecutions,
    Societies,
    LLMMemory
  }

  alias Prismatic.Storage.Meilisearch.Adapter, as: MeiliAdapter

  @shortdoc "Backfill historical data into vector memory"

  @default_batch_size 100
  @default_concurrency 4

  @index_modules %{
    "mcp_blackboard" => MCPBlackboard,
    "mcp_tools" => MCPTools,
    "mcp_executions" => MCPExecutions,
    "societies" => Societies,
    "llm_memory" => LLMMemory
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          indexes: :string,
          from: :string,
          to: :string,
          batch_size: :integer,
          concurrency: :integer,
          dry_run: :boolean
        ]
      )

    # Parse options
    indexes = parse_indexes(Map.get(opts, :indexes))
    date_range = parse_date_range(Map.get(opts, :from), Map.get(opts, :to))
    batch_size = Map.get(opts, :batch_size) || @default_batch_size
    concurrency = Map.get(opts, :concurrency) || @default_concurrency
    dry_run = Map.get(opts, :dry_run, false)

    Mix.shell().info("🔄 Meilisearch Vector Memory Backfill")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Indexes: #{Enum.join(indexes, ", ")}")
    Mix.shell().info("Batch Size: #{batch_size}")
    Mix.shell().info("Concurrency: #{concurrency}")
    if date_range, do: Mix.shell().info("Date Range: #{inspect(date_range)}")
    if dry_run, do: Mix.shell().info("🔍 DRY RUN MODE")
    Mix.shell().info("")

    # Backfill each index
    results =
      Enum.map(indexes, fn index_name ->
        backfill_index(index_name, date_range, batch_size, concurrency, dry_run)
      end)

    # Summary
    Mix.shell().info("\n📊 Backfill Summary")
    Mix.shell().info("=" |> String.duplicate(60))

    total_processed =
      Enum.reduce(results, 0, fn
        {:ok, count}, acc -> acc + count
        {:error, _}, acc -> acc
      end)

    success_count =
      Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

    Mix.shell().info("✅ Indexes Processed: #{success_count}/#{length(results)}")
    Mix.shell().info("📝 Total Documents: #{total_processed}")

    if success_count == length(results) do
      Mix.shell().info("\n✨ Backfill completed successfully!")
      :ok
    else
      Mix.shell().error("\n⚠️  Some indexes failed to backfill.")
      System.halt(1)
    end
  end

  ## Private Functions

  defp parse_indexes(nil), do: Map.keys(@index_modules)

  defp parse_indexes(indexes_str) do
    indexes_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&Map.has_key?(@index_modules, &1))
  end

  defp parse_date_range(nil, nil), do: nil

  defp parse_date_range(from_str, to_str) do
    from_date = if from_str, do: Date.from_iso8601!(from_str), else: ~D[2000-01-01]
    to_date = if to_str, do: Date.from_iso8601!(to_str), else: Date.utc_today()
    {from_date, to_date}
  end

  defp backfill_index(index_name, date_range, batch_size, concurrency, dry_run) do
    Mix.shell().info("\n📦 Backfilling: #{index_name}")
    Mix.shell().info("-" |> String.duplicate(60))

    # Fetch source data
    case fetch_source_data(index_name, date_range) do
      {:ok, source_data} ->
        total = length(source_data)
        Mix.shell().info("📊 Found #{total} records")

        if dry_run do
          Mix.shell().info("🔍 DRY RUN - Would process #{total} documents")
          {:ok, total}
        else
          # Process in batches
          process_batches(index_name, source_data, batch_size, concurrency)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to fetch source data: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp fetch_source_data("mcp_blackboard", _date_range) do
    # Fetch from Blackboard ETS tables
    # This is a placeholder - actual implementation depends on Blackboard structure
    Mix.shell().info("⚠️  MCP Blackboard backfill not yet implemented (ephemeral data)")
    {:ok, []}
  end

  defp fetch_source_data("mcp_tools", _date_range) do
    # Fetch registered MCP tools
    # Placeholder - would query from registry
    Mix.shell().info("ℹ️  MCP Tools backfill requires MCP tool registry integration")
    {:ok, []}
  end

  defp fetch_source_data("mcp_executions", date_range) do
    # Fetch from executions table (if it exists)
    try do
      query = """
      SELECT * FROM mcp_executions
      WHERE timestamp >= $1 AND timestamp <= $2
      ORDER BY timestamp DESC
      """

      {from_date, to_date} = date_range || {~D[2000-01-01], Date.utc_today()}

      case Prismatic.Repo.query(query, [from_date, to_date]) do
        {:ok, %{rows: rows, columns: columns}} ->
          executions =
            Enum.map(rows, fn row ->
              Enum.zip(columns, row) |> Enum.into(%{})
            end)

          {:ok, executions}

        {:error, %Postgrex.Error{postgres: %{code: :undefined_table}}} ->
          Mix.shell().info("ℹ️  mcp_executions table not found, skipping")
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Mix.shell().error("⚠️  Error fetching executions: #{inspect(e)}")
        {:ok, []}
    end
  end

  defp fetch_source_data("societies", date_range) do
    # Fetch from societies table
    try do
      query = """
      SELECT * FROM societies
      WHERE created_at >= $1 AND created_at <= $2
      ORDER BY created_at DESC
      """

      {from_date, to_date} = date_range || {~D[2000-01-01], Date.utc_today()}

      case Prismatic.Repo.query(query, [from_date, to_date]) do
        {:ok, %{rows: rows, columns: columns}} ->
          societies =
            Enum.map(rows, fn row ->
              Enum.zip(columns, row) |> Enum.into(%{})
            end)

          {:ok, societies}

        {:error, %Postgrex.Error{postgres: %{code: :undefined_table}}} ->
          Mix.shell().info("ℹ️  societies table not found, skipping")
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Mix.shell().error("⚠️  Error fetching societies: #{inspect(e)}")
        {:ok, []}
    end
  end

  defp fetch_source_data("llm_memory", date_range) do
    # Fetch from LLM memory tables (conversations, turns)
    try do
      query = """
      SELECT * FROM llm_conversation_turns
      WHERE created_at >= $1 AND created_at <= $2
      ORDER BY created_at DESC
      LIMIT 10000
      """

      {from_date, to_date} = date_range || {~D[2000-01-01], Date.utc_today()}

      case Prismatic.Repo.query(query, [from_date, to_date]) do
        {:ok, %{rows: rows, columns: columns}} ->
          turns =
            Enum.map(rows, fn row ->
              Enum.zip(columns, row) |> Enum.into(%{})
            end)

          {:ok, turns}

        {:error, %Postgrex.Error{postgres: %{code: :undefined_table}}} ->
          Mix.shell().info("ℹ️  llm_conversation_turns table not found, skipping")
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Mix.shell().error("⚠️  Error fetching LLM memory: #{inspect(e)}")
        {:ok, []}
    end
  end

  defp process_batches(index_name, source_data, batch_size, concurrency) do
    _total = length(source_data)
    batches = Enum.chunk_every(source_data, batch_size)
    total_batches = length(batches)

    Mix.shell().info("📦 Processing #{total_batches} batches...")

    index_module = Map.get(@index_modules, index_name)

    # Process batches with progress tracking
    {processed, errors} =
      batches
      |> Enum.with_index(1)
      |> Enum.reduce({0, 0}, fn {batch, batch_num}, {proc_acc, err_acc} ->
        Mix.shell().info("Batch #{batch_num}/#{total_batches} (#{length(batch)} docs)...")

        case process_batch(index_name, index_module, batch, concurrency) do
          {:ok, count} ->
            {proc_acc + count, err_acc}

          {:error, _reason} ->
            {proc_acc, err_acc + length(batch)}
        end
      end)

    Mix.shell().info("✅ Processed: #{processed}")

    if errors > 0 do
      Mix.shell().error("❌ Errors: #{errors}")
    end

    {:ok, processed}
  end

  defp process_batch(index_name, index_module, batch, concurrency) do
    # Generate embeddings in parallel
    tasks =
      Task.async_stream(
        batch,
        fn record ->
          with {:ok, text} <- extract_text(record),
               {:ok, embedding} <- EmbeddingsClient.embed(text),
               {:ok, document} <- transform_document(index_module, record, embedding) do
            {:ok, document}
          else
            {:error, reason} ->
              Logger.error("[Backfill] Failed to process record: #{inspect(reason)}")
              {:error, reason}
          end
        end,
        max_concurrency: concurrency,
        timeout: 30_000
      )

    # Collect successful documents
    documents =
      tasks
      |> Enum.reduce([], fn
        {:ok, {:ok, doc}}, acc -> [doc | acc]
        _, acc -> acc
      end)
      |> Enum.reverse()

    if length(documents) > 0 do
      # Batch insert into Meilisearch
      case MeiliAdapter.add_documents(index_name, documents) do
        {:ok, _} ->
          {:ok, length(documents)}

        {:error, reason} ->
          Logger.error("[Backfill] Meilisearch insert failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      {:ok, 0}
    end
  end

  defp extract_text(record) do
    # Extract searchable text from record
    text =
      [
        Map.get(record, :content),
        Map.get(record, :description),
        Map.get(record, :name),
        Map.get(record, "content"),
        Map.get(record, "description"),
        Map.get(record, "name")
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")
      |> String.slice(0, 2000)

    if String.trim(text) == "" do
      {:error, :no_text_content}
    else
      {:ok, text}
    end
  end

  defp transform_document(index_module, record, embedding) do
    try do
      # Convert string keys to atoms if needed
      normalized_record = normalize_keys(record)
      document = index_module.to_document(normalized_record, embedding)
      {:ok, document}
    rescue
      e ->
        Logger.error("[Backfill] Document transformation failed: #{inspect(e)}")
        {:error, {:transformation_failed, e}}
    end
  end

  defp normalize_keys(map) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) ->
        {String.to_existing_atom(key), value}

      {key, value} ->
        {key, value}
    end)
  rescue
    ArgumentError ->
      # If atom doesn't exist, keep as string key
      map
  end
end
