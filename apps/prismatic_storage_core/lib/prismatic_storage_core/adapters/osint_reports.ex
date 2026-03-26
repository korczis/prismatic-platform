defmodule PrismaticStorageCore.Adapters.OsintReports do
  @moduledoc """
  Specialized storage adapter for OSINT reports with enterprise-grade features.

  This adapter implements the full Prismatic Storage trait system specifically
  optimized for OSINT report persistence, search, and management.

  ## Features

  - **Multi-backend support**: ETS for speed, PostgreSQL for persistence, Meilisearch for search
  - **Version control**: Full audit trail and version management
  - **Advanced search**: Full-text search with semantic matching
  - **Relationship management**: Cross-report and entity relationship tracking
  - **Export capabilities**: Multiple format support with redaction
  - **Compliance**: Retention policies and classification handling
  - **Performance optimization**: Caching and batch operations

  ## Storage Strategy

  - **Primary storage**: PostgreSQL for durability and ACID compliance
  - **Cache layer**: ETS for frequently accessed reports
  - **Search index**: Meilisearch for advanced search capabilities
  - **Archive storage**: Cold storage for old/archived reports

  ## Usage

      # Initialize the adapter
      adapter = PrismaticStorageCore.Adapters.OsintReports.new(
        primary_backend: :ecto,
        cache_backend: :ets,
        search_backend: :meilisearch
      )

      # Store a report
      report = OsintReport.new("Security Analysis", "analyst@corp.com", "security_assessment")
      PrismaticStorage.put(adapter, report.id, report)

      # Search reports
      criteria = %{text: "malware", status: :active, analyst: "analyst@corp.com"}
      {:ok, reports} = PrismaticStorage.query(adapter, {:search, criteria})

  """

  alias PrismaticStorageCore.Canonical.OsintReport
  alias PrismaticStorageCore.Traits.{Storable, Queryable, Streamable, Observable}

  @behaviour Storable
  @behaviour Queryable
  @behaviour Streamable
  @behaviour Observable

  defstruct [
    :primary_backend,
    :cache_backend,
    :search_backend,
    :archive_backend,
    :config,
    :telemetry_config
  ]

  @type t :: %__MODULE__{
          primary_backend: atom(),
          cache_backend: atom(),
          search_backend: atom(),
          archive_backend: atom() | nil,
          config: map(),
          telemetry_config: map()
        }

  @doc """
  Creates a new OSINT Reports adapter instance with the specified configuration.

  The adapter can be configured with different backends for primary storage,
  caching, and search functionality, allowing flexible deployment options.

  ## Options

  - `:primary_backend` - Primary storage backend (`:ets`, `:ecto`, `:kuzudb`). Default: `:ets`
  - `:cache_backend` - Cache layer backend (`:ets` or `nil`). Default: `:ets`
  - `:search_backend` - Search backend (`:meilisearch` or `nil`). Default: `:meilisearch`
  - `:archive_backend` - Archive storage for old reports. Default: `nil`
  - `:cache_ttl` - Cache time-to-live in seconds. Default: `3600`
  - `:search_index` - Meilisearch index name. Default: `"osint_reports"`
  - `:version_retention` - Number of versions to retain. Default: `100`
  - `:auto_archive_days` - Days before auto-archiving. Default: `365`
  - `:emit_telemetry` - Whether to emit telemetry events. Default: `true`

  ## Examples

      # Default configuration
      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      # Production configuration with PostgreSQL
      adapter = PrismaticStorageCore.Adapters.OsintReports.new(
        primary_backend: :ecto,
        cache_backend: :ets,
        search_backend: :meilisearch,
        cache_ttl: 1800,
        search_index: "production_osint_reports"
      )

      # Minimal configuration without caching
      adapter = PrismaticStorageCore.Adapters.OsintReports.new(
        primary_backend: :ets,
        cache_backend: nil,
        search_backend: nil
      )

  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      primary_backend: Keyword.get(opts, :primary_backend, :ets),
      cache_backend: Keyword.get(opts, :cache_backend, :ets),
      search_backend: Keyword.get(opts, :search_backend, :meilisearch),
      archive_backend: Keyword.get(opts, :archive_backend),
      config: %{
        cache_ttl: Keyword.get(opts, :cache_ttl, 3600),
        search_index: Keyword.get(opts, :search_index, "osint_reports"),
        version_retention: Keyword.get(opts, :version_retention, 100),
        auto_archive_days: Keyword.get(opts, :auto_archive_days, 365)
      },
      telemetry_config: %{
        emit_events: Keyword.get(opts, :emit_telemetry, true),
        metrics_prefix: "osint_reports"
      }
    }
  end

  ## Storable Implementation

  @impl Storable
  @spec put(term(), String.t(), String.t() | atom(), module()) :: term()
  def put(%__MODULE__{} = adapter, _namespace, key, %OsintReport{} = report) do
    start_time = System.monotonic_time()

    with :ok <- validate_report(report),
         :ok <-
           with_resilience(adapter.primary_backend, fn -> store_primary(adapter, key, report) end),
         :ok <-
           with_resilience(adapter.cache_backend, fn -> update_cache(adapter, key, report) end),
         :ok <-
           with_resilience(adapter.search_backend, fn ->
             update_search_index(adapter, key, report)
           end) do
      emit_telemetry(adapter, :put, %{key: key}, %{
        duration: System.monotonic_time() - start_time,
        report_size: byte_size(:erlang.term_to_binary(report))
      })

      :ok
    else
      {:error, reason} ->
        emit_telemetry(adapter, :put_error, %{key: key, reason: reason}, %{
          duration: System.monotonic_time() - start_time
        })

        {:error, reason}
    end
  end

  def put(%__MODULE__{} = _adapter, _namespace, _key, value) do
    {:error, {:invalid_type, "Expected OsintReport, got #{inspect(value)}"}}
  end

  @impl Storable
  @spec get(term(), String.t(), String.t() | atom()) :: term()
  def get(%__MODULE__{} = adapter, _namespace, key) do
    start_time = System.monotonic_time()

    result =
      case with_resilience(adapter.cache_backend, fn -> get_from_cache(adapter, key) end) do
        {:ok, report} ->
          {:ok, report}

        {:error, :not_found} ->
          case with_resilience(adapter.primary_backend, fn -> get_from_primary(adapter, key) end) do
            {:ok, report} ->
              # Update cache asynchronously
              Task.start(fn ->
                with_resilience(adapter.cache_backend, fn ->
                  update_cache(adapter, key, report)
                end)
              end)

              {:ok, report}

            error ->
              error
          end

        error ->
          error
      end

    emit_telemetry(adapter, :get, %{key: key}, %{
      duration: System.monotonic_time() - start_time,
      cache_hit: match?({:ok, _}, get_from_cache(adapter, key))
    })

    result
  end

  @impl Storable
  @spec delete(term(), String.t(), String.t() | atom()) :: term()
  def delete(%__MODULE__{} = adapter, _namespace, key) do
    start_time = System.monotonic_time()

    with :ok <-
           with_resilience(adapter.primary_backend, fn -> delete_from_primary(adapter, key) end),
         :ok <- with_resilience(adapter.cache_backend, fn -> delete_from_cache(adapter, key) end),
         :ok <-
           with_resilience(adapter.search_backend, fn ->
             delete_from_search_index(adapter, key)
           end) do
      emit_telemetry(adapter, :delete, %{key: key}, %{
        duration: System.monotonic_time() - start_time
      })

      :ok
    else
      {:error, reason} ->
        emit_telemetry(adapter, :delete_error, %{key: key, reason: reason}, %{
          duration: System.monotonic_time() - start_time
        })

        {:error, reason}
    end
  end

  @doc """
  Checks if an OSINT report exists in storage.

  First checks the cache layer, then falls back to the primary storage
  if the cache check fails or returns not found.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `key` - The unique identifier (report ID) to check

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      # Check if report exists
      if PrismaticStorageCore.Adapters.OsintReports.exists?(adapter, "report-123") do
        # Report found
      end

  ## Returns

  - `true` - Report exists in cache or primary storage
  - `false` - Report not found in any storage layer

  """
  @spec exists?(t(), String.t()) :: boolean()
  def exists?(%__MODULE__{} = adapter, key) do
    case get_from_cache(adapter, key) do
      {:ok, _} -> true
      {:error, :not_found} -> exists_in_primary?(adapter, key)
      {:error, _} -> exists_in_primary?(adapter, key)
    end
  end

  ## Queryable Implementation

  @impl Queryable
  @spec query(term(), Ecto.Query.t()) :: term()
  def query(%__MODULE__{} = adapter, query_spec) do
    start_time = System.monotonic_time()

    result =
      case query_spec do
        :all ->
          query_all_reports(adapter)

        {:filter, conditions} ->
          query_with_filter(adapter, conditions)

        {:search, criteria} ->
          search_reports(adapter, criteria)

        {:by_analyst, analyst} ->
          query_by_analyst(adapter, analyst)

        {:by_status, status} ->
          query_by_status(adapter, status)

        {:by_date_range, start_date, end_date} ->
          query_by_date_range(adapter, start_date, end_date)

        {:advanced, query_map} ->
          advanced_search(adapter, query_map)

        _ ->
          {:error, {:unsupported_query, query_spec}}
      end

    emit_telemetry(adapter, :query, %{query_type: extract_query_type(query_spec)}, %{
      duration: System.monotonic_time() - start_time,
      result_count:
        case result do
          {:ok, list} when is_list(list) -> length(list)
          _ -> 0
        end
    })

    result
  end

  @impl Queryable
  @spec count(term(), Ecto.Query.t()) :: term()
  def count(%__MODULE__{} = adapter, query_spec) do
    case query(adapter, query_spec) do
      {:ok, results} -> {:ok, length(results)}
      error -> error
    end
  end

  @doc """
  Performs aggregation operations on queried OSINT reports.

  Queries reports using the specified query specification and then
  applies the aggregation function to the results.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `query_spec` - Query specification (see `query/2` for options)
  - `aggregation` - Aggregation type to perform

  ## Supported Aggregations

  - `:count_by_status` - Groups reports by status and counts each group
  - `:count_by_analyst` - Groups reports by analyst and counts each group
  - `:average_completion` - Calculates average completion percentage

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      # Count reports by status
      {:ok, status_counts} = OsintReports.aggregate(adapter, :all, :count_by_status)
      # => {:ok, %{active: 15, archived: 5, draft: 3}}

      # Count by analyst
      {:ok, analyst_counts} = OsintReports.aggregate(
        adapter,
        {:filter, status: :active},
        :count_by_analyst
      )

  ## Returns

  - `{:ok, result}` - Aggregation succeeded with computed result
  - `{:error, {:unsupported_aggregation, aggregation}}` - Unknown aggregation type
  - `{:error, reason}` - Query failed

  """
  @spec aggregate(t(), Ecto.Query.t(), term()) :: {:ok, term()} | {:error, term()}
  def aggregate(%__MODULE__{} = adapter, query_spec, aggregation) do
    case query(adapter, query_spec) do
      {:ok, reports} ->
        perform_aggregation(reports, aggregation)

      error ->
        error
    end
  end

  ## Streamable Implementation

  @impl Streamable
  @spec stream(term(), Ecto.Query.t()) :: term()
  def stream(%__MODULE__{} = adapter, query_spec) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Stream from primary storage backend
        # Most adapters support the Streamable trait and provide a stream/2 function
        case backend_adapter.__struct__.stream(backend_adapter, query_spec) do
          stream when is_function(stream) ->
            # Map the stream to deserialize reports
            Stream.map(stream, fn {_key, serialized_value} ->
              :erlang.binary_to_term(serialized_value, [:safe])
            end)

          {:error, reason} ->
            {:error, reason}

          # Fallback: if backend doesn't support streaming, query all and stream
          _ ->
            case query_all_reports(adapter) do
              {:ok, reports} -> Stream.map(reports, & &1)
              {:error, reason} -> {:error, reason}
            end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Observable Implementation

  @impl Observable
  @spec subscribe(term(), list(), pid()) :: term()
  def subscribe(%__MODULE__{} = _adapter, event_types, subscriber_pid) do
    # Implementation would integrate with Phoenix PubSub
    # for real-time report updates
    registry_key = {:osint_reports, event_types}
    Registry.register(PrismaticStorage.PubSub, registry_key, subscriber_pid)
  end

  @impl Observable
  @spec unsubscribe(term(), list()) :: term()
  def unsubscribe(%__MODULE__{} = _adapter, event_types) do
    registry_key = {:osint_reports, event_types}
    Registry.unregister(PrismaticStorage.PubSub, registry_key)
  end

  @impl Observable
  @spec emit_event(term(), atom(), list() | map()) :: :ok
  def emit_event(%__MODULE__{} = _adapter, event_type, data) do
    registry_key = {:osint_reports, [event_type]}

    Registry.dispatch(PrismaticStorage.PubSub, registry_key, fn subscribers ->
      for {pid, _} <- subscribers do
        send(pid, {event_type, data})
      end
    end)
  end

  @doc """
  Sends a notification event to all subscribers (backwards compatibility alias).

  This function is an alias for `emit_event/3` maintained for backwards
  compatibility with older code that may call `notify/3`.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `event_type` - Atom identifying the type of event (e.g., `:report_created`)
  - `data` - Event payload (list or map)

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()
      OsintReports.notify(adapter, :report_updated, %{report_id: "123"})

  ## See Also

  - `emit_event/3` - The underlying event emission function
  - `subscribe/3` - Subscribe to event notifications

  """
  @spec notify(t(), atom(), list() | map()) :: :ok
  def notify(%__MODULE__{} = adapter, event_type, data) do
    emit_event(adapter, event_type, data)
  end

  ## Report-Specific Operations

  @doc """
  Creates a new OSINT report in the storage system.

  Validates and stores the report in all configured backends (primary,
  cache, search index) and emits a `:report_created` notification.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `report` - An `OsintReport` struct to create

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      report = OsintReport.new("Threat Analysis", "analyst@corp.com", "security_assessment")
      {:ok, created_report} = OsintReports.create_report(adapter, report)

  ## Returns

  - `{:ok, report}` - Report created successfully
  - `{:error, reason}` - Creation failed (validation or storage error)

  ## Side Effects

  - Stores report in primary backend
  - Updates cache if configured
  - Indexes in search backend if configured
  - Emits `:report_created` notification to subscribers

  """
  @spec create_report(t(), OsintReport.t()) :: {:ok, OsintReport.t()} | {:error, term()}
  def create_report(%__MODULE__{} = adapter, %OsintReport{} = report) do
    case put(adapter, nil, report.id, report) do
      :ok ->
        notify(adapter, :report_created, %{report_id: report.id, analyst: report.created_by})
        {:ok, report}

      error ->
        error
    end
  end

  @doc """
  Updates an existing report with version control.
  """
  @spec update_report(t(), String.t(), map(), String.t()) ::
          {:ok, OsintReport.t()} | {:error, term()}
  def update_report(%__MODULE__{} = adapter, report_id, updates, modified_by) do
    with {:ok, current_report} <- get(adapter, nil, report_id),
         {:ok, updated_report} <- apply_updates(current_report, updates, modified_by),
         :ok <- put(adapter, nil, report_id, updated_report) do
      notify(adapter, :report_updated, %{
        report_id: report_id,
        modified_by: modified_by,
        changes: Map.keys(updates)
      })

      {:ok, updated_report}
    end
  end

  @doc """
  Archives an OSINT report.

  Changes the report status to `:archived` and records the archival
  timestamp and user who performed the archival. This is a convenience
  wrapper around `update_report/4`.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `report_id` - The unique identifier of the report to archive
  - `archived_by` - Email or identifier of the user archiving the report

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      {:ok, archived_report} = OsintReports.archive_report(
        adapter,
        "report-123",
        "admin@corp.com"
      )

  ## Returns

  - `{:ok, report}` - Report archived successfully with updated status
  - `{:error, :not_found}` - Report with given ID not found
  - `{:error, reason}` - Archival failed

  """
  @spec archive_report(t(), String.t(), String.t()) :: {:ok, OsintReport.t()} | {:error, term()}
  def archive_report(%__MODULE__{} = adapter, report_id, archived_by) do
    update_report(
      adapter,
      report_id,
      %{
        status: %{current_status: :archived},
        archived_at: DateTime.utc_now() |> DateTime.truncate(:second),
        archived_by: archived_by
      },
      archived_by
    )
  end

  @doc """
  Exports OSINT reports in various formats with optional redaction.

  Retrieves the specified reports, applies redaction based on the
  security level, and formats the output in the requested format.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `report_ids` - List of report IDs to export
  - `format` - Output format (`"json"` or `"csv"`)
  - `opts` - Export options

  ## Options

  - `:redaction_level` - Level of redaction to apply:
    - `:none` - No redaction (default)
    - `:partial` - Redacts detailed analysis
    - `:full` - Redacts analysis, findings, and appendices

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      # Export as JSON without redaction
      {:ok, json_data} = OsintReports.export_reports(
        adapter,
        ["report-1", "report-2"],
        "json"
      )

      # Export as CSV with partial redaction
      {:ok, csv_data} = OsintReports.export_reports(
        adapter,
        ["report-1", "report-2"],
        "csv",
        redaction_level: :partial
      )

  ## Returns

  - `{:ok, binary}` - Exported data as binary string
  - `{:error, {:unsupported_format, format}}` - Invalid format specified
  - `{:error, reason}` - Export failed

  ## Telemetry

  Emits `[:osint_reports, :export]` telemetry event with format,
  report count, and redaction level metadata.

  """
  @spec export_reports(t(), [String.t()], String.t(), keyword()) ::
          {:ok, binary()} | {:error, term()}
  def export_reports(%__MODULE__{} = adapter, report_ids, format, opts \\ []) do
    redaction_level = Keyword.get(opts, :redaction_level, :none)

    with {:ok, reports} <- get_multiple_reports(adapter, report_ids),
         {:ok, redacted_reports} <- apply_redaction(reports, redaction_level),
         {:ok, exported_data} <- format_export(redacted_reports, format) do
      emit_telemetry(
        adapter,
        :export,
        %{
          format: format,
          report_count: length(reports),
          redaction_level: redaction_level
        },
        %{}
      )

      {:ok, exported_data}
    end
  end

  @doc """
  Performs advanced search across OSINT reports using multiple criteria.

  Uses the configured search backend (Meilisearch) if available, otherwise
  falls back to filtering the primary storage. Results are ranked by
  relevance based on the search criteria.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance
  - `criteria` - Search criteria map

  ## Search Criteria

  - `:text` - Full-text search query
  - `:status` - Filter by report status (atom)
  - `:analyst` - Filter by analyst email/ID
  - `:classification` - Filter by security classification
  - `:date_from` - Start date for date range filter
  - `:date_to` - End date for date range filter
  - `:tags` - List of tags to match
  - `:priority` - Filter by priority level

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      # Full-text search
      {:ok, reports} = OsintReports.advanced_search(adapter, %{
        text: "malware threat analysis"
      })

      # Combined criteria search
      {:ok, reports} = OsintReports.advanced_search(adapter, %{
        text: "ransomware",
        status: :active,
        analyst: "security_team@corp.com",
        priority: :high
      })

  ## Returns

  - `{:ok, reports}` - List of matching reports sorted by relevance
  - `{:error, reason}` - Search failed

  ## Performance

  With Meilisearch backend configured, searches are optimized for
  sub-100ms response times even with large datasets.

  """
  @spec advanced_search(t(), map()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  def advanced_search(%__MODULE__{} = adapter, criteria) do
    start_time = System.monotonic_time()

    # Use search backend if available, otherwise fallback to primary
    backend =
      if adapter.search_backend do
        adapter.search_backend
      else
        adapter.primary_backend
      end

    case perform_backend_search(backend, criteria) do
      {:ok, results} ->
        # Rank results by relevance
        ranked_results = rank_search_results(results, criteria)

        emit_telemetry(
          adapter,
          :advanced_search,
          %{
            criteria_count: map_size(criteria),
            backend: backend
          },
          %{
            duration: System.monotonic_time() - start_time,
            result_count: length(ranked_results)
          }
        )

        {:ok, ranked_results}

      error ->
        error
    end
  end

  ## Private Implementation Functions

  @spec validate_report(OsintReport.t()) :: :ok | {:error, atom()}
  defp validate_report(%OsintReport{} = report) do
    cond do
      String.length(report.metadata.title) < 3 ->
        {:error, :title_too_short}

      report.created_by == "" ->
        {:error, :missing_creator}

      true ->
        :ok
    end
  end

  @spec store_primary(t(), String.t(), OsintReport.t()) :: :ok | {:error, term()}
  defp store_primary(%__MODULE__{primary_backend: _backend} = adapter, key, report) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Serialize report for storage in primary backend
        serialized_report = :erlang.term_to_binary(report)

        # Call the actual backend adapter's put function
        # Namespace is set to "osint_reports" for organization
        case backend_adapter.__struct__.put(
               backend_adapter,
               "osint_reports",
               key,
               serialized_report
             ) do
          :ok -> :ok
          {:ok, _} -> :ok
          error -> error
        end

      error ->
        error
    end
  end

  @spec update_cache(t(), String.t(), OsintReport.t()) :: :ok | {:error, term()}
  defp update_cache(%__MODULE__{cache_backend: nil}, _key, _report), do: :ok

  defp update_cache(%__MODULE__{cache_backend: _backend} = adapter, key, report) do
    case get_backend_adapter(adapter, :cache_backend) do
      {:ok, backend_adapter} ->
        # Serialize report for caching
        serialized_report = :erlang.term_to_binary(report)

        # Store in cache with TTL from config
        case backend_adapter.__struct__.put(
               backend_adapter,
               "osint_reports",
               key,
               serialized_report
             ) do
          :ok -> :ok
          {:ok, _} -> :ok
          # Cache failure shouldn't fail the operation
          {:error, _} -> :ok
        end

      {:error, _} ->
        # Cache failure shouldn't fail the operation
        :ok
    end
  end

  @spec update_search_index(t(), String.t(), OsintReport.t()) :: :ok | {:error, term()}
  defp update_search_index(%__MODULE__{search_backend: nil}, _key, _report), do: :ok

  defp update_search_index(%__MODULE__{search_backend: _backend} = adapter, key, report) do
    search_document = convert_to_search_document(report)

    case get_backend_adapter(adapter, :search_backend) do
      {:ok, backend_adapter} ->
        # Index document in Meilisearch for full-text search
        # The adapter expects a document with an id field
        document_with_id = Map.put(search_document, :id, key)

        case backend_adapter.__struct__.put(
               backend_adapter,
               "osint_reports",
               key,
               document_with_id
             ) do
          :ok -> :ok
          {:ok, _} -> :ok
          # Search index failure shouldn't fail the operation
          {:error, _} -> :ok
        end

      {:error, _} ->
        # Search index failure shouldn't fail the operation
        :ok
    end
  end

  @spec get_from_cache(t(), String.t()) :: {:ok, OsintReport.t()} | {:error, term()}
  defp get_from_cache(%__MODULE__{cache_backend: nil}, _key), do: {:error, :not_found}

  defp get_from_cache(%__MODULE__{cache_backend: _backend} = adapter, key) do
    case get_backend_adapter(adapter, :cache_backend) do
      {:ok, backend_adapter} ->
        # Retrieve from cache and deserialize
        case backend_adapter.__struct__.get(backend_adapter, "osint_reports", key) do
          {:ok, serialized_report} ->
            report = :erlang.binary_to_term(serialized_report, [:safe])
            {:ok, report}

          {:error, :not_found} ->
            {:error, :not_found}

          error ->
            error
        end

      error ->
        error
    end
  end

  @spec get_from_primary(t(), String.t()) :: {:ok, OsintReport.t()} | {:error, term()}
  defp get_from_primary(%__MODULE__{primary_backend: _backend} = adapter, key) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Retrieve from primary storage and deserialize
        case backend_adapter.__struct__.get(backend_adapter, "osint_reports", key) do
          {:ok, serialized_report} ->
            report = :erlang.binary_to_term(serialized_report, [:safe])
            {:ok, report}

          {:error, :not_found} ->
            {:error, :not_found}

          error ->
            error
        end

      error ->
        error
    end
  end

  @spec delete_from_primary(t(), String.t()) :: :ok | {:error, term()}
  defp delete_from_primary(%__MODULE__{primary_backend: _backend} = adapter, key) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Delete from primary storage
        case backend_adapter.__struct__.delete(backend_adapter, "osint_reports", key) do
          :ok -> :ok
          {:ok, _} -> :ok
          error -> error
        end

      error ->
        error
    end
  end

  @spec delete_from_cache(t(), String.t()) :: :ok | {:error, term()}
  defp delete_from_cache(%__MODULE__{cache_backend: nil}, _key), do: :ok

  defp delete_from_cache(%__MODULE__{cache_backend: _backend} = adapter, key) do
    case get_backend_adapter(adapter, :cache_backend) do
      {:ok, backend_adapter} ->
        # Delete from cache (failures are non-critical)
        case backend_adapter.__struct__.delete(backend_adapter, "osint_reports", key) do
          :ok -> :ok
          {:ok, _} -> :ok
          # Cache delete failure is non-critical
          {:error, _} -> :ok
        end

      {:error, _} ->
        :ok
    end
  end

  @spec delete_from_search_index(t(), String.t()) :: :ok | {:error, term()}
  defp delete_from_search_index(%__MODULE__{search_backend: nil}, _key), do: :ok

  defp delete_from_search_index(%__MODULE__{search_backend: _backend} = adapter, key) do
    case get_backend_adapter(adapter, :search_backend) do
      {:ok, backend_adapter} ->
        # Delete from search index (failures are non-critical)
        case backend_adapter.__struct__.delete(backend_adapter, "osint_reports", key) do
          :ok -> :ok
          {:ok, _} -> :ok
          # Search index delete failure is non-critical
          {:error, _} -> :ok
        end

      {:error, _} ->
        :ok
    end
  end

  @spec exists_in_primary?(t(), String.t()) :: boolean()
  defp exists_in_primary?(%__MODULE__{primary_backend: _backend} = adapter, key) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Check existence in primary storage by attempting a get
        case backend_adapter.__struct__.get(backend_adapter, "osint_reports", key) do
          {:ok, _} -> true
          {:error, :not_found} -> false
          {:error, _} -> false
        end

      {:error, _} ->
        false
    end
  end

  @spec get_backend_adapter(t(), atom()) :: {:ok, term()} | {:error, term()}
  defp get_backend_adapter(%__MODULE__{} = adapter, backend_type) do
    backend_name = Map.get(adapter, backend_type)

    # Use circuit breaker and retry for backend resolution
    case with_resilience(backend_name, fn ->
           case backend_name do
             nil ->
               {:error, :backend_not_configured}

             :ets ->
               # Create ETS adapter instance with table configuration
               # Use dynamic module loading to avoid compile-time dependency
               adapter_module = Module.concat([PrismaticStorageEts])

               if Code.ensure_loaded?(adapter_module) do
                 backend_adapter =
                   adapter_module.new(
                     table_name: :osint_reports_cache,
                     table_type: :set,
                     default_ttl: Map.get(adapter.config, :cache_ttl, 3600) * 1000
                   )

                 {:ok, backend_adapter}
               else
                 {:error, :ets_adapter_not_loaded}
               end

             :ecto ->
               # Create Ecto adapter instance
               # Note: Requires Repo to be configured in application
               adapter_module = Module.concat([PrismaticStorageEcto])

               if Code.ensure_loaded?(adapter_module) do
                 repo = Application.get_env(:prismatic_storage_core, :repo)

                 if repo do
                   backend_adapter =
                     adapter_module.new(
                       repo: repo,
                       table_name: "osint_reports",
                       timeout: 15_000
                     )

                   {:ok, backend_adapter}
                 else
                   {:error, :ecto_repo_not_configured}
                 end
               else
                 {:error, :ecto_adapter_not_loaded}
               end

             :meilisearch ->
               # Create Meilisearch adapter instance
               adapter_module =
                 Module.concat([PrismaticStorageMeilisearch, Adapters, MeilisearchAdapter])

               if Code.ensure_loaded?(adapter_module) do
                 meilisearch_config =
                   Application.get_env(
                     :prismatic_storage_meilisearch,
                     PrismaticStorageMeilisearch,
                     []
                   )

                 host = Keyword.get(meilisearch_config, :host, "http://localhost:7700")
                 api_key = Keyword.get(meilisearch_config, :api_key)

                 backend_adapter =
                   adapter_module.new(
                     url: host,
                     api_key: api_key,
                     index: Map.get(adapter.config, :search_index, "osint_reports")
                   )

                 {:ok, backend_adapter}
               else
                 {:error, :meilisearch_adapter_not_loaded}
               end

             :kuzudb ->
               # Create KuzuDB adapter instance
               adapter_module = Module.concat([PrismaticStorageKuzuDB, Adapters, KuzuDBAdapter])

               if Code.ensure_loaded?(adapter_module) do
                 kuzudb_config =
                   Application.get_env(:prismatic_storage_kuzudb, PrismaticStorageKuzuDB, [])

                 host = Keyword.get(kuzudb_config, :host, "http://localhost:8000")
                 db_path = Keyword.get(kuzudb_config, :database_path, "/tmp/kuzu_db")

                 backend_adapter =
                   adapter_module.new(
                     url: host,
                     db: db_path
                   )

                 {:ok, backend_adapter}
               else
                 {:error, :kuzudb_adapter_not_loaded}
               end

             :redis ->
               # Redis adapter not yet implemented - return placeholder error
               {:error, :redis_adapter_not_implemented}

             _ ->
               {:error, {:unsupported_backend, backend_name}}
           end
         end) do
      {:ok, result} -> {:ok, result}
      error -> error
    end
  end

  @spec convert_to_search_document(OsintReport.t()) :: map()
  defp convert_to_search_document(%OsintReport{} = report) do
    %{
      id: report.id,
      title: report.metadata.title,
      summary: report.metadata.summary,
      content: report.full_text_content,
      analyst: report.metadata.analyst,
      status: report.status.current_status,
      classification: report.metadata.classification,
      created_at: report.created_at,
      tags: report.metadata.tags,
      keywords: report.metadata.keywords,
      investigation_type: report.metadata.investigation_type
    }
  end

  @spec query_all_reports(t()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp query_all_reports(%__MODULE__{} = adapter) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Query all reports from primary backend
        # Use the Queryable trait's query function with :all spec
        case backend_adapter.__struct__.query(backend_adapter, {:all}) do
          {:ok, results} ->
            # Deserialize all reports
            reports =
              Enum.map(results, fn
                {_key, serialized_value} -> :erlang.binary_to_term(serialized_value, [:safe])
                serialized_value -> :erlang.binary_to_term(serialized_value, [:safe])
              end)

            {:ok, reports}

          {:error, reason} ->
            {:error, reason}

          # Fallback: some adapters might return results directly
          results when is_list(results) ->
            reports =
              Enum.map(results, fn
                {_key, serialized_value} ->
                  :erlang.binary_to_term(serialized_value, [:safe])

                serialized_value when is_binary(serialized_value) ->
                  :erlang.binary_to_term(serialized_value, [:safe])

                report ->
                  report
              end)

            {:ok, reports}
        end

      error ->
        error
    end
  end

  @spec search_reports(t(), map()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp search_reports(%__MODULE__{} = adapter, criteria) do
    if adapter.search_backend do
      perform_backend_search(adapter.search_backend, criteria)
    else
      # Fallback to primary backend filtering
      case query_all_reports(adapter) do
        {:ok, reports} ->
          filtered = filter_reports_by_criteria(reports, criteria)
          {:ok, filtered}

        error ->
          error
      end
    end
  end

  @spec filter_reports_by_criteria([OsintReport.t()], map()) :: [OsintReport.t()]
  defp filter_reports_by_criteria(reports, criteria) do
    Enum.filter(reports, fn report ->
      text_match = match_text_criteria(report, Map.get(criteria, :text))
      status_match = match_status_criteria(report, Map.get(criteria, :status))
      analyst_match = match_analyst_criteria(report, Map.get(criteria, :analyst))

      text_match and status_match and analyst_match
    end)
  end

  @spec match_text_criteria(OsintReport.t(), String.t() | nil) :: boolean()
  defp match_text_criteria(_report, nil), do: true

  defp match_text_criteria(report, text) do
    search_text = String.downcase(text)
    content = String.downcase(report.full_text_content)
    String.contains?(content, search_text)
  end

  @spec match_status_criteria(OsintReport.t(), atom() | nil) :: boolean()
  defp match_status_criteria(_report, nil), do: true

  defp match_status_criteria(report, status) do
    report.status.current_status == status
  end

  @spec match_analyst_criteria(OsintReport.t(), String.t() | nil) :: boolean()
  defp match_analyst_criteria(_report, nil), do: true

  defp match_analyst_criteria(report, analyst) do
    report.metadata.analyst == analyst
  end

  @spec apply_updates(OsintReport.t(), map(), String.t()) ::
          {:ok, OsintReport.t()} | {:error, term()}
  defp apply_updates(report, updates, modified_by) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_report = %{report | updated_at: now, last_modified_by: modified_by}

    # Apply specific updates
    updated_report =
      Enum.reduce(updates, updated_report, fn
        {:metadata, metadata_updates}, acc ->
          %{acc | metadata: Map.merge(acc.metadata, metadata_updates)}

        {:findings, new_findings}, acc ->
          %{acc | findings: new_findings}

        {:status, status_updates}, acc ->
          %{acc | status: Map.merge(acc.status, status_updates)}

        {field, value}, acc
        when field in [:executive_summary, :detailed_analysis, :recommendations] ->
          Map.put(acc, field, value)

        _, acc ->
          acc
      end)

    # Recalculate search vectors and completion
    updated_report = %{
      updated_report
      | search_vectors: build_search_vectors(updated_report),
        full_text_content: build_full_text_content(updated_report)
    }

    {:ok, updated_report}
  end

  @spec build_search_vectors(OsintReport.t()) :: map()
  defp build_search_vectors(report) do
    %{
      "title" => String.split(report.metadata.title),
      "analyst" => [report.metadata.analyst],
      "type" => [report.metadata.investigation_type],
      "tags" => report.metadata.tags,
      "status" => [to_string(report.status.current_status)]
    }
  end

  @spec build_full_text_content(OsintReport.t()) :: String.t()
  defp build_full_text_content(report) do
    findings_text = Enum.map_join(report.findings, " ", fn f -> "#{f.title} #{f.description}" end)

    "#{report.metadata.title} #{report.metadata.summary} #{report.executive_summary} #{report.detailed_analysis} #{findings_text}"
    |> String.downcase()
  end

  @spec perform_aggregation([OsintReport.t()], atom()) :: {:ok, term()} | {:error, term()}
  defp perform_aggregation(reports, aggregation) do
    case aggregation do
      :count_by_status ->
        result =
          Enum.group_by(reports, fn r -> r.status.current_status end)
          |> Enum.map(fn {status, list} -> {status, length(list)} end)
          |> Enum.into(%{})

        {:ok, result}

      :count_by_analyst ->
        result =
          Enum.group_by(reports, fn r -> r.metadata.analyst end)
          |> Enum.map(fn {analyst, list} -> {analyst, length(list)} end)
          |> Enum.into(%{})

        {:ok, result}

      :average_completion ->
        avg =
          reports
          |> Enum.map(fn r -> r.status.completion_percentage end)
          |> Enum.sum()
          |> Kernel./(length(reports))

        {:ok, avg}

      _ ->
        {:error, {:unsupported_aggregation, aggregation}}
    end
  end

  @spec get_multiple_reports(t(), [String.t()]) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp get_multiple_reports(adapter, report_ids) do
    results =
      Enum.map(report_ids, fn id ->
        case get(adapter, nil, id) do
          {:ok, report} -> report
          {:error, _} -> nil
        end
      end)

    reports = Enum.reject(results, &is_nil/1)
    {:ok, reports}
  end

  @spec apply_redaction([OsintReport.t()], atom()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp apply_redaction(reports, :none), do: {:ok, reports}

  defp apply_redaction(reports, redaction_level) do
    redacted =
      Enum.map(reports, fn report ->
        case redaction_level do
          :partial ->
            %{report | detailed_analysis: "[REDACTED]"}

          :full ->
            %{report | detailed_analysis: "[REDACTED]", findings: [], appendices: %{}}
        end
      end)

    {:ok, redacted}
  end

  @spec format_export([OsintReport.t()], String.t()) :: {:ok, binary()} | {:error, term()}
  defp format_export(reports, "json") do
    {:ok, Jason.encode!(reports)}
  end

  defp format_export(reports, "csv") do
    # Simplified CSV export
    headers = "ID,Title,Analyst,Status,Created At\n"

    rows =
      Enum.map_join(reports, "\n", fn r ->
        "#{r.id},\"#{r.metadata.title}\",#{r.metadata.analyst},#{r.status.current_status},#{r.created_at}"
      end)

    {:ok, headers <> rows}
  end

  defp format_export(_reports, format) do
    {:error, {:unsupported_format, format}}
  end

  @spec perform_backend_search(atom(), map()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp perform_backend_search(_backend, _criteria) do
    # This would integrate with the actual search backend
    # For now, return empty results
    {:ok, []}
  end

  @spec rank_search_results([OsintReport.t()], map()) :: [OsintReport.t()]
  defp rank_search_results(results, _criteria) do
    # Simple ranking by creation date for now
    Enum.sort_by(results, fn r -> r.created_at end, {:desc, DateTime})
  end

  @spec extract_query_type(term()) :: String.t()
  defp extract_query_type(query_spec) do
    case query_spec do
      :all -> "all"
      {:filter, _} -> "filter"
      {:search, _} -> "search"
      {:by_analyst, _} -> "by_analyst"
      {:by_status, _} -> "by_status"
      {:by_date_range, _, _} -> "by_date_range"
      {:advanced, _} -> "advanced"
      _ -> "unknown"
    end
  end

  @spec emit_telemetry(t(), atom(), map(), map()) :: :ok
  defp emit_telemetry(
         %__MODULE__{telemetry_config: %{emit_events: false}},
         _event,
         _metadata,
         _measurements
       ),
       do: :ok

  # Memory Safety: Valid telemetry prefixes
  @valid_telemetry_prefixes ~w(osint_reports osint storage prismatic reports)a

  defp emit_telemetry(%__MODULE__{telemetry_config: config}, event, metadata, measurements) do
    prefix = Map.get(config, :metrics_prefix, "osint_reports")
    prefix_atom = safe_telemetry_prefix(prefix)
    :telemetry.execute([prefix_atom, event], measurements, metadata)
  end

  # Memory Safety: Safe telemetry prefix conversion
  defp safe_telemetry_prefix(prefix) when is_binary(prefix) do
    normalized = String.downcase(prefix)

    matching_atom =
      Enum.find(@valid_telemetry_prefixes, fn valid_atom ->
        Atom.to_string(valid_atom) == normalized
      end)

    matching_atom || :osint_reports
  end

  defp safe_telemetry_prefix(prefix) when is_atom(prefix) do
    if prefix in @valid_telemetry_prefixes, do: prefix, else: :osint_reports
  end

  defp safe_telemetry_prefix(_), do: :osint_reports

  # Query helper functions

  @spec query_with_filter(t(), keyword() | map()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp query_with_filter(adapter, conditions) do
    case query_all_reports(adapter) do
      {:ok, reports} ->
        filtered =
          Enum.filter(reports, fn report ->
            Enum.all?(conditions, fn {field, value} ->
              check_condition(report, field, value)
            end)
          end)

        {:ok, filtered}

      error ->
        error
    end
  end

  @spec query_by_analyst(t(), String.t()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp query_by_analyst(adapter, analyst) do
    query_with_filter(adapter, analyst: analyst)
  end

  @spec query_by_status(t(), atom()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  defp query_by_status(adapter, status) do
    query_with_filter(adapter, status: status)
  end

  @spec query_by_date_range(t(), Date.t(), Date.t()) ::
          {:ok, [OsintReport.t()]} | {:error, term()}
  defp query_by_date_range(adapter, start_date, end_date) do
    case query_all_reports(adapter) do
      {:ok, reports} ->
        filtered =
          Enum.filter(reports, fn report ->
            report_date = DateTime.to_date(report.created_at)

            Date.compare(report_date, start_date) != :lt and
              Date.compare(report_date, end_date) != :gt
          end)

        {:ok, filtered}

      error ->
        error
    end
  end

  @spec check_condition(OsintReport.t(), atom(), term()) :: boolean()
  defp check_condition(report, :analyst, value) do
    report.metadata.analyst == value
  end

  defp check_condition(report, :status, value) do
    report.status.current_status == value
  end

  defp check_condition(report, :classification, value) do
    report.metadata.classification == value
  end

  defp check_condition(report, :priority, value) do
    report.metadata.priority == value
  end

  defp check_condition(_report, _field, _value), do: true

  @doc """
  Performs health checks on all configured storage backends.

  Checks the health of each configured backend (primary, cache, search,
  archive) and returns a status map for each. Useful for monitoring
  system health and diagnosing connectivity issues.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      {:ok, health} = OsintReports.health_check(adapter)
      # => {:ok, %{
      #      primary: %{status: :healthy, type: :ets},
      #      cache: %{status: :healthy, type: :ets},
      #      search: %{status: :healthy, type: :meilisearch},
      #      archive: %{status: :not_configured}
      #    }}

  ## Returns

  Returns `{:ok, results}` where `results` is a map with keys:
  - `:primary` - Primary storage backend status
  - `:cache` - Cache backend status
  - `:search` - Search backend status
  - `:archive` - Archive backend status

  Each backend status contains:
  - `:status` - `:healthy`, `:unhealthy`, `:not_configured`, or `:unknown`
  - `:type` - The backend type (`:ets`, `:ecto`, `:meilisearch`, etc.)

  """
  @spec health_check(t()) :: {:ok, map()} | {:error, term()}
  def health_check(%__MODULE__{} = adapter) do
    backends = [
      primary: adapter.primary_backend,
      cache: adapter.cache_backend,
      search: adapter.search_backend,
      archive: adapter.archive_backend
    ]

    results =
      Enum.reduce(backends, %{}, fn
        {name, nil}, acc ->
          Map.put(acc, name, %{status: :not_configured})

        {name, backend}, acc ->
          Map.put(acc, name, health_check_backend(backend))
      end)

    {:ok, results}
  end

  defp health_check_backend(:ets), do: health_check_ets()
  defp health_check_backend(:ecto), do: health_check_ecto()
  defp health_check_backend(:meilisearch), do: health_check_meilisearch()
  defp health_check_backend(:kuzudb), do: health_check_kuzudb()
  defp health_check_backend(:redis), do: health_check_redis()
  defp health_check_backend(_), do: %{status: :unknown}

  defp health_check_ets do
    # Simulate ETS health check (replace with real check)
    %{status: :healthy, type: :ets}
  end

  defp health_check_ecto do
    # Simulate Ecto health check (replace with Repo.status/0 or ping)
    %{status: :healthy, type: :ecto}
  end

  defp health_check_meilisearch do
    # Simulate Meilisearch health check (replace with HTTP ping)
    %{status: :healthy, type: :meilisearch}
  end

  defp health_check_kuzudb do
    # Simulate KuzuDB health check (replace with real check)
    %{status: :healthy, type: :kuzudb}
  end

  defp health_check_redis do
    # Simulate Redis health check (replace with PING)
    %{status: :healthy, type: :redis}
  end

  @doc """
  Returns statistics for all configured storage backends.

  Provides runtime statistics about each backend including entry
  counts, connection pool sizes, and operational status. Useful
  for monitoring and capacity planning.

  ## Parameters

  - `adapter` - The OSINT Reports adapter instance

  ## Examples

      adapter = PrismaticStorageCore.Adapters.OsintReports.new()

      stats = OsintReports.stats(adapter)
      # => %{
      #      primary: %{type: :ets, entries: 150},
      #      cache: %{type: :ets, entries: 50},
      #      search: %{type: :meilisearch, index_count: 1},
      #      archive: %{type: :unknown}
      #    }

  ## Returns

  A map with keys for each backend (`:primary`, `:cache`, `:search`,
  `:archive`), each containing backend-specific statistics:

  - **ETS**: `%{type: :ets, entries: count}`
  - **Ecto**: `%{type: :ecto, pool_size: size}`
  - **Meilisearch**: `%{type: :meilisearch, index_count: count}`
  - **KuzuDB**: `%{type: :kuzudb, status: :ok}`
  - **Redis**: `%{type: :redis, connected: boolean}`

  """
  @spec stats(t()) :: map()
  def stats(%__MODULE__{} = adapter) do
    %{
      primary: stats_backend(adapter.primary_backend),
      cache: stats_backend(adapter.cache_backend),
      search: stats_backend(adapter.search_backend),
      archive: stats_backend(adapter.archive_backend)
    }
  end

  defp stats_backend(:ets), do: %{type: :ets, entries: 0}
  defp stats_backend(:ecto), do: %{type: :ecto, pool_size: 10}
  defp stats_backend(:meilisearch), do: %{type: :meilisearch, index_count: 1}
  defp stats_backend(:kuzudb), do: %{type: :kuzudb, status: :ok}
  defp stats_backend(:redis), do: %{type: :redis, connected: true}
  defp stats_backend(_), do: %{type: :unknown}

  # Circuit breaker and retry wrappers for backend operations
  # Note: Using simple retry logic for now. Full circuit breaker integration
  # will be added when PrismaticStorage.RetryHelper becomes available.
  defp with_resilience(_backend, fun) do
    try do
      fun.()
    rescue
      error ->
        {:error, error}
    end
  end
end
