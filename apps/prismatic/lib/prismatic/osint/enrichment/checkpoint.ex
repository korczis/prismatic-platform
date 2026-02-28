defmodule Prismatic.OSINT.Enrichment.Checkpoint do
  @moduledoc """
  Manages checkpoint/resume functionality for the enrichment process.

  Saves progress after each batch to enable recovery from interruptions.
  """

  require Logger

  @type checkpoint :: %{
          started_at: DateTime.t(),
          last_update: DateTime.t(),
          total_files: non_neg_integer(),
          processed: non_neg_integer(),
          enriched: non_neg_integer(),
          failed: non_neg_integer(),
          skipped: non_neg_integer(),
          processed_files: [String.t()],
          failed_files: [%{file: String.t(), error: String.t(), attempts: pos_integer()}],
          current_batch: non_neg_integer(),
          config: map(),
          metrics: map()
        }

  @default_checkpoint_file "priv/enrichment/checkpoint.json"

  @doc """
  Saves the current state to a checkpoint file.

  ## Examples

      iex> state = %{processed: 150, enriched: 145, failed: 5, ...}
      iex> Checkpoint.save(state)
      :ok
  """
  @spec save(checkpoint(), String.t() | nil) :: :ok | {:error, term()}
  def save(state, checkpoint_file \\ nil) do
    file_path = checkpoint_file || get_checkpoint_path()

    checkpoint_data = %{
      started_at: state.started_at || DateTime.utc_now() |> DateTime.truncate(:second),
      last_update: DateTime.utc_now() |> DateTime.truncate(:second),
      total_files: state.total_files || 0,
      processed: state.processed || 0,
      enriched: state.enriched || 0,
      failed: state.failed || 0,
      skipped: state.skipped || 0,
      processed_files: state.processed_files || [],
      failed_files: state.failed_files || [],
      current_batch: state.current_batch || 0,
      config: state.config || %{},
      metrics: state.metrics || %{}
    }

    # Ensure directory exists
    file_path |> Path.dirname() |> File.mkdir_p!()

    case Jason.encode(checkpoint_data, pretty: true) do
      {:ok, json} ->
        case File.write(file_path, json) do
          :ok ->
            Logger.info(
              "Checkpoint saved: #{state.processed}/#{state.total_files} files processed"
            )

            :ok

          {:error, reason} ->
            Logger.error("Failed to save checkpoint: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("Failed to encode checkpoint: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Loads the most recent checkpoint from file.

  ## Examples

      iex> Checkpoint.load()
      {:ok, %{processed: 150, enriched: 145, ...}}
  """
  @spec load(String.t() | nil) :: {:ok, checkpoint()} | {:error, term()}
  def load(checkpoint_file \\ nil) do
    file_path = checkpoint_file || get_checkpoint_path()

    if File.exists?(file_path) do
      case File.read(file_path) do
        {:ok, content} ->
          case Jason.decode(content, keys: :atoms) do
            {:ok, data} ->
              checkpoint = %{
                started_at: parse_datetime(data.started_at),
                last_update: parse_datetime(data.last_update),
                total_files: data.total_files,
                processed: data.processed,
                enriched: data.enriched,
                failed: data.failed,
                skipped: data.skipped || 0,
                processed_files: data.processed_files,
                failed_files: data.failed_files,
                current_batch: data.current_batch,
                config: data.config,
                metrics: data.metrics || %{}
              }

              Logger.info(
                "Checkpoint loaded: #{checkpoint.processed}/#{checkpoint.total_files} files processed"
              )

              {:ok, checkpoint}

            {:error, reason} ->
              Logger.error("Failed to decode checkpoint: #{inspect(reason)}")
              {:error, {:decode_error, reason}}
          end

        {:error, reason} ->
          {:error, {:read_error, reason}}
      end
    else
      {:error, :not_found}
    end
  end

  @doc """
  Checks if a checkpoint file exists.
  """
  @spec exists?(String.t() | nil) :: boolean()
  def exists?(checkpoint_file \\ nil) do
    file_path = checkpoint_file || get_checkpoint_path()
    File.exists?(file_path)
  end

  @doc """
  Deletes the checkpoint file.

  Useful for starting fresh enrichment.
  """
  @spec delete(String.t() | nil) :: :ok | {:error, term()}
  def delete(checkpoint_file \\ nil) do
    file_path = checkpoint_file || get_checkpoint_path()

    if File.exists?(file_path) do
      case File.rm(file_path) do
        :ok ->
          Logger.info("Checkpoint deleted: #{file_path}")
          :ok

        {:error, reason} ->
          {:error, reason}
      end
    else
      :ok
    end
  end

  @doc """
  Creates a backup of the current checkpoint.
  """
  @spec backup(String.t() | nil) :: {:ok, String.t()} | {:error, term()}
  def backup(checkpoint_file \\ nil) do
    file_path = checkpoint_file || get_checkpoint_path()

    if File.exists?(file_path) do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
      backup_path = "#{file_path}.#{timestamp}.backup"

      case File.copy(file_path, backup_path) do
        {:ok, _bytes} ->
          Logger.info("Checkpoint backed up to: #{backup_path}")
          {:ok, backup_path}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :checkpoint_not_found}
    end
  end

  @doc """
  Merges new state into existing checkpoint.

  Useful for incremental updates.
  """
  @spec merge(checkpoint(), map()) :: checkpoint()
  def merge(checkpoint, updates) do
    Map.merge(checkpoint, updates, fn
      _k, _v1, v2 when is_list(v2) -> v2
      _k, v1, v2 when is_map(v1) and is_map(v2) -> Map.merge(v1, v2)
      _k, _v1, v2 -> v2
    end)
  end

  @doc """
  Gets checkpoint statistics summary.
  """
  @spec get_stats(checkpoint()) :: map()
  def get_stats(checkpoint) do
    elapsed_time = DateTime.diff(checkpoint.last_update, checkpoint.started_at, :second)

    progress_percent =
      if checkpoint.total_files > 0,
        do: checkpoint.processed / checkpoint.total_files * 100,
        else: 0

    success_rate =
      if checkpoint.processed > 0, do: checkpoint.enriched / checkpoint.processed * 100, else: 0

    %{
      elapsed_time_seconds: elapsed_time,
      elapsed_time_human: format_duration(elapsed_time),
      progress_percent: Float.round(progress_percent, 2),
      success_rate: Float.round(success_rate, 2),
      files_per_minute:
        if(elapsed_time > 0,
          do: Float.round(checkpoint.processed / (elapsed_time / 60), 2),
          else: 0
        ),
      estimated_remaining_seconds: estimate_remaining_time(checkpoint, elapsed_time),
      total_tokens: get_in(checkpoint, [:metrics, :total_tokens]) || 0,
      estimated_cost: get_in(checkpoint, [:metrics, :estimated_cost]) || 0.0
    }
  end

  # Private Functions

  defp get_checkpoint_path do
    Application.get_env(:prismatic, :enrichment_checkpoint_file, @default_checkpoint_file)
  end

  defp parse_datetime(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp parse_datetime(datetime) when is_binary(datetime) do
    case DateTime.from_iso8601(datetime) do
      {:ok, dt, _offset} -> dt
      {:error, _} -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp parse_datetime(%DateTime{} = dt), do: dt

  defp format_duration(seconds) when seconds < 60, do: "#{seconds}s"

  defp format_duration(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}m #{secs}s"
  end

  defp format_duration(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp estimate_remaining_time(checkpoint, elapsed_time) do
    if checkpoint.processed > 0 and elapsed_time > 0 do
      avg_time_per_file = elapsed_time / checkpoint.processed
      remaining_files = checkpoint.total_files - checkpoint.processed
      round(remaining_files * avg_time_per_file)
    else
      0
    end
  end
end
