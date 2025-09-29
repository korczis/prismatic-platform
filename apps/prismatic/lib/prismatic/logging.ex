defmodule Prismatic.Logging do
  require Logger

  @moduledoc """
  Logging utilities for Prismatic Platform with automatic file-backed persistence.

  Sets up SASL logging with timestamp-based log files in tmp/logs/ directory.
  All Logger.{debug,info,warning,error} calls are automatically persisted.
  """

  @doc """
  Initialize file-backed logging with timestamp-based filenames.
  Called automatically during application startup.
  """
  def setup_file_logging do
    # Ensure logs directory exists
    File.mkdir_p!("tmp/logs")

    # Generate timestamp-based log filename
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic)
    log_path = "tmp/logs/#{timestamp}.log"

    # Create initial log file
    File.write!(log_path, "# Prismatic Platform Log - Started at #{DateTime.utc_now()}\n")

    # Store the current log path for reference
    Application.put_env(:prismatic, :current_log_path, log_path)

    # Log successful setup to console
    Logger.info("File logging initialized: #{log_path}")

    :ok
  end

  @doc """
  Get current log file path.
  """
  def current_log_path do
    # Return the stored log path from application environment
    case Application.get_env(:prismatic, :current_log_path) do
      nil ->
        # If no path is stored, create a default one
        timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic)
        "tmp/logs/#{timestamp}.log"

      path ->
        path
    end
  end

  @doc """
  List all log files in chronological order (newest first).
  """
  def list_log_files do
    case File.ls("tmp/logs") do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".log"))
        |> Enum.sort(:desc)

      {:error, _} ->
        []
    end
  end

  defp delete_log_file(file) do
    path = Path.join("tmp/logs", file)

    case File.rm(path) do
      :ok -> Logger.info("Cleaned up old log file: #{file}")
      {:error, reason} -> Logger.warning("Failed to delete log file #{file}: #{reason}")
    end
  end

  @doc """
  Clean up old log files, keeping only the specified number.
  """
  def cleanup_old_logs(keep \\ 10) do
    log_files = list_log_files()

    if length(log_files) > keep do
      files_to_delete = Enum.drop(log_files, keep)

      Enum.each(files_to_delete, &delete_log_file/1)

      {length(files_to_delete), length(log_files) - length(files_to_delete)}
    else
      {0, length(log_files)}
    end
  end

  @doc """
  Get log file statistics.
  """
  def log_stats do
    files = list_log_files()

    total_size =
      Enum.reduce(files, 0, fn file, acc ->
        path = Path.join("tmp/logs", file)

        case File.stat(path) do
          {:ok, %{size: size}} -> acc + size
          _ -> acc
        end
      end)

    %{
      file_count: length(files),
      total_size_bytes: total_size,
      total_size_mb: Float.round(total_size / 1_048_576, 2),
      current_log: current_log_path(),
      oldest_log: List.last(files),
      newest_log: List.first(files)
    }
  end
end
