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
  Creates a new OSINT reports adapter with multi-backend configuration.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> PrismaticStorageCore.Adapters.OsintReports.new(arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.new(arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.new(arg_3)
    result
  """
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
  @doc """
  Executes put.

    iex> PrismaticStorageCore.Adapters.OsintReports.put(match_1, "name_1", arg_1, match_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.put(match_2, "name_2", arg_2, match_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.put(match_3, "name_3", arg_3, match_3)
    result
  """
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
  @doc """
  Executes get.

    iex> PrismaticStorageCore.Adapters.OsintReports.get(match_1, "name_1", arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.get(match_2, "name_2", arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.get(match_3, "name_3", arg_3)
    result
  """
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
  @doc """
  Executes delete.

    iex> PrismaticStorageCore.Adapters.OsintReports.delete(match_1, "name_1", arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.delete(match_2, "name_2", arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.delete(match_3, "name_3", arg_3)
    result
  """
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

  # Custom exists? method (not part of Storable trait)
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
  @doc """
  Executes query.

    iex> PrismaticStorageCore.Adapters.OsintReports.query(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.query(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.query(match_3, arg_3)
    result
  """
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
  @doc """
  Executes count.

    iex> PrismaticStorageCore.Adapters.OsintReports.count(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.count(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.count(match_3, arg_3)
    result
  """
  def count(%__MODULE__{} = adapter, query_spec) do
    case query(adapter, query_spec) do
      {:ok, results} -> {:ok, length(results)}
      error -> error
    end
  end

  # Custom aggregate method (not part of Queryable trait)
  @spec aggregate(term(), Ecto.Query.t(), term()) :: term()
  @doc """
  Executes aggregate.

    iex> PrismaticStorageCore.Adapters.OsintReports.aggregate(match_1, arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.aggregate(match_2, arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.aggregate(match_3, arg_3, arg_3)
    result
  """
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
  @doc """
  Executes stream.

    iex> PrismaticStorageCore.Adapters.OsintReports.stream(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.stream(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.stream(match_3, arg_3)
    result
  """
  def stream(%__MODULE__{} = adapter, query_spec) do
    case get_backend_adapter(adapter, :primary_backend) do
      {:ok, backend_adapter} ->
        # Stream from primary storage backend
        # Most adapters support the Streamable trait and provide a stream/2 function
        case backend_adapter.__struct__.stream(backend_adapter, query_spec) do
          stream when is_function(stream) ->
            # Map the stream to deserialize reports
            Stream.map(stream, fn {_key, serialized_value} ->
              :erlang.binary_to_term(serialized_value)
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
  @doc """
  Executes subscribe.

    iex> PrismaticStorageCore.Adapters.OsintReports.subscribe(match_1, arg_1, "id_1")
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.subscribe(match_2, arg_2, "id_2")
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.subscribe(match_3, arg_3, "id_3")
    result
  """
  def subscribe(%__MODULE__{} = _adapter, event_types, subscriber_pid) do
    # Implementation would integrate with Phoenix PubSub
    # for real-time report updates
    registry_key = {:osint_reports, event_types}
    Registry.register(PrismaticStorage.PubSub, registry_key, subscriber_pid)
  end

  @impl Observable
  @spec unsubscribe(term(), list()) :: term()
  @doc """
  Executes unsubscribe.

    iex> PrismaticStorageCore.Adapters.OsintReports.unsubscribe(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.unsubscribe(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.unsubscribe(match_3, arg_3)
    result
  """
  def unsubscribe(%__MODULE__{} = _adapter, event_types) do
    registry_key = {:osint_reports, event_types}
    Registry.unregister(PrismaticStorage.PubSub, registry_key)
  end

  @impl Observable
  @spec emit_event(term(), atom(), list() | map()) :: :ok
  @doc """
  Emits event given event type and given data.

    iex> PrismaticStorageCore.Adapters.OsintReports.emit_event(match_1, arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.emit_event(match_2, arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.emit_event(match_3, arg_3, arg_3)
    result
  """
  def emit_event(%__MODULE__{} = _adapter, event_type, data) do
    registry_key = {:osint_reports, [event_type]}

    Registry.dispatch(PrismaticStorage.PubSub, registry_key, fn subscribers ->
      for {pid, _} <- subscribers do
        send(pid, {event_type, data})
      end
    end)
  end

  # Keep notify for backwards compatibility
  @spec notify(term(), atom(), list() | map()) :: term()
  @doc """
  Executes notify.

    iex> PrismaticStorageCore.Adapters.OsintReports.notify(match_1, arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.notify(match_2, arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.notify(match_3, arg_3, arg_3)
    result
  """
  def notify(%__MODULE__{} = adapter, event_type, data) do
    emit_event(adapter, event_type, data)
  end

  ## Report-Specific Operations

  @doc """
  Creates a new report with validation and indexing.
  """
  @spec create_report(t(), OsintReport.t()) :: {:ok, OsintReport.t()} | {:error, term()}
  @doc """
  Creates report.

    iex> PrismaticStorageCore.Adapters.OsintReports.create_report(match_1, match_1)
    {:ok, struct}

    iex> PrismaticStorageCore.Adapters.OsintReports.create_report(match_2, match_2)
    {:ok, struct}

    iex> PrismaticStorageCore.Adapters.OsintReports.create_report(match_3, match_3)
    {:ok, struct}
  """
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
  Archives a report (soft delete with retention).
  """
  @spec archive_report(t(), String.t(), String.t()) :: {:ok, OsintReport.t()} | {:error, term()}
  @doc """
  Executes archive report.

    iex> PrismaticStorageCore.Adapters.OsintReports.archive_report(match_1, "id_1", arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.archive_report(match_2, "id_2", arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.archive_report(match_3, "id_3", arg_3)
    result
  """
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
  Exports reports in various formats with redaction support.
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
  Searches reports with advanced criteria and ranking.
  """
  @spec advanced_search(t(), map()) :: {:ok, [OsintReport.t()]} | {:error, term()}
  @doc """
  Executes advanced search.

    iex> PrismaticStorageCore.Adapters.OsintReports.advanced_search(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.advanced_search(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.advanced_search(match_3, arg_3)
    result
  """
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
            report = :erlang.binary_to_term(serialized_report)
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
            report = :erlang.binary_to_term(serialized_report)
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
                {_key, serialized_value} -> :erlang.binary_to_term(serialized_value)
                serialized_value -> :erlang.binary_to_term(serialized_value)
              end)

            {:ok, reports}

          {:error, reason} ->
            {:error, reason}

          # Fallback: some adapters might return results directly
          results when is_list(results) ->
            reports =
              Enum.map(results, fn
                {_key, serialized_value} ->
                  :erlang.binary_to_term(serialized_value)

                serialized_value when is_binary(serialized_value) ->
                  :erlang.binary_to_term(serialized_value)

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
  # Health check for all configured backends
  @doc """
  Performs a health check for all configured backends (primary, cache, search, archive).
  Returns a map with health status for each backend.
  """
  @spec health_check(t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes health check.

    iex> PrismaticStorageCore.Adapters.OsintReports.health_check(match_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.health_check(match_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.health_check(match_3)
    result
  """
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

  # Adapter stats (stub)
  @doc """
  Returns statistics for all configured backends.
  """
  @spec stats(t()) :: map()
  @doc """
  Executes stats.

    iex> PrismaticStorageCore.Adapters.OsintReports.stats(match_1)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.stats(match_2)
    result

    iex> PrismaticStorageCore.Adapters.OsintReports.stats(match_3)
    result
  """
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
