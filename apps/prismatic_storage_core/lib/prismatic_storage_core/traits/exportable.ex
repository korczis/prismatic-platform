defmodule PrismaticStorageCore.Traits.Exportable do
  @moduledoc """
  Unified export behaviour for all storage adapters.

  This trait enables consistent data export/import capabilities across all storage
  backends (ETS, Ecto, Meilisearch, KuzuDB), providing a universal interface for
  data portability, backup, migration, and interoperability.

  ## Core Principles

  - **Format Agnostic**: Supports multiple export formats per adapter
  - **Streaming Support**: Large datasets exported via streams for memory efficiency
  - **Async Operations**: Non-blocking exports for large datasets
  - **Adapter-Specific Formats**: Each adapter can define native formats
  - **Roundtrip Guarantee**: Export -> Import produces equivalent data

  ## Supported Formats by Adapter

  | Adapter | Formats |
  |---------|---------|
  | **ETS** | `:json`, `:erlang_term`, `:csv` |
  | **Ecto** | `:json`, `:csv`, `:sql`, `:jsonl` |
  | **Meilisearch** | `:json`, `:jsonl`, `:ndjson` |
  | **KuzuDB** | `:json`, `:cypher`, `:csv` |

  ## Associated Types

  - `format` - Export format atom (`:json`, `:csv`, `:erlang_term`, etc.)
  - `export_data` - Binary data in the specified format
  - `import_count` - Number of records successfully imported

  ## Usage Examples

      defmodule MyStorageAdapter do
        use PrismaticStorageCore.Adapter,
          traits: [
            PrismaticStorageCore.Traits.Storable,
            PrismaticStorageCore.Traits.Exportable
          ]

        @impl PrismaticStorageCore.Traits.Exportable
        def export(adapter, format, opts \\\\ []) do
          # Implementation
          {:ok, binary_data}
        end

        @impl PrismaticStorageCore.Traits.Exportable
        def import_data(adapter, data, format, opts \\\\ []) do
          # Implementation
          {:ok, records_imported}
        end

        @impl PrismaticStorageCore.Traits.Exportable
        def supported_formats do
          [:json, :csv, :erlang_term]
        end
      end

  ## Integration Examples

      # Create adapter instance
      adapter = PrismaticStorageEts.new()

      # Export all data as JSON
      {:ok, json_data} = PrismaticStorageEts.export(adapter, :json)

      # Export with filtering
      {:ok, filtered} = PrismaticStorageEts.export(adapter, :json,
        filter: fn {key, _value} -> String.starts_with?(key, "user:") end
      )

      # Async export for large datasets
      {:ok, task} = PrismaticStorageEts.export_async(adapter, :json)
      {:ok, data} = Task.await(task, :timer.minutes(5))

      # Import data
      {:ok, count} = PrismaticStorageEts.import_data(adapter, json_data, :json)

      # Stream export for memory efficiency
      stream = PrismaticStorageEts.export_stream(adapter, :jsonl)
      File.stream!("backup.jsonl") |> Stream.into(stream) |> Stream.run()

  ## Performance Considerations

  - Use `export_stream/3` for datasets > 10,000 records
  - Use `export_async/3` for non-blocking operations
  - Batch size can be configured via `:batch_size` option
  - Memory-mapped exports available for supported formats

  """

  @type adapter :: term()
  @type format :: :json | :csv | :erlang_term | :sql | :cypher | :jsonl | :ndjson | atom()
  @type export_data :: binary()
  @type import_count :: non_neg_integer()
  @type options :: keyword()
  @type error :: term()

  @doc """
  Exports all data from the adapter in the specified format.

  Returns `{:ok, binary_data}` on success where binary_data is the exported
  content in the requested format. Returns `{:error, reason}` on failure.

  ## Options

  - `:filter` - Function to filter records `(key, value) -> boolean()`
  - `:transform` - Function to transform records before export
  - `:batch_size` - Number of records per batch (default: 1000)
  - `:timeout` - Export operation timeout (default: 60_000ms)
  - `:pretty` - Pretty-print output for JSON formats (default: false)
  - `:include_metadata` - Include export metadata header (default: true)

  ## Format-Specific Options

  ### JSON/JSONL
  - `:keys` - `:atoms` | `:strings` (default: `:strings`)

  ### CSV
  - `:headers` - Include header row (default: true)
  - `:delimiter` - Field delimiter (default: ",")

  ### Erlang Term
  - `:compressed` - Apply compression (default: false)

  ### SQL
  - `:table_name` - Target table name for INSERT statements
  - `:include_schema` - Include CREATE TABLE statement

  ### Cypher
  - `:node_label` - Node label for CREATE statements

  ## Examples

      adapter = MyAdapter.new()

      # Basic JSON export
      {:ok, json} = MyAdapter.export(adapter, :json)

      # Filtered export
      {:ok, users} = MyAdapter.export(adapter, :json,
        filter: fn {key, _} -> String.starts_with?(key, "user:") end
      )

      # Pretty-printed export
      {:ok, pretty_json} = MyAdapter.export(adapter, :json, pretty: true)

      # CSV with custom delimiter
      {:ok, csv} = MyAdapter.export(adapter, :csv, delimiter: ";")

  ## Error Cases

      # Unsupported format
      {:error, :unsupported_format}

      # Export timeout
      {:error, :timeout}

      # Serialization error
      {:error, {:serialization_error, reason}}

  """
  @callback export(adapter(), format(), options()) ::
              {:ok, export_data()} | {:error, error()}

  @doc """
  Exports data asynchronously, returning a Task.

  Useful for large exports that should not block the calling process.
  The task can be awaited with `Task.await/2`.

  ## Options

  Same as `export/3`, plus:
  - `:supervisor` - Task.Supervisor to use (default: creates inline task)

  ## Examples

      adapter = MyAdapter.new()

      # Start async export
      {:ok, task} = MyAdapter.export_async(adapter, :json)

      # Do other work...

      # Await result
      {:ok, data} = Task.await(task, :timer.minutes(10))

      # Or use Task.Supervisor for better control
      {:ok, task} = MyAdapter.export_async(adapter, :json,
        supervisor: MyApp.TaskSupervisor
      )

  ## Error Cases

      # Task startup failed
      {:error, :task_startup_failed}

  """
  @callback export_async(adapter(), format(), options()) ::
              {:ok, Task.t()} | {:error, error()}

  @doc """
  Creates a stream for exporting data in chunks.

  Returns a Stream that yields chunks of exported data. Ideal for
  writing directly to files or network streams without loading
  all data into memory.

  ## Options

  - `:chunk_size` - Bytes per chunk (default: 65_536)
  - `:batch_size` - Records per batch (default: 1000)
  - Other format-specific options from `export/3`

  ## Examples

      adapter = MyAdapter.new()

      # Stream to file
      adapter
      |> MyAdapter.export_stream(:jsonl)
      |> Stream.into(File.stream!("backup.jsonl"))
      |> Stream.run()

      # Stream with transformation
      adapter
      |> MyAdapter.export_stream(:json, batch_size: 500)
      |> Stream.map(&compress_chunk/1)
      |> Enum.to_list()

  """
  @callback export_stream(adapter(), format(), options()) :: Enumerable.t()

  @doc """
  Returns the list of export formats supported by this adapter.

  Each adapter supports a different set of formats based on its
  underlying storage technology.

  ## Examples

      PrismaticStorageEts.supported_formats()
      [:json, :erlang_term, :csv, :jsonl]

      PrismaticStorageKuzudb.supported_formats()
      [:json, :cypher, :csv]

  """
  @callback supported_formats() :: [format()]

  @doc """
  Imports data from the specified format into the adapter.

  Returns `{:ok, count}` where count is the number of records
  successfully imported. Returns `{:error, reason}` on failure.

  ## Options

  - `:upsert` - Update existing records (default: true)
  - `:batch_size` - Records per batch insert (default: 1000)
  - `:timeout` - Import operation timeout (default: 300_000ms)
  - `:on_error` - Error handling: `:stop` | `:continue` | `:rollback`
  - `:validate` - Validate records before import (default: true)
  - `:transform` - Function to transform records during import

  ## Format-Specific Options

  ### JSON/JSONL
  - `:keys` - `:atoms` | `:strings` (default: `:strings`)

  ### CSV
  - `:headers` - First row is headers (default: true)
  - `:key_column` - Column to use as key (default: first column)
  - `:delimiter` - Field delimiter (default: ",")

  ### Erlang Term
  - `:safe` - Use safe decoding (default: true)

  ### SQL
  - `:execute` - Actually execute statements (default: true)

  ### Cypher
  - `:execute` - Actually execute statements (default: true)

  ## Examples

      adapter = MyAdapter.new()

      # Basic import
      {:ok, count} = MyAdapter.import_data(adapter, json_data, :json)

      # Import with transformation
      {:ok, count} = MyAdapter.import_data(adapter, csv_data, :csv,
        transform: fn record -> Map.put(record, :imported_at, DateTime.utc_now()) end
      )

      # Import with error handling
      {:ok, count} = MyAdapter.import_data(adapter, data, :json,
        on_error: :continue  # Skip failed records
      )

  ## Error Cases

      # Unsupported format
      {:error, :unsupported_format}

      # Parse error
      {:error, {:parse_error, line, reason}}

      # Validation error
      {:error, {:validation_error, record, reason}}

      # Partial import (when on_error: :stop)
      {:error, {:partial_import, imported_count, failed_record}}

  """
  @callback import_data(adapter(), export_data(), format(), options()) ::
              {:ok, import_count()} | {:error, error()}

  @doc """
  Imports data from a stream in the specified format.

  Efficiently imports large datasets from a stream source without
  loading all data into memory at once.

  ## Options

  Same as `import_data/4`

  ## Examples

      adapter = MyAdapter.new()

      # Import from file stream
      {:ok, count} = "backup.jsonl"
      |> File.stream!()
      |> MyAdapter.import_stream(adapter, :jsonl)

      # Import from network stream
      {:ok, count} = http_stream
      |> MyAdapter.import_stream(adapter, :json, batch_size: 500)

  """
  @callback import_stream(Enumerable.t(), adapter(), format(), options()) ::
              {:ok, import_count()} | {:error, error()}

  @doc """
  Validates that the provided data can be imported in the specified format.

  Performs a dry-run validation without actually importing data.
  Useful for pre-flight checks before large imports.

  ## Options

  - `:sample_size` - Number of records to validate (default: 100)
  - `:strict` - Fail on any validation error (default: true)

  ## Examples

      adapter = MyAdapter.new()

      # Validate before import
      case MyAdapter.validate_import(adapter, data, :json) do
        :ok ->
          MyAdapter.import_data(adapter, data, :json)
        {:error, errors} ->
          Logger.error("Import validation failed: \#{inspect(errors)}")
      end

  ## Returns

  - `:ok` - Data is valid for import
  - `{:error, [{line, reason}]}` - List of validation errors

  """
  @callback validate_import(adapter(), export_data(), format(), options()) ::
              :ok | {:error, [{non_neg_integer(), error()}]}

  @doc """
  Returns export metadata including record count, format info, and checksums.

  Useful for verifying exports and planning imports.

  ## Examples

      adapter = MyAdapter.new()
      {:ok, data} = MyAdapter.export(adapter, :json)

      {:ok, metadata} = MyAdapter.export_metadata(adapter, data, :json)
      # %{
      #   record_count: 1500,
      #   format: :json,
      #   byte_size: 245_000,
      #   checksum: "sha256:abc123...",
      #   exported_at: ~U[2024-01-15 10:30:00Z],
      #   adapter: "PrismaticStorageEts",
      #   version: "1.0.0"
      # }

  """
  @callback export_metadata(adapter(), export_data(), format()) ::
              {:ok, map()} | {:error, error()}

  # Mark streaming and validation callbacks as optional
  # Adapters can provide optimized implementations or use defaults
  @optional_callbacks export_async: 3,
                      export_stream: 3,
                      import_stream: 4,
                      validate_import: 4,
                      export_metadata: 3

  @doc """
  Returns the associated types for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Exportable.associated_types(MyAdapter)
      %{format: :atom, export_data: :binary, import_count: :non_neg_integer}

  """
  @spec associated_types(module()) :: map()
  @doc """
  Executes associated types.

    iex> PrismaticStorageCore.Traits.Exportable.associated_types(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Exportable.associated_types(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Exportable.associated_types(arg_3)
    result
  """
  def associated_types(_adapter_module) do
    %{
      format: :atom,
      export_data: :binary,
      import_count: :non_neg_integer
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Exportable.associated_constants(MyAdapter)
      %{default_batch_size: 1000, default_timeout: 60000, ...}

  """
  @spec associated_constants(module()) :: map()
  @doc """
  Executes associated constants.

    iex> PrismaticStorageCore.Traits.Exportable.associated_constants(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Exportable.associated_constants(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Exportable.associated_constants(arg_3)
    result
  """
  def associated_constants(_adapter_module) do
    %{
      default_batch_size: 1000,
      default_export_timeout: 60_000,
      default_import_timeout: 300_000,
      default_chunk_size: 65_536,
      supported_base_formats: [:json, :csv, :jsonl]
    }
  end

  @doc """
  Checks if a format is supported by examining the adapter's supported_formats.

  ## Examples

      PrismaticStorageCore.Traits.Exportable.format_supported?(MyAdapter, :json)
      true

      PrismaticStorageCore.Traits.Exportable.format_supported?(MyAdapter, :xml)
      false

  """
  @spec format_supported?(module(), format()) :: boolean()
  def format_supported?(adapter_module, format) do
    format in adapter_module.supported_formats()
  end
end
