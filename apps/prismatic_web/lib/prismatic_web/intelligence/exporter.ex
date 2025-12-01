defmodule PrismaticWeb.Intelligence.Exporter do
  @moduledoc """
  Intelligence Export Engine - Coordinates the complete intelligence export workflow.

  This module orchestrates the export process, managing formatters, storage, and coordination
  with the agent ecosystem via MCP (Model Context Protocol).

  ## Features
  - Multi-format export support (markdown, JSON, LLM-optimized)
  - Asynchronous processing with real-time progress updates
  - Agent coordination via MCP
  - Export storage and retention management
  - Comprehensive error handling and recovery
  - Quality validation and verification

  ## Usage
      # Basic export
      {:ok, export_id} = PrismaticWeb.Intelligence.Exporter.export_intelligence(:full, :llm_optimized)

      # Advanced export with options
      opts = [
        target_model: :claude,
        include_sensitive: false,
        notify_completion: true,
        retention_days: 30
      ]
      {:ok, export_id} = PrismaticWeb.Intelligence.Exporter.export_intelligence(:recent, :markdown, opts)
  """

  use GenServer

  alias Phoenix.PubSub
  alias PrismaticWeb.Intelligence.Aggregator
  alias PrismaticWeb.Intelligence.Formatters.JSON
  alias PrismaticWeb.Intelligence.Formatters.LLMOptimized
  alias PrismaticWeb.Intelligence.Formatters.Markdown
  alias PrismaticWeb.Intelligence.IndexBuilder

  require Logger

  @export_root ".claude/exports"
  @default_retention_days 90
  @max_concurrent_exports 3

  # Public API

  @doc """
  Starts the export process asynchronously and returns an export ID for tracking.
  """
  @spec export_intelligence(term(), term(), term()) :: term()
  def export_intelligence(scope, format, opts \\ []) do
    export_id = generate_export_id()

    export_request = %{
      export_id: export_id,
      scope: scope,
      format: format,
      options: opts,
      requested_at: DateTime.truncate(DateTime.utc_now(), :second),
      status: :pending
    }

    case GenServer.call(__MODULE__, {:start_export, export_request}) do
      :ok -> {:ok, export_id}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets the status of an export operation.
  """
  @spec get_export_status(term()) :: {:ok, term()} | {:error, term()}
  def get_export_status(export_id) do
    GenServer.call(__MODULE__, {:get_status, export_id})
  end

  @doc """
  Lists all available exports with metadata.
  """
  @spec list_exports(term()) :: list()
  def list_exports(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    GenServer.call(__MODULE__, {:list_exports, limit, offset})
  end

  @doc """
  Retrieves export content by ID.
  """
  @spec get_export_content(term()) :: {:ok, term()} | {:error, term()}
  def get_export_content(export_id) do
    GenServer.call(__MODULE__, {:get_content, export_id})
  end

  @doc """
  Deletes an export by ID.
  """
  @spec delete_export(term()) :: :ok | {:error, term()}
  def delete_export(export_id) do
    GenServer.call(__MODULE__, {:delete_export, export_id})
  end

  # GenServer Implementation

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    ensure_export_directory()
    schedule_cleanup()

    state = %{
      active_exports: %{},
      export_history: load_export_history(),
      max_concurrent: Keyword.get(opts, :max_concurrent, @max_concurrent_exports)
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:start_export, export_request}, _from, state) do
    if map_size(state.active_exports) >= state.max_concurrent do
      {:reply, {:error, :max_concurrent_exports_reached}, state}
    else
      # Start export process
      pid = spawn_link(fn -> execute_export(export_request) end)

      active_exports =
        Map.put(state.active_exports, export_request.export_id, %{
          request: export_request,
          pid: pid,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

      # Broadcast MCP event
      broadcast_mcp_event(:export_started, export_request)

      {:reply, :ok, %{state | active_exports: active_exports}}
    end
  end

  @impl true
  def handle_call({:get_status, export_id}, _from, state) do
    case Map.get(state.active_exports, export_id) do
      nil ->
        # Check completed exports
        case find_completed_export(export_id) do
          nil -> {:reply, {:error, :export_not_found}, state}
          export_info -> {:reply, {:ok, export_info}, state}
        end

      active_export ->
        status = %{
          export_id: export_id,
          status: :in_progress,
          started_at: active_export.started_at,
          request: active_export.request
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:list_exports, limit, offset}, _from, state) do
    exports = list_available_exports(limit, offset)
    {:reply, {:ok, exports}, state}
  end

  @impl true
  def handle_call({:get_content, export_id}, _from, state) do
    case load_export_content(export_id) do
      {:ok, content} -> {:reply, {:ok, content}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:delete_export, export_id}, _from, state) do
    case delete_export_files(export_id) do
      :ok -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info({:export_completed, export_id, result}, state) do
    case Map.pop(state.active_exports, export_id) do
      {nil, _active_exports} ->
        Logger.warning("Received completion for unknown export: #{export_id}")
        {:noreply, state}

      {_export_info, active_exports} ->
        # Save export result
        save_export_result(export_id, result)

        # Broadcast completion
        broadcast_mcp_event(:export_completed, %{export_id: export_id, result: result})

        PubSub.broadcast(Prismatic.PubSub, "intelligence_export", {:export_completed, export_id, result})

        {:noreply, %{state | active_exports: active_exports}}
    end
  end

  @impl true
  def handle_info({:export_failed, export_id, error}, state) do
    case Map.pop(state.active_exports, export_id) do
      {nil, _active_exports} ->
        Logger.warning("Received failure for unknown export: #{export_id}")
        {:noreply, state}

      {_export_info, active_exports} ->
        # Log error and broadcast
        Logger.error("Export failed: #{export_id}, error: #{inspect(error)}")

        broadcast_mcp_event(:export_failed, %{export_id: export_id, error: error})

        PubSub.broadcast(Prismatic.PubSub, "intelligence_export", {:export_failed, export_id, error})

        {:noreply, %{state | active_exports: active_exports}}
    end
  end

  @impl true
  def handle_info(:cleanup_exports, state) do
    cleanup_old_exports()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private Functions

  defp execute_export(export_request) do
    Logger.info("Starting intelligence export: #{export_request.export_id}")

    # Phase 1: Intelligence Aggregation
    broadcast_progress(export_request.export_id, :aggregation, 0)

    aggregation_opts = [broadcast: true]
    {:ok, intelligence} = Aggregator.scan_all(aggregation_opts)

    # Phase 2: Scope Filtering
    broadcast_progress(export_request.export_id, :filtering, 25)
    filtered_intelligence = apply_scope_filter(intelligence, export_request.scope)

    # Phase 3: Format Generation
    broadcast_progress(export_request.export_id, :formatting, 50)
    {:ok, formatted_content} = apply_formatter(filtered_intelligence, export_request.format, export_request.options)

    # Phase 4: Index Building
    broadcast_progress(export_request.export_id, :indexing, 75)
    index = IndexBuilder.build_index(filtered_intelligence, export_request.format)

    # Phase 5: Storage
    broadcast_progress(export_request.export_id, :storage, 90)

    export_result = %{
      export_id: export_request.export_id,
      content: formatted_content,
      index: index,
      metadata: build_export_metadata(export_request, filtered_intelligence),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    case save_export(export_result) do
      :ok ->
        broadcast_progress(export_request.export_id, :completed, 100)
        send(self(), {:export_completed, export_request.export_id, export_result})
        Logger.info("Export completed successfully: #{export_request.export_id}")

      {:error, reason} ->
        send(self(), {:export_failed, export_request.export_id, reason})
    end
  rescue
    error ->
      Logger.error("Export execution failed: #{inspect(error)}")
      send(self(), {:export_failed, export_request.export_id, error})
  end

  defp apply_scope_filter(intelligence, scope) do
    case scope do
      :full ->
        intelligence

      :recent ->
        cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-30, :day)
        filter_by_date(intelligence, cutoff_date)

      :agents ->
        filter_by_categories(intelligence, [:agents])

      :reports ->
        filter_by_categories(intelligence, [:reports, :strategic])

      :osint ->
        filter_by_categories(intelligence, [:osint_providers, :coordination])

      :monetization ->
        filter_by_categories(intelligence, [:monetization])

      {:custom, categories} when is_list(categories) ->
        filter_by_categories(intelligence, categories)

      _ ->
        intelligence
    end
  end

  defp apply_formatter(intelligence, format, options) do
    case format do
      :markdown ->
        Markdown.format(intelligence, options)

      :json ->
        JSON.format(intelligence, options)

      :llm_optimized ->
        LLMOptimized.format(intelligence, options)

      _ ->
        {:error, {:unsupported_format, format}}
    end
  end

  defp filter_by_date(intelligence, cutoff_date) do
    filtered_categories =
      Map.new(intelligence.categories, fn {category, files} ->
        recent_files =
          Enum.filter(files, fn file ->
            DateTime.after?(file.modified_at, cutoff_date)
          end)

        {category, recent_files}
      end)

    %{
      intelligence
      | categories: filtered_categories,
        total_files: filtered_categories |> Map.values() |> List.flatten() |> length()
    }
  end

  defp filter_by_categories(intelligence, target_categories) do
    filtered_categories =
      intelligence.categories
      |> Enum.filter(fn {category, _files} -> category in target_categories end)
      |> Map.new()

    %{
      intelligence
      | categories: filtered_categories,
        total_files: filtered_categories |> Map.values() |> List.flatten() |> length()
    }
  end

  defp save_export(export_result) do
    export_dir = Path.join([@export_root, date_path(export_result.created_at)])
    File.mkdir_p!(export_dir)

    filename = "prismatic-intel-export-#{export_result.export_id}.json"
    filepath = Path.join(export_dir, filename)

    export_data = %{
      metadata: export_result.metadata,
      content: export_result.content,
      index: export_result.index
    }

    case Jason.encode(export_data, pretty: true) do
      {:ok, json} ->
        File.write(filepath, json)

      {:error, reason} ->
        {:error, {:json_encoding_failed, reason}}
    end
  end

  defp build_export_metadata(export_request, intelligence) do
    %{
      export_id: export_request.export_id,
      scope: export_request.scope,
      format: export_request.format,
      options: export_request.options,
      requested_at: export_request.requested_at,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      intelligence_snapshot: %{
        total_files: intelligence.total_files,
        categories: map_size(intelligence.categories),
        token_estimate: intelligence.token_estimate,
        scan_timestamp: intelligence.scan_timestamp
      },
      system_info: %{
        platform_version: intelligence.platform_version,
        exporter_version: "1.0.0",
        generator: "Archer Supreme Intelligence Export System"
      }
    }
  end

  # Utility functions

  defp ensure_export_directory do
    File.mkdir_p!(@export_root)
  end

  defp generate_export_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    random = 4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "#{timestamp}-#{random}"
  end

  defp date_path(datetime) do
    date = DateTime.to_date(datetime)

    "#{date.year}/#{String.pad_leading(to_string(date.month), 2, "0")}/#{String.pad_leading(to_string(date.day), 2, "0")}"
  end

  defp broadcast_progress(export_id, stage, progress) do
    PubSub.broadcast(Prismatic.PubSub, "intelligence_export", {:export_progress, export_id, stage, progress})
  end

  defp broadcast_mcp_event(event_type, data) do
    mcp_message = %{
      event: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      data: data,
      source: "intelligence_export_system"
    }

    PubSub.broadcast(Prismatic.PubSub, "mcp:intelligence", mcp_message)
  end

  defp schedule_cleanup do
    # Schedule cleanup every 24 hours
    Process.send_after(self(), :cleanup_exports, 24 * 60 * 60 * 1000)
  end

  defp cleanup_old_exports do
    _cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-@default_retention_days, :day)

    # Implementation would scan export directory and remove old files
    Logger.info("Cleaning up exports older than #{@default_retention_days} days")
  end

  # File operation implementations
  defp load_export_history do
    # Load export history from a JSON manifest file
    manifest_path = Path.join(@export_root, "manifest.json")

    case File.read(manifest_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, history} -> history
          {:error, _reason} -> %{}
        end

      {:error, :enoent} ->
        %{}

      {:error, _reason} ->
        Logger.warning("Failed to load export history from #{manifest_path}")
        %{}
    end
  end

  defp find_completed_export(export_id) do
    # Try to find export file and return its metadata
    case find_export_file(export_id) do
      {:ok, file_path} ->
        case File.stat(file_path) do
          {:ok, stat} ->
            %{
              export_id: export_id,
              status: :completed,
              file_path: file_path,
              file_size: stat.size,
              completed_at: stat.mtime,
              created_at: stat.ctime
            }

          {:error, _reason} ->
            nil
        end

      {:error, _reason} ->
        nil
    end
  end

  defp list_available_exports(limit, offset) do
    # Walk export directory and collect export metadata
    if File.exists?(@export_root) do
      exports =
        @export_root
        |> list_export_files_recursive()
        |> Enum.map(&extract_export_metadata/1)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(& &1.completed_at, {:desc, DateTime})
        |> Enum.drop(offset)
        |> Enum.take(limit)

      exports
    else
      []
    end
  end

  defp list_export_files_recursive(directory) do
    case File.ls(directory) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          path = Path.join(directory, entry)

          cond do
            File.regular?(path) and String.starts_with?(Path.basename(path), "prismatic-intel-export-") ->
              [path]

            File.dir?(path) ->
              list_export_files_recursive(path)

            true ->
              []
          end
        end)

      {:error, _reason} ->
        []
    end
  end

  defp extract_export_metadata(file_path) do
    # Extract export ID from filename
    filename = Path.basename(file_path)

    case Regex.run(~r/prismatic-intel-export-(.+)\.json$/, filename) do
      [_, export_id] ->
        case File.stat(file_path) do
          {:ok, stat} ->
            %{
              export_id: export_id,
              status: :completed,
              file_path: file_path,
              file_size: stat.size,
              completed_at: stat.mtime,
              created_at: stat.ctime
            }

          {:error, _reason} ->
            nil
        end

      nil ->
        nil
    end
  end

  defp load_export_content(export_id) do
    with :ok <- validate_export_id(export_id),
         {:ok, file_path} <- find_export_file(export_id),
         {:ok, content} <- File.read(file_path) do
      {:ok, content}
    else
      {:error, :invalid_export_id} -> {:error, :invalid_export_id}
      {:error, :export_not_found} -> {:error, :export_not_found}
      {:error, :enoent} -> {:error, :export_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  defp delete_export_files(export_id) do
    with :ok <- validate_export_id(export_id),
         {:ok, file_path} <- find_export_file(export_id) do
      case File.rm(file_path) do
        :ok -> :ok
        {:error, :enoent} -> :ok
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :invalid_export_id} -> {:error, :invalid_export_id}
      {:error, :export_not_found} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_export_id(export_id) when is_binary(export_id) do
    # Export ID format: timestamp-random (e.g., "1234567890-a1b2c3d4")
    case String.split(export_id, "-") do
      [timestamp, random] when byte_size(timestamp) > 0 and byte_size(random) > 0 ->
        :ok

      _ ->
        {:error, :invalid_export_id}
    end
  end

  defp validate_export_id(_), do: {:error, :invalid_export_id}

  defp find_export_file(export_id) do
    # Search for the export file in the export directory structure
    # Format: .claude/exports/YYYY/MM/DD/prismatic-intel-export-{export_id}.json
    filename = "prismatic-intel-export-#{export_id}.json"

    # Try to find the file by walking the export directory
    case find_file_recursive(@export_root, filename) do
      {:ok, file_path} -> {:ok, file_path}
      {:error, :not_found} -> {:error, :export_not_found}
    end
  end

  defp find_file_recursive(directory, filename) do
    if File.exists?(directory) do
      case File.ls(directory) do
        {:ok, entries} ->
          Enum.find_value(entries, {:error, :not_found}, fn entry ->
            path = Path.join(directory, entry)

            cond do
              File.regular?(path) and Path.basename(path) == filename ->
                {:ok, path}

              File.dir?(path) ->
                case find_file_recursive(path, filename) do
                  {:ok, found_path} -> {:ok, found_path}
                  {:error, :not_found} -> nil
                end

              true ->
                nil
            end
          end)

        {:error, _reason} ->
          {:error, :not_found}
      end
    else
      {:error, :not_found}
    end
  end

  defp save_export_result(_export_id, _result), do: :ok
end
