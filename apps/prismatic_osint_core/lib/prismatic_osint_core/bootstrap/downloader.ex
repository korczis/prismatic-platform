defmodule PrismaticOsintCore.Bootstrap.Downloader do
  @moduledoc """
  HTTP downloader for OSINT tool binaries.

  Handles downloading files from GitHub releases and other sources
  with proper error handling, progress tracking, and retries.
  """

  require Logger

  @default_timeout 60_000
  @max_retries 3
  @retry_delay 1_000

  @doc """
  Downloads a file from a URL to a local path.

  ## Options
  - `:timeout` - Request timeout in milliseconds (default: 60000)
  - `:retries` - Number of retry attempts (default: 3)

  ## Returns
  - `{:ok, path}` on success
  - `{:error, reason}` on failure
  """
  @spec download(String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def download(url, output_path, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    retries = Keyword.get(opts, :retries, @max_retries)

    # Ensure parent directory exists
    output_path
    |> Path.dirname()
    |> File.mkdir_p!()

    do_download(url, output_path, timeout, retries)
  end

  defp do_download(url, output_path, timeout, retries_left) do
    Logger.debug("Downloading: #{url}")

    # Use curl or wget via System.cmd for reliability
    case download_with_curl(url, output_path, timeout) do
      {:ok, _} ->
        {:ok, output_path}

      {:error, reason} when retries_left > 0 ->
        Logger.warning("Download failed, retrying in #{@retry_delay}ms: #{inspect(reason)}")

        receive do
        after
          @retry_delay -> :ok
        end

        do_download(url, output_path, timeout, retries_left - 1)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp download_with_curl(url, output_path, timeout) do
    timeout_seconds = div(timeout, 1000)

    args = [
      "-fsSL",
      "--connect-timeout",
      "#{timeout_seconds}",
      "--max-time",
      "#{timeout_seconds * 2}",
      "-o",
      output_path,
      url
    ]

    case System.cmd("curl", args, stderr_to_stdout: true) do
      {_, 0} ->
        if File.exists?(output_path) do
          {:ok, output_path}
        else
          {:error, :file_not_created}
        end

      {output, exit_code} ->
        # Clean up partial download
        File.rm(output_path)
        {:error, {:curl_failed, exit_code, output}}
    end
  end

  @doc """
  Extracts an archive to a directory.

  Supports:
  - `.zip` files
  - `.tar.gz` files
  - `.tgz` files

  ## Returns
  - `{:ok, extract_dir}` on success
  - `{:error, reason}` on failure
  """
  @spec extract(String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def extract(archive_path, extract_dir) do
    File.mkdir_p!(extract_dir)

    cond do
      String.ends_with?(archive_path, ".zip") ->
        extract_zip(archive_path, extract_dir)

      String.ends_with?(archive_path, ".tar.gz") or String.ends_with?(archive_path, ".tgz") ->
        extract_tar_gz(archive_path, extract_dir)

      true ->
        {:error, :unsupported_archive_format}
    end
  end

  defp extract_zip(archive_path, extract_dir) do
    args = ["-o", "-q", archive_path, "-d", extract_dir]

    case System.cmd("unzip", args, stderr_to_stdout: true) do
      {_, 0} -> {:ok, extract_dir}
      {output, code} -> {:error, {:unzip_failed, code, output}}
    end
  end

  defp extract_tar_gz(archive_path, extract_dir) do
    args = ["-xzf", archive_path, "-C", extract_dir]

    case System.cmd("tar", args, stderr_to_stdout: true) do
      {_, 0} -> {:ok, extract_dir}
      {output, code} -> {:error, {:tar_failed, code, output}}
    end
  end

  @doc """
  Makes a file executable.
  """
  @spec make_executable(String.t()) :: :ok | {:error, term()}
  def make_executable(path) do
    case System.cmd("chmod", ["+x", path], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, code} -> {:error, {:chmod_failed, code, output}}
    end
  end

  @doc """
  Moves a file to a new location.
  """
  @spec move(String.t(), String.t()) :: :ok | {:error, term()}
  def move(source, dest) do
    case File.rename(source, dest) do
      :ok -> :ok
      {:error, :exdev} -> copy_and_delete(source, dest)
      {:error, reason} -> {:error, reason}
    end
  end

  defp copy_and_delete(source, dest) do
    with {:ok, _} <- File.copy(source, dest),
         :ok <- File.rm(source) do
      :ok
    end
  end

  @doc """
  Cleans up temporary files and directories.
  """
  @spec cleanup(String.t()) :: :ok
  def cleanup(path) do
    if File.exists?(path) do
      if File.dir?(path) do
        File.rm_rf!(path)
      else
        File.rm!(path)
      end
    end

    :ok
  end
end
