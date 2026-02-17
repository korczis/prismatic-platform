defmodule PrismaticStorageKuzudb.Seeds do
  @moduledoc """
  Public API for seed data management in KuzuDB.

  Provides loading, validation, status checking, and reset operations
  for JSONL seed datasets. Currently supports Czech synthetic entity
  dataset v1.0.0.

  ## Usage

      # Load Czech v1 dataset
      {:ok, adapter} = PrismaticStorageKuzudb.new(db_path: "priv/kuzudb")
      {:ok, result} = PrismaticStorageKuzudb.Seeds.load(adapter, dataset: :czech)

      # Validate before loading
      {:ok, validation} = PrismaticStorageKuzudb.Seeds.validate(dataset: :czech, version: :v1)

      # Check current status
      {:ok, status} = PrismaticStorageKuzudb.Seeds.status(adapter)

      # Reset all seed data
      :ok = PrismaticStorageKuzudb.Seeds.reset(adapter, dataset: :czech)

  ## Datasets

  - `:czech` - Czech synthetic entities (v1: 1k entities, 7k relationships)

  ## Options

  - `:dataset` - Dataset to operate on (default: `:czech`)
  - `:version` - Dataset version (default: `:v1`)
  - `:batch_size` - Records per batch (default: 100)
  - `:dry_run` - Validate without loading (default: false)
  - `:force` - Skip confirmation prompts (default: false)
  - `:verbose` - Show detailed progress (default: false)
  """

  alias PrismaticStorageKuzudb.Seeds.CzechSeedLoader
  alias PrismaticStorageKuzudb.Seeds.CzechSeedValidator
  alias PrismaticStorageKuzudb.Seeds.CzechSeedManifest
  alias PrismaticStorageKuzudb.Seeds.CzechSeedSchema

  @default_dataset :czech
  @default_version :v1
  @default_batch_size 100

  @type adapter :: PrismaticStorageKuzudb.t()
  @type dataset :: :czech
  @type version :: :v1
  @type load_result :: %{
    entities_loaded: non_neg_integer(),
    edges_loaded: non_neg_integer(),
    errors: [map()],
    duration_ms: non_neg_integer(),
    dataset: dataset(),
    version: version()
  }
  @type validation_result :: %{
    valid: non_neg_integer(),
    invalid: non_neg_integer(),
    errors: [map()],
    dataset: dataset(),
    version: version()
  }
  @type status_result :: %{
    datasets: [map()],
    total_entities: non_neg_integer(),
    total_edges: non_neg_integer(),
    last_loaded: DateTime.t() | nil,
    schema_version: String.t() | nil
  }

  @doc """
  Load seed dataset into KuzuDB.

  Performs complete loading sequence:
  1. Validate manifest and checksums
  2. Apply schema DDL (create tables)
  3. Load entities (nodes first)
  4. Load edges (relationships second)
  5. Update metadata tracking

  ## Options

  - `:dataset` - Dataset to load (default: `:czech`)
  - `:version` - Dataset version (default: `:v1`)
  - `:batch_size` - Records per batch (default: 100)
  - `:dry_run` - Validate only, don't write to DB (default: false)
  - `:force` - Skip confirmation prompts (default: false)
  - `:verbose` - Show per-record progress (default: false)

  ## Examples

      # Load Czech v1 with defaults
      {:ok, result} = Seeds.load(adapter)

      # Load with custom batch size and verbose output
      {:ok, result} = Seeds.load(adapter,
        batch_size: 50, verbose: true)

      # Dry-run validation only
      {:ok, result} = Seeds.load(adapter, dry_run: true)
  """
  @spec load(adapter(), keyword()) :: {:ok, load_result()} | {:error, term()}
  def load(adapter, opts \\ []) do
    dataset = Keyword.get(opts, :dataset, @default_dataset)
    version = Keyword.get(opts, :version, @default_version)
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic_storage_kuzudb, :seed, :load, :start],
      %{system_time: System.system_time()},
      %{dataset: dataset, version: version, dry_run: dry_run}
    )

    try do
      with {:ok, _manifest} <- validate_manifest(dataset, version),
           {:ok, _schema} <- maybe_apply_schema(adapter, dataset, version, dry_run),
           {:ok, entity_result} <- load_entities(adapter, dataset, version, batch_size, dry_run, verbose),
           {:ok, edge_result} <- load_edges(adapter, dataset, version, batch_size, dry_run, verbose),
           :ok <- maybe_update_metadata(adapter, dataset, version, dry_run) do

        duration_ms = System.monotonic_time(:millisecond) - start_time

        result = %{
          entities_loaded: entity_result.loaded,
          edges_loaded: edge_result.loaded,
          errors: entity_result.errors ++ edge_result.errors,
          duration_ms: duration_ms,
          dataset: dataset,
          version: version
        }

        :telemetry.execute(
          [:prismatic_storage_kuzudb, :seed, :load, :stop],
          %{
            duration: duration_ms * 1_000_000, # nanoseconds for telemetry
            entities_loaded: result.entities_loaded,
            edges_loaded: result.edges_loaded,
            error_count: length(result.errors)
          },
          %{dataset: dataset, version: version, dry_run: dry_run}
        )

        {:ok, result}
      else
        error ->
          duration_ms = System.monotonic_time(:millisecond) - start_time

          :telemetry.execute(
            [:prismatic_storage_kuzudb, :seed, :load, :error],
            %{duration: duration_ms * 1_000_000},
            %{dataset: dataset, version: version, error: error}
          )

          error
      end
    rescue
      exception ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_storage_kuzudb, :seed, :load, :error],
          %{duration: duration_ms * 1_000_000},
          %{dataset: dataset, version: version, exception: exception}
        )

        {:error, exception}
    end
  end

  @doc """
  Validate seed dataset without loading.

  Performs thorough validation:
  - Manifest integrity (checksums, counts)
  - JSONL parsing and field validation
  - Cross-reference validation (edges → entities)
  - Schema compatibility check

  ## Options

  Same as `load/2` but always operates in dry-run mode.
  """
  @spec validate(keyword()) :: {:ok, validation_result()} | {:error, term()}
  def validate(opts \\ []) do
    dataset = Keyword.get(opts, :dataset, @default_dataset)
    version = Keyword.get(opts, :version, @default_version)

    :telemetry.execute(
      [:prismatic_storage_kuzudb, :seed, :validate, :start],
      %{system_time: System.system_time()},
      %{dataset: dataset, version: version}
    )

    with {:ok, _manifest} <- validate_manifest(dataset, version),
         {:ok, entity_result} <- CzechSeedValidator.validate_entities_file(dataset, version),
         {:ok, edge_result} <- CzechSeedValidator.validate_edges_file(dataset, version),
         {:ok, _xref} <- CzechSeedValidator.validate_cross_references(dataset, version) do

      result = %{
        valid: entity_result.valid + edge_result.valid,
        invalid: entity_result.invalid + edge_result.invalid,
        errors: entity_result.errors ++ edge_result.errors,
        dataset: dataset,
        version: version
      }

      :telemetry.execute(
        [:prismatic_storage_kuzudb, :seed, :validate, :stop],
        %{valid: result.valid, invalid: result.invalid, error_count: length(result.errors)},
        %{dataset: dataset, version: version}
      )

      {:ok, result}
    else
      error ->
        :telemetry.execute(
          [:prismatic_storage_kuzudb, :seed, :validate, :error],
          %{},
          %{dataset: dataset, version: version, error: error}
        )

        error
    end
  end

  @doc """
  Get current seed data status from KuzuDB.

  Returns entity/edge counts, loaded datasets, and metadata.
  """
  @spec status(adapter(), keyword()) :: {:ok, status_result()} | {:error, term()}
  def status(_adapter, _opts \\ []) do
    # Implementation will query KuzuDB for current state
    # TODO: Implement status checking logic
    {:ok, %{
      datasets: [],
      total_entities: 0,
      total_edges: 0,
      last_loaded: nil,
      schema_version: nil
    }}
  end

  @doc """
  Reset (delete) seed data from KuzuDB.

  ## Options

  - `:dataset` - Dataset to reset (default: `:czech`)
  - `:keep_schema` - Keep table structure, delete data only (default: false)
  - `:force` - Skip confirmation prompt (default: false)
  """
  @spec reset(adapter(), keyword()) :: :ok | {:error, term()}
  def reset(_adapter, _opts \\ []) do
    # Implementation will drop tables or truncate data
    # TODO: Implement reset logic
    :ok
  end

  # Private helpers

  defp validate_manifest(dataset, version) do
    CzechSeedManifest.read_and_verify(dataset, version)
  end

  defp maybe_apply_schema(adapter, dataset, version, dry_run) do
    if dry_run do
      {:ok, :skipped}
    else
      CzechSeedSchema.apply_schema(adapter, dataset, version)
    end
  end

  defp load_entities(adapter, dataset, version, batch_size, dry_run, verbose) do
    if dry_run do
      CzechSeedValidator.validate_entities_file(dataset, version)
    else
      CzechSeedLoader.load_entities(adapter, dataset, version,
        batch_size: batch_size, verbose: verbose)
    end
  end

  defp load_edges(adapter, dataset, version, batch_size, dry_run, verbose) do
    if dry_run do
      CzechSeedValidator.validate_edges_file(dataset, version)
    else
      CzechSeedLoader.load_edges(adapter, dataset, version,
        batch_size: batch_size, verbose: verbose)
    end
  end

  defp maybe_update_metadata(_adapter, _dataset, _version, dry_run) do
    if dry_run do
      :ok
    else
      # Update SeedMetadata table with completion info
      :ok
    end
  end
end