defmodule Mix.Tasks.Infodeska.Sync do
  @moduledoc """
  Synchronize local storage with Meilisearch index.

  Scans ./tmp/infodeska_justice_cz/ for PDF files and metadata,
  ensures all documents are properly indexed in Meilisearch.

  Usage:
    # Basic sync
    mix infodeska.sync

    # Dry run (check what would be synced)
    mix infodeska.sync --dry-run

    # Force reindex all documents
    mix infodeska.sync --force

    # Sync specific court category
    mix infodeska.sync --category supreme

    # Custom Meilisearch URL
    mix infodeska.sync --meilisearch http://localhost:7700

  Outputs:
    - Documents found in storage
    - Documents missing from index
    - Documents re-indexed
    - Sync statistics
  """

  use Mix.Task
  require Logger

  alias PrismaticCrawler.HttpClient

  @shortdoc "Synchronize storage with Meilisearch index"

  @index_name "infodeska_justice_cz"
  @storage_base "./tmp/infodeska_justice_cz"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure all required applications are started (including ExRated for HTTP client)
    Application.ensure_all_started(:prismatic_crawler)
    Application.ensure_all_started(:ex_rated)

    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        dry_run: :boolean,
        force: :boolean,
        category: :string,
        meilisearch: :string,
        verbose: :boolean,
        batch_size: :integer
      ],
      aliases: [
        n: :dry_run,
        f: :force,
        c: :category,
        m: :meilisearch,
        v: :verbose,
        b: :batch_size
      ]
    )

    # Configure options
    meilisearch_url = Map.get(opts, :meilisearch) || "http://localhost:7700"
    dry_run = Map.get(opts, :dry_run, false)
    force_reindex = Map.get(opts, :force, false)
    category_filter = Map.get(opts, :category)
    batch_size = Map.get(opts, :batch_size, 100)

    if Map.get(opts, :verbose) do
      Logger.configure(level: :debug)
    end

    IO.puts("\n🔄 InfodeskaJustice Storage Sync")
    IO.puts("   Storage: #{@storage_base}")
    IO.puts("   Meilisearch: #{meilisearch_url}")
    IO.puts("   Index: #{@index_name}")
    IO.puts("   Mode: #{if dry_run, do: "DRY RUN", else: "LIVE"}")

    # Check Meilisearch connectivity
    case check_meilisearch(meilisearch_url) do
      :ok -> :ok
      :error -> System.halt(1)
    end

    # Scan storage for documents
    IO.puts("\n📁 Scanning local storage...")
    documents = scan_storage_documents(category_filter)
    IO.puts("   Found #{length(documents)} documents in storage")

    if documents == [] do
      IO.puts("   No documents found. Run crawler first with `mix infodeska.test`")
      :ok
    else

    # Get current index state
    IO.puts("\n🔍 Checking Meilisearch index...")
    indexed_ids = get_indexed_document_ids(meilisearch_url)
    IO.puts("   Found #{length(indexed_ids)} documents in index")

      # Determine sync actions
      sync_plan = plan_sync_operations(documents, indexed_ids, force_reindex)

      IO.puts("\n📊 Sync Plan:")
      IO.puts("   New documents: #{length(sync_plan.new)}")
      IO.puts("   Missing from index: #{length(sync_plan.missing)}")
      IO.puts("   Force reindex: #{length(sync_plan.force)}")
      IO.puts("   Total to sync: #{length(sync_plan.to_sync)}")

      if dry_run do
        print_dry_run_details(sync_plan)
      else
        execute_sync(sync_plan, meilisearch_url, batch_size)
      end

      :ok
    end
  end

  defp check_meilisearch(url) do
    case HttpClient.get("#{url}/health") do
      {:ok, %{status: 200}} ->
        IO.puts("   ✅ Meilisearch connection OK")
        :ok

      {:error, reason} ->
        IO.puts("   ❌ Meilisearch connection failed: #{inspect(reason)}")
        IO.puts("      Make sure Meilisearch is running on #{url}")
        :error
    end
  end

  defp scan_storage_documents(category_filter) do
    if File.exists?(@storage_base) do
      pattern = case category_filter do
        nil -> Path.join([@storage_base, "**", "*.json"])
        category -> Path.join([@storage_base, category, "**", "*.json"])
      end

      pattern
      |> Path.wildcard()
      |> Enum.map(&load_document_metadata/1)
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  defp load_document_metadata(json_path) do
    case File.read(json_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, metadata} ->
            Map.put(metadata, "metadata_file_path", json_path)

          {:error, _} ->
            Logger.warning("Failed to parse JSON: #{json_path}")
            nil
        end

      {:error, _} ->
        nil
    end
  end

  defp get_indexed_document_ids(meilisearch_url) do
    # Get all document IDs from index
    case HttpClient.post(
      "#{meilisearch_url}/indexes/#{@index_name}/search",
      Jason.encode!(%{
        q: "*",
        attributesToRetrieve: ["id"],
        limit: 10000  # Large limit to get all
      }),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"hits" => hits}} ->
            Enum.map(hits, &Map.get(&1, "id"))

          _ ->
            []
        end

      _ ->
        []
    end
  end

  defp plan_sync_operations(documents, indexed_ids, force_reindex) do
    indexed_set = MapSet.new(indexed_ids)

    new_docs = Enum.reject(documents, fn doc ->
      doc_id = generate_document_id(doc)
      MapSet.member?(indexed_set, doc_id)
    end)

    missing_docs = if force_reindex do
      documents  # Reindex all
    else
      new_docs  # Only new ones
    end

    %{
      new: new_docs,
      missing: missing_docs,
      force: if(force_reindex, do: documents, else: []),
      to_sync: missing_docs
    }
  end

  defp generate_document_id(document) do
    # Generate same ID as used by the crawler
    base = "#{document["court_subjkod"]}_#{document["case_number"]}_#{document["date_published"]}"

    base
    |> String.replace(~r/[^\w-]/, "_")
    |> String.downcase()
    |> String.slice(0, 255)
  end

  defp print_dry_run_details(sync_plan) do
    IO.puts("\n📋 Dry Run Details:")

    if length(sync_plan.new) > 0 do
      IO.puts("\n   New Documents to Index:")
      Enum.each(sync_plan.new, fn doc ->
        IO.puts("     • #{doc["court_name"]} - #{doc["case_number"]}")
      end)
    end

    if length(sync_plan.force) > 0 and length(sync_plan.force) != length(sync_plan.new) do
      IO.puts("\n   Force Reindex:")
      Enum.each(sync_plan.force, fn doc ->
        IO.puts("     • #{doc["court_name"]} - #{doc["case_number"]}")
      end)
    end

    IO.puts("\n   Run without --dry-run to execute sync")
  end

  defp execute_sync(sync_plan, meilisearch_url, batch_size) do
    IO.puts("\n🚀 Executing sync...")

    documents_to_sync = sync_plan.to_sync

    # Process in batches
    documents_to_sync
    |> Enum.chunk_every(batch_size)
    |> Enum.with_index(1)
    |> Enum.each(fn {batch, batch_num} ->
      IO.puts("   Processing batch #{batch_num}/#{div(length(documents_to_sync), batch_size) + 1} (#{length(batch)} docs)")

      batch
      |> Enum.map(&transform_for_search/1)
      |> index_document_batch(meilisearch_url)
    end)

    IO.puts("\n✅ Sync completed!")
    IO.puts("   Documents synced: #{length(documents_to_sync)}")
  end

  defp transform_for_search(document) do
    %{
      id: generate_document_id(document),
      court_name: document["court_name"],
      court_subjkod: document["court_subjkod"],
      court_category: document["court_category"],
      date_published: document["date_published"],
      document_type: document["document_type"],
      case_number: document["case_number"],
      agenda: document["agenda"],
      pdf_url: document["pdf_url"],
      pdf_text: document["pdf_text"],
      file_size_kb: document["file_size_kb"],
      pdf_file_path: document["pdf_file_path"],
      metadata_file_path: document["metadata_file_path"],
      processed_at: document["processed_at"],
      source: "infodeska.justice.cz",
      searchable_text: build_searchable_text(document)
    }
  end

  defp build_searchable_text(document) do
    [
      document["court_name"],
      document["case_number"],
      document["document_type"],
      document["agenda"],
      document["pdf_text"]
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp index_document_batch(documents, meilisearch_url) do
    case HttpClient.post(
      "#{meilisearch_url}/indexes/#{@index_name}/documents",
      Jason.encode!(documents),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: 202}} ->
        :ok

      {:error, reason} ->
        Logger.error("Batch indexing failed: #{inspect(reason)}")
    end
  end
end
