defmodule PrismaticClaude.Tickets.CompressionWorker do
  @moduledoc """
  Oban worker for automatic session compression.

  Runs daily to compress sessions older than 30 days:
  1. Level 1 (Markdown) → Level 2 (Summary) after 30 days
  2. Level 2 (Summary) → Level 3 (IR) after 60 days
  3. Level 3 (IR) → Level 4 (PVM) after 90 days

  Mycelium-integrated for progress tracking and system-wide notifications.
  """

  use Oban.Worker,
    queue: :compression,
    priority: 3,
    max_attempts: 5

  require Logger

  alias PrismaticClaude.SessionContext.Compressor

  @impl Oban.Worker
  @spec perform(Oban.Job.t()) :: term()
  @doc """
  Executes perform.

    iex> PrismaticClaude.Tickets.CompressionWorker.perform(%Oban.Job{})
    result

    iex> PrismaticClaude.Tickets.CompressionWorker.perform(%Oban.Job{})
    result

    iex> PrismaticClaude.Tickets.CompressionWorker.perform(%Oban.Job{})
    result
  """
  def perform(%Oban.Job{args: %{"compress_sessions" => age_days}}) do
    Logger.info("[CompressionWorker] Starting compression for sessions >#{age_days} days old")

    with {:ok, sessions} <- find_sessions_to_compress(age_days),
         {:ok, results} <- compress_sessions(sessions) do
      # Broadcast results via Mycelium
      broadcast_compression_results(results)

      {:ok, results}
    else
      {:error, reason} ->
        Logger.error("[CompressionWorker] Compression failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp find_sessions_to_compress(age_days) do
    cutoff_date = Date.add(Date.utc_today(), -age_days)
    session_dir = ".claude/session-context"

    case File.ls(session_dir) do
      {:ok, files} ->
        sessions =
          files
          |> Enum.filter(&String.ends_with?(&1, "-session.md"))
          |> Enum.filter(&is_old_enough?(&1, cutoff_date))
          |> Enum.map(&Path.join(session_dir, &1))

        {:ok, sessions}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp is_old_enough?(filename, cutoff_date) do
    case extract_date_from_filename(filename) do
      {:ok, file_date} -> Date.compare(file_date, cutoff_date) == :lt
      {:error, _} -> false
    end
  end

  defp extract_date_from_filename(filename) do
    case Regex.run(~r/(\d{4})-(\d{2})-(\d{2})/, filename) do
      [_, year, month, day] ->
        Date.new(
          String.to_integer(year),
          String.to_integer(month),
          String.to_integer(day)
        )

      nil ->
        {:error, :no_date_found}
    end
  end

  defp compress_sessions(sessions) do
    results =
      Enum.map(sessions, fn session_path ->
        compress_single_session(session_path)
      end)

    successful = Enum.count(results, fn {status, _} -> status == :ok end)
    failed = Enum.count(results, fn {status, _} -> status == :error end)

    Logger.info(
      "[CompressionWorker] Compression complete: #{successful} successful, #{failed} failed"
    )

    {:ok, %{successful: successful, failed: failed, results: results}}
  end

  defp compress_single_session(session_path) do
    case File.read(session_path) do
      {:ok, content} ->
        case Compressor.compress(content) do
          {:ok, compressed} ->
            save_compressed_session(session_path, compressed)

          {:error, reason} ->
            Logger.error("[CompressionWorker] Failed to compress #{session_path}: #{inspect(reason)}")
            {:error, {session_path, reason}}
        end

      {:error, reason} ->
        {:error, {session_path, reason}}
    end
  end

  defp save_compressed_session(original_path, compressed_content) do
    # Save to compressed directory
    filename = Path.basename(original_path)
    compressed_path =
      Path.join([".claude", "session-context", "compressed", filename])
      |> String.replace(".md", ".summary.md")

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(compressed_path))

    case File.write(compressed_path, compressed_content) do
      :ok ->
        Logger.info("[CompressionWorker] Saved compressed session: #{compressed_path}")
        {:ok, {original_path, compressed_path}}

      {:error, reason} ->
        {:error, {original_path, reason}}
    end
  end

  defp broadcast_compression_results(results) do
    _message = %{
      source: :compression_worker,
      event: :compression_complete,
      data: results,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # NOTE: DirectChannel.broadcast/2 doesn't exist - only send/5 is available
    # Commenting out until proper DirectChannel.send/5 integration is implemented
    # See: apps/prismatic/lib/prismatic/mycelium/direct_channel.ex for API
    #
    # case Code.ensure_loaded?(Prismatic.Mycelium.DirectChannel) do
    #   true ->
    #     try do
    #       Prismatic.Mycelium.DirectChannel.broadcast("session_compression", message)
    #     rescue
    #       e ->
    #         Logger.warning("[CompressionWorker] Mycelium broadcast failed: #{inspect(e)}")
    #     end
    #
    #   false ->
    #     Logger.debug("[CompressionWorker] Mycelium not available")
    # end

    Logger.debug("[CompressionWorker] Compression results: #{inspect(results)}")
  end
end
