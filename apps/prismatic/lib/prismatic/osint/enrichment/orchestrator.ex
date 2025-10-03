defmodule Prismatic.OSINT.Enrichment.Orchestrator do
  @moduledoc """
  Multi-Agent OSINT Source Enrichment System for Prismatic Platform

  Processes OSINT sources using Claude API with hierarchical prompt structure.

  Usage:
      # Scan and create inventory
      Orchestrator.scan()

      # Enrich all sources
      Orchestrator.enrich_all()

      # Enrich specific country
      Orchestrator.enrich_country("CZ")

      # Enrich single file
      Orchestrator.enrich_file("/path/to/file.md")
  """

  require Logger

  alias Prismatic.OSINT.Enrichment.{
    FileScanner,
    MetadataParser,
    Checkpoint,
    DocumentBuilder,
    Agents
  }

  @base_dir Path.join([File.cwd!(), ".claude", "knowledge", "06-osint", "27k-sources"])
  @batch_size 5
  @delay_between_batches 2_000

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Scans the directory structure and creates an inventory of all sources.
  """
  @spec scan() :: map()
  def scan do
    Logger.info("Starting OSINT source directory scan...")
    inventory = FileScanner.scan(@base_dir)
    save_inventory(inventory)
    inventory
  end

  @doc """
  Enriches all sources in batches.

  ## Options
    * `:batch_size` - Number of files per batch (default: 5)
    * `:resume` - Resume from checkpoint (default: true)
    * `:filter_quality` - Only enrich files of certain quality (`:stub`, `:incomplete`, etc.)
    * `:dry_run` - Preview what would be enriched without actually doing it
  """
  @spec enrich_all(keyword()) :: {:ok, map()} | {:error, term()}
  def enrich_all(opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    resume = Keyword.get(opts, :resume, true)
    filter_quality = Keyword.get(opts, :filter_quality)
    dry_run = Keyword.get(opts, :dry_run, false)

    Logger.info("Starting OSINT enrichment: batch_size=#{batch_size}, resume=#{resume}")

    # Load or initialize checkpoint
    state = load_or_init_checkpoint(resume)

    # Get files to enrich
    files = get_files_to_enrich(state, filter_quality)

    Logger.info("Files to enrich: #{length(files)}")

    if dry_run do
      {:ok, %{dry_run: true, files: files, count: length(files)}}
    else
      execute_enrichment(files, state, batch_size)
    end
  end

  @doc """
  Enriches all sources for a specific country.
  """
  @spec enrich_country(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def enrich_country(country_code, opts \\ []) do
    Logger.info("Enriching country: #{country_code}")

    inventory = scan()
    files = FileScanner.filter_by_country(inventory, country_code)

    Logger.info("Found #{length(files)} files for country #{country_code}")

    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    file_paths = Enum.map(files, & &1.path)

    state = init_state(length(file_paths))
    execute_enrichment(file_paths, state, batch_size)
  end

  @doc """
  Enriches a single OSINT source file.
  """
  @spec enrich_file(String.t()) :: {:ok, map()} | {:error, term()}
  def enrich_file(file_path) do
    Logger.info("Enriching single file: #{file_path}")

    with {:ok, metadata} <- MetadataParser.parse_path(file_path, @base_dir),
         {:ok, content} <- File.read(file_path),
         {:ok, result} <- run_agent_pipeline(file_path, metadata, content) do
      {:ok, result}
    else
      {:error, reason} ->
        Logger.error("Failed to enrich #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Resumes enrichment from the last checkpoint.
  """
  @spec resume() :: {:ok, map()} | {:error, term()}
  def resume do
    case Checkpoint.load() do
      {:ok, checkpoint} ->
        Logger.info(
          "Resuming from checkpoint: #{checkpoint.processed}/#{checkpoint.total_files} processed"
        )

        enrich_all(resume: true)

      {:error, :not_found} ->
        Logger.warning("No checkpoint found, starting fresh enrichment")
        enrich_all(resume: false)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp execute_enrichment(files, state, batch_size) do
    start_time = System.monotonic_time(:millisecond)

    result =
      files
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index()
      |> Enum.reduce(state, fn {batch, batch_num}, acc_state ->
        Logger.info("Processing batch #{batch_num + 1}, files: #{length(batch)}")

        batch_result = process_batch(batch, acc_state)

        # Save checkpoint after each batch
        Checkpoint.save(batch_result)

        # Rate limiting delay
        Process.sleep(@delay_between_batches)

        batch_result
      end)

    elapsed_time = System.monotonic_time(:millisecond) - start_time

    Logger.info("""
    Enrichment complete:
      Total: #{result.total_files}
      Processed: #{result.processed}
      Enriched: #{result.enriched}
      Failed: #{result.failed}
      Time: #{elapsed_time}ms
    """)

    {:ok, result}
  end

  defp process_batch(files, state) do
    results =
      files
      |> Task.async_stream(&process_single_file/1,
        max_concurrency: 3,
        timeout: 120_000,
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    # Aggregate results
    Enum.reduce(results, state, fn
      {:ok, {:ok, file_path}}, acc ->
        %{
          acc
          | processed: acc.processed + 1,
            enriched: acc.enriched + 1,
            processed_files: [file_path | acc.processed_files]
        }

      {:ok, {:error, file_path, reason}}, acc ->
        failed_entry = %{file: file_path, error: inspect(reason), attempts: 1}

        %{
          acc
          | processed: acc.processed + 1,
            failed: acc.failed + 1,
            failed_files: [failed_entry | acc.failed_files]
        }

      {:exit, :timeout}, acc ->
        %{acc | processed: acc.processed + 1, failed: acc.failed + 1}
    end)
  end

  defp process_single_file(file_path) do
    with {:ok, metadata} <- MetadataParser.parse_path(file_path, @base_dir),
         {:ok, content} <- File.read(file_path),
         {:ok, _result} <- run_agent_pipeline(file_path, metadata, content) do
      {:ok, file_path}
    else
      {:error, reason} ->
        {:error, file_path, reason}
    end
  end

  defp run_agent_pipeline(file_path, metadata, content) do
    context = %{
      file_path: file_path,
      current_content: content,
      country: metadata.country,
      country_name: metadata.country_name,
      category: metadata.category,
      category_name: metadata.category_name,
      subcategory: metadata.subcategory,
      subcategory_name: metadata.subcategory_name,
      application: metadata.application,
      application_name: metadata.application_name,
      source_name: metadata.source_name
    }

    with {:ok, coordinator_output} <- Agents.Coordinator.process(context),
         {:ok, researcher_output} <-
           Agents.Researcher.process(Map.put(context, :plan, coordinator_output)),
         {:ok, technical_output} <-
           Agents.Technical.process(Map.put(context, :research, researcher_output)),
         {:ok, legal_output} <-
           Agents.Legal.process(Map.put(context, :research, researcher_output)),
         {:ok, usecase_output} <-
           Agents.UseCase.process(Map.put(context, :research, researcher_output)),
         {:ok, document} <-
           DocumentBuilder.build(
             metadata,
             coordinator_output,
             researcher_output,
             technical_output,
             legal_output,
             usecase_output
           ),
         {:ok, validation} <- Agents.Validator.process(Map.put(context, :document, document)),
         :ok <- save_enriched_document(file_path, document) do
      {:ok, %{file: file_path, validation: validation}}
    else
      {:error, reason} ->
        Logger.error("Pipeline failed for #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp save_enriched_document(file_path, document) do
    # Backup original
    backup_path = String.replace(file_path, ".md", ".backup.md")

    unless File.exists?(backup_path) do
      File.copy!(file_path, backup_path)
    end

    # Write enriched version
    File.write!(file_path, document)
    :ok
  end

  defp load_or_init_checkpoint(resume) do
    case {resume, Checkpoint.load()} do
      {true, {:ok, checkpoint}} ->
        checkpoint

      _ ->
        inventory = scan()
        init_state(inventory.total_count)
    end
  end

  defp init_state(total_files) do
    %{
      started_at: DateTime.utc_now(),
      total_files: total_files,
      processed: 0,
      enriched: 0,
      failed: 0,
      skipped: 0,
      processed_files: [],
      failed_files: [],
      current_batch: 0,
      config: %{batch_size: @batch_size},
      metrics: %{}
    }
  end

  defp get_files_to_enrich(state, filter_quality) do
    inventory = scan()

    files =
      case filter_quality do
        nil -> inventory.files
        quality -> FileScanner.filter_by_quality(inventory, quality)
      end

    # Exclude already processed files
    processed_set = MapSet.new(state.processed_files)

    files
    |> Enum.reject(&MapSet.member?(processed_set, &1.path))
    |> Enum.map(& &1.path)
  end

  defp save_inventory(inventory) do
    inventory_file = Path.join(["priv", "enrichment", "inventory.json"])
    File.mkdir_p!(Path.dirname(inventory_file))

    case Jason.encode(inventory, pretty: true) do
      {:ok, json} ->
        File.write!(inventory_file, json)
        Logger.info("Inventory saved: #{inventory_file}")

      {:error, reason} ->
        Logger.error("Failed to save inventory: #{inspect(reason)}")
    end
  end
end
