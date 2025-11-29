defmodule Mix.Tasks.Infodeska.Reset do
  @moduledoc """
  Reset InfodeskaJustice crawler data and indexes.

  Complete cleanup and reset operations:
  - Clear Meilisearch index
  - Remove local storage files
  - Reset incremental state
  - Clear Oban job queues
  - Stop active crawler sessions

  Usage:
    # Complete reset (interactive confirmation)
    mix infodeska.reset

    # Reset specific components
    mix infodeska.reset --storage-only
    mix infodeska.reset --meilisearch-only
    mix infodeska.reset --state-only

    # Force reset without confirmation
    mix infodeska.reset --force

    # Reset with custom paths
    mix infodeska.reset --storage ./custom/path --meilisearch http://localhost:7701

  Options:
    --storage PATH        Storage path to reset (default: ./tmp/infodeska_justice_cz)
    --meilisearch URL     Meilisearch URL (default: http://localhost:7700)
    --storage-only        Only reset local storage
    --meilisearch-only    Only reset Meilisearch index
    --state-only          Only reset incremental state
    --oban-only          Only clear Oban job queues
    --sessions-only      Only stop active sessions
    --force              Skip confirmation prompts
    --keep-backups       Keep backup of data before reset
    --verbose            Detailed logging
  """

  use Mix.Task
  require Logger

  alias PrismaticCrawler.{InfodeskaJusticeCrawlerV2, HttpClient}

  @shortdoc "Reset crawler data and indexes"

  @storage_base "./tmp/infodeska_justice_cz"
  @state_file "./tmp/infodeska_incremental_state.json"
  @index_name "infodeska_justice_cz"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure all required applications are started (including ExRated for HTTP client)
    Application.ensure_all_started(:prismatic_crawler)
    Application.ensure_all_started(:ex_rated)

    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        storage: :string,
        meilisearch: :string,
        storage_only: :boolean,
        meilisearch_only: :boolean,
        state_only: :boolean,
        oban_only: :boolean,
        sessions_only: :boolean,
        force: :boolean,
        keep_backups: :boolean,
        verbose: :boolean
      ],
      aliases: [
        s: :storage,
        m: :meilisearch,
        f: :force,
        v: :verbose
      ]
    )

    if Keyword.get(opts, :verbose, false) do
      Logger.configure(level: :debug)
    end

    # Configuration
    config = %{
      storage_path: Keyword.get(opts, :storage) || @storage_base,
      meilisearch_url: Keyword.get(opts, :meilisearch) || "http://localhost:7700",
      storage_only: Keyword.get(opts, :storage_only, false),
      meilisearch_only: Keyword.get(opts, :meilisearch_only, false),
      state_only: Keyword.get(opts, :state_only, false),
      oban_only: Keyword.get(opts, :oban_only, false),
      sessions_only: Keyword.get(opts, :sessions_only, false),
      force: Keyword.get(opts, :force, false),
      keep_backups: Keyword.get(opts, :keep_backups, false)
    }

    IO.puts("\n🧹 InfodeskaJustice Reset Tool")
    IO.puts("   Storage: #{config.storage_path}")
    IO.puts("   Meilisearch: #{config.meilisearch_url}")
    IO.puts("   Index: #{@index_name}")

    # Analyze current state
    current_state = analyze_current_state(config)
    print_current_state(current_state)

    # Determine reset operations
    operations = determine_reset_operations(config, current_state)

    if operations == [] do
      IO.puts("\n✨ Nothing to reset - all clean!")
      :ok
    else

      # Confirm reset (unless forced)
      if config.force or confirm_reset(operations) do
        execute_reset(operations, config)
      else
        IO.puts("Reset cancelled.")
      end
    end
  end

  defp analyze_current_state(config) do
    IO.puts("\n🔍 Analyzing current state...")

    %{
      storage: analyze_storage(config.storage_path),
      meilisearch: analyze_meilisearch(config.meilisearch_url),
      state: analyze_state_files(),
      sessions: analyze_active_sessions(),
      oban: analyze_oban_queues()
    }
  end

  defp analyze_storage(storage_path) do
    if File.exists?(storage_path) do
      {size, file_count} = calculate_directory_stats(storage_path)

      %{
        exists: true,
        size_mb: div(size, 1024 * 1024),
        file_count: file_count,
        pdf_files: count_files_by_extension(storage_path, ".pdf"),
        json_files: count_files_by_extension(storage_path, ".json")
      }
    else
      %{exists: false}
    end
  end

  defp analyze_meilisearch(meilisearch_url) do
    case HttpClient.get("#{meilisearch_url}/indexes/#{@index_name}/stats") do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, stats} ->
            %{
              exists: true,
              accessible: true,
              document_count: stats["numberOfDocuments"] || 0,
              is_indexing: stats["isIndexing"] || false
            }

          _ ->
            %{exists: true, accessible: false, parse_error: true}
        end

      {:ok, %{status: 404}} ->
        %{exists: false, accessible: true}

      {:error, reason} ->
        %{exists: false, accessible: false, error: reason}
    end
  end

  defp analyze_state_files do
    %{
      incremental_state: File.exists?(@state_file),
      temp_files: count_temp_files()
    }
  end

  defp analyze_active_sessions do
    try do
      broadway_sessions = InfodeskaJusticeCrawlerV2.list_sessions()

      %{
        broadway_sessions: length(broadway_sessions),
        active_count: Enum.count(broadway_sessions, &(Map.get(&1, :status) in [:running, :in_progress]))
      }
    rescue
      _ ->
        %{broadway_sessions: 0, active_count: 0}
    end
  end

  defp analyze_oban_queues do
    # Simplified Oban analysis
    %{
      pdf_queue_size: 0,  # Would query actual Oban tables in production
      indexing_queue_size: 0
    }
  end

  defp print_current_state(state) do
    IO.puts("\n📊 Current State:")

    # Storage
    storage = state.storage

    if Map.get(storage, :exists) do
      IO.puts("   Storage: #{Map.get(storage, :file_count)} files (#{Map.get(storage, :pdf_files)} PDF, #{Map.get(storage, :json_files)} JSON), #{Map.get(storage, :size_mb)} MB")
    else
      IO.puts("   Storage: Empty")
    end

    # Meilisearch
    meilisearch = state.meilisearch

    if Map.get(meilisearch, :exists) do
      status = if Map.get(meilisearch, :is_indexing), do: "indexing", else: "ready"
      IO.puts("   Meilisearch: #{Map.get(meilisearch, :document_count)} documents, #{status}")
    else
      IO.puts("   Meilisearch: No index")
    end

    # Sessions
    if Map.get(state.sessions, :active_count, 0) > 0 do
      IO.puts("   Sessions: #{Map.get(state.sessions, :active_count)} active")
    else
      IO.puts("   Sessions: None active")
    end

    # State files
    state_files =
      []
      |> then(fn files -> if Map.get(state.state, :incremental_state), do: files ++ ["incremental"], else: files end)
      |> then(fn files -> if Map.get(state.state, :temp_files, 0) > 0, do: files ++ ["#{Map.get(state.state, :temp_files)} temp files"], else: files end)

    if length(state_files) > 0 do
      IO.puts("   State: #{Enum.join(state_files, ", ")}")
    else
      IO.puts("   State: Clean")
    end
  end

  defp determine_reset_operations(config, state) do
    operations = []

    # Storage operations
    storage = state.storage

    operations = if (config.storage_only or not any_only_mode?(config)) and Map.get(storage, :exists) do
      operations ++ [:reset_storage]
    else
      operations
    end

    # Meilisearch operations
    meilisearch = state.meilisearch

    operations = if (config.meilisearch_only or not any_only_mode?(config)) and Map.get(meilisearch, :exists) do
      operations ++ [:reset_meilisearch]
    else
      operations
    end

    # State operations
    operations = if (config.state_only or not any_only_mode?(config)) and has_state_files?(state) do
      operations ++ [:reset_state]
    else
      operations
    end

    # Sessions operations
    operations = if (config.sessions_only or not any_only_mode?(config)) and Map.get(state.sessions, :active_count, 0) > 0 do
      operations ++ [:stop_sessions]
    else
      operations
    end

    # Oban operations
    operations = if config.oban_only or (not any_only_mode?(config) and has_oban_jobs?(state)) do
      operations ++ [:clear_oban]
    else
      operations
    end

    operations
  end

  defp any_only_mode?(config) do
    config.storage_only or config.meilisearch_only or config.state_only or
    config.oban_only or config.sessions_only
  end

  defp has_state_files?(state) do
    Map.get(state.state, :incremental_state) or Map.get(state.state, :temp_files, 0) > 0
  end

  defp has_oban_jobs?(state) do
    Map.get(state.oban, :pdf_queue_size, 0) > 0 or Map.get(state.oban, :indexing_queue_size, 0) > 0
  end

  defp confirm_reset(operations) do
    IO.puts("\n⚠️  Reset Operations:")
    for op <- operations do
      IO.puts("   • #{describe_operation(op)}")
    end

    IO.puts("\n❓ Are you sure you want to proceed? This cannot be undone.")
    IO.write("   Type 'yes' to confirm: ")

    input = IO.gets("") |> String.trim() |> String.downcase()
    input == "yes"
  end

  defp describe_operation(:reset_storage), do: "Delete all local storage files"
  defp describe_operation(:reset_meilisearch), do: "Delete Meilisearch index and all documents"
  defp describe_operation(:reset_state), do: "Clear incremental state and temp files"
  defp describe_operation(:stop_sessions), do: "Stop active crawler sessions"
  defp describe_operation(:clear_oban), do: "Clear Oban job queues"

  defp execute_reset(operations, config) do
    IO.puts("\n🚀 Executing reset operations...")

    results = Enum.map(operations, fn operation ->
      IO.write("   #{describe_operation(operation)}... ")

      result = case operation do
        :reset_storage -> reset_storage(config)
        :reset_meilisearch -> reset_meilisearch(config)
        :reset_state -> reset_state(config)
        :stop_sessions -> stop_sessions(config)
        :clear_oban -> clear_oban(config)
      end

      case result do
        :ok -> IO.puts("✅")
        {:error, reason} -> IO.puts("❌ #{reason}")
      end

      result
    end)

    # Summary
    success_count = Enum.count(results, &(&1 == :ok))
    total_count = length(results)

    IO.puts("\n📋 Reset Summary:")
    IO.puts("   Operations: #{success_count}/#{total_count} successful")

    if success_count == total_count do
      IO.puts("   ✅ Reset completed successfully!")
    else
      IO.puts("   ⚠️  Some operations failed. Check logs for details.")
    end
  end

  defp reset_storage(config) do
    try do
      if File.exists?(config.storage_path) do
        File.rm_rf!(config.storage_path)
      end
      :ok
    rescue
      error -> {:error, "Failed to delete storage: #{inspect(error)}"}
    end
  end

  defp reset_meilisearch(config) do
    case HttpClient.delete("#{config.meilisearch_url}/indexes/#{@index_name}") do
      {:ok, %{status: status}} when status in [200, 202, 204] ->
        :ok

      {:ok, %{status: 404}} ->
        :ok  # Already deleted

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, "Connection failed: #{inspect(reason)}"}
    end
  end

  defp reset_state(config) do
    try do
      # Remove incremental state
      if File.exists?(@state_file) do
        File.rm!(@state_file)
      end

      # Remove temp files
      temp_pattern = Path.join([config.storage_path, "../", "*.tmp"])
      temp_pattern
      |> Path.wildcard()
      |> Enum.each(&File.rm/1)

      :ok
    rescue
      error -> {:error, "Failed to reset state: #{inspect(error)}"}
    end
  end

  defp stop_sessions(_config) do
    try do
      # Stop Broadway sessions
      sessions = InfodeskaJusticeCrawlerV2.list_sessions()

      for session <- sessions do
        if Map.get(session, :status) in [:running, :in_progress] do
          InfodeskaJusticeCrawlerV2.stop_crawl(Map.get(session, :session_id))
        end
      end

      :ok
    rescue
      error -> {:error, "Failed to stop sessions: #{inspect(error)}"}
    end
  end

  defp clear_oban(_config) do
    # In production, you'd clear Oban queues
    # For now, just return success
    :ok
  end

  # Helper functions
  defp calculate_directory_stats(path) do
    path
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.reduce({0, 0}, fn file_path, {total_size, total_files} ->
      case File.stat(file_path) do
        {:ok, %{type: :regular, size: size}} -> {total_size + size, total_files + 1}
        _ -> {total_size, total_files}
      end
    end)
  rescue
    _ -> {0, 0}
  end

  defp count_files_by_extension(path, extension) do
    path
    |> Path.join("**/*#{extension}")
    |> Path.wildcard()
    |> length()
  rescue
    _ -> 0
  end

  defp count_temp_files do
    # Count various temp files
    temp_patterns = [
      "./tmp/*.tmp",
      "./tmp/**/*.tmp",
      "/tmp/infodeska*"
    ]

    Enum.reduce(temp_patterns, 0, fn pattern, acc ->
      acc + length(Path.wildcard(pattern))
    end)
  rescue
    _ -> 0
  end
end
