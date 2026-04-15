defmodule PrismaticOsintCore.Bootstrap.Installers.GithubRelease do
  @moduledoc """
  Installer for tools distributed via GitHub releases.

  Handles downloading, extracting, and installing binaries from GitHub releases.
  Supports multiple archive formats and naming conventions.
  """

  @behaviour PrismaticOsintCore.Bootstrap.InstallerBehaviour

  alias PrismaticOsintCore.Bootstrap.{Downloader, Platform, Types}
  require Logger

  @impl true
  @spec install_method() :: Types.install_method()
  def install_method, do: :github_release

  @impl true
  @spec validate(Types.tool_definition(), Types.platform()) ::
          :ok | {:error, String.t()}
  def validate(tool, platform) do
    cond do
      not Platform.supports_tool?(platform, tool) ->
        {:error, "Tool not supported on this platform"}

      not Map.has_key?(tool, :repo) ->
        {:error, "Tool definition missing :repo field"}

      true ->
        :ok
    end
  end

  @impl true
  @spec check_installed(Types.tool_definition()) ::
          {:ok, String.t()} | :not_installed
  def check_installed(%{binary_name: binary_name, version: expected_version} = tool) do
    bin_path = Path.join(Platform.bin_dir(), binary_name)

    if File.exists?(bin_path) and is_executable?(bin_path) do
      case get_version(tool, bin_path) do
        {:ok, version} when version == expected_version -> {:ok, version}
        {:ok, _other} -> :not_installed
        :error -> :not_installed
      end
    else
      :not_installed
    end
  end

  @impl true
  @spec install(Types.tool_definition(), Types.platform()) :: Types.install_result()
  def install(tool, platform) do
    start_time = System.monotonic_time(:millisecond)
    %{name: name, version: version, binary_name: binary_name} = tool

    case validate(tool, platform) do
      {:error, reason} ->
        result(name, :failed, version, nil, reason, start_time)

      :ok ->
        case check_installed(tool) do
          {:ok, version} ->
            result(
              name,
              :skipped,
              version,
              Path.join(Platform.bin_dir(), binary_name),
              "Already installed",
              start_time
            )

          :not_installed ->
            do_install(tool, platform, start_time)
        end
    end
  end

  defp do_install(tool, platform, start_time) do
    %{name: name, version: version, binary_name: binary_name, repo: repo} = tool
    {os, arch} = platform

    archive_type = Map.get(tool, :archive_type, :zip)
    style = get_naming_style(repo)

    os_name = Platform.os_name(os, style: style)
    arch_name = Platform.arch_name(arch)

    # Build download URL
    url = build_download_url(tool, version, os_name, arch_name)
    Logger.info("Installing #{name} #{version} from #{url}")

    cache_dir = Platform.cache_dir()
    File.mkdir_p!(cache_dir)

    archive_ext = if archive_type == :zip, do: ".zip", else: ".tar.gz"
    archive_path = Path.join(cache_dir, "#{name}_#{version}#{archive_ext}")
    extract_dir = Path.join(cache_dir, "#{name}_extract")

    with {:ok, _} <- Downloader.download(url, archive_path),
         {:ok, _} <- Downloader.extract(archive_path, extract_dir),
         {:ok, binary_path} <- find_binary(tool, extract_dir),
         dest_path = Path.join(Platform.bin_dir(), binary_name),
         :ok <- Downloader.move(binary_path, dest_path),
         :ok <- Downloader.make_executable(dest_path) do
      # Cleanup
      Downloader.cleanup(archive_path)
      Downloader.cleanup(extract_dir)

      Logger.info("Successfully installed #{name} #{version}")
      result(name, :installed, version, dest_path, "Installed successfully", start_time)
    else
      {:error, reason} ->
        Logger.warning("Failed to install #{name}: #{inspect(reason)}")
        Downloader.cleanup(archive_path)
        Downloader.cleanup(extract_dir)
        create_stub(tool)
        result(name, :failed, version, nil, "Installation failed: #{inspect(reason)}", start_time)
    end
  end

  defp get_naming_style(repo) do
    cond do
      String.starts_with?(repo, "projectdiscovery/") -> :projectdiscovery
      repo == "ffuf/ffuf" -> :ffuf
      repo == "cli/cli" -> :gh
      true -> :standard
    end
  end

  defp build_download_url(tool, version, os_name, arch_name) do
    %{repo: repo} = tool
    archive_type = Map.get(tool, :archive_type, :zip)

    # Check for custom asset pattern
    case Map.get(tool, :asset_pattern) do
      nil ->
        # Use standard pattern
        ext = if archive_type == :zip, do: "zip", else: "tar.gz"
        base_name = Map.get(tool, :name)

        "https://github.com/#{repo}/releases/download/v#{version}/#{base_name}_#{version}_#{os_name}_#{arch_name}.#{ext}"

      pattern ->
        # Interpolate pattern
        pattern
        |> String.replace("{version}", version)
        |> String.replace("{os}", os_name)
        |> String.replace("{arch}", arch_name)
        |> then(&"https://github.com/#{repo}/releases/download/v#{version}/#{&1}")
    end
  end

  defp find_binary(tool, extract_dir) do
    binary_name = Map.get(tool, :binary_name)
    binary_path_in_archive = Map.get(tool, :binary_path_in_archive)

    # Search for binary in various locations (priority order)
    search_paths = [
      # Direct in extract dir
      Path.join(extract_dir, binary_name),
      # In bin subdirectory
      Path.join([extract_dir, "bin", binary_name]),
      # Custom path
      binary_path_in_archive && Path.join(extract_dir, binary_path_in_archive)
    ]

    # Check priority paths first
    priority_result =
      search_paths
      |> Enum.reject(&is_nil/1)
      |> Enum.find(&File.exists?/1)

    case priority_result do
      nil ->
        # Fallback: recursive search using File.ls! (O(n) but no Path.wildcard)
        case find_binary_recursive(extract_dir, binary_name) do
          nil -> {:error, :binary_not_found}
          path -> {:ok, path}
        end

      path ->
        {:ok, path}
    end
  end

  # Recursive binary search using File.ls! instead of Path.wildcard
  # More efficient for small extracted archives with controlled depth
  defp find_binary_recursive(dir, binary_name, max_depth \\ 3)

  defp find_binary_recursive(_dir, _binary_name, 0), do: nil

  defp find_binary_recursive(dir, binary_name, max_depth) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.find_value(entries, fn entry ->
          full_path = Path.join(dir, entry)

          cond do
            entry == binary_name and File.regular?(full_path) ->
              full_path

            File.dir?(full_path) ->
              find_binary_recursive(full_path, binary_name, max_depth - 1)

            true ->
              nil
          end
        end)

      {:error, _} ->
        nil
    end
  end

  defp get_version(tool, bin_path) do
    version_cmd = Map.get(tool, :version_cmd, ["-version"])
    version_regex = Map.get(tool, :version_regex, ~r/v?(\d+\.\d+\.\d+)/)

    args = if is_list(version_cmd), do: version_cmd, else: [version_cmd]

    case System.cmd(bin_path, args, stderr_to_stdout: true) do
      {output, 0} ->
        case Regex.run(version_regex, output, capture: :all_but_first) do
          [version | _] -> {:ok, version}
          _ -> :error
        end

      {output, _} ->
        # Some tools print version on stderr or with non-zero exit
        case Regex.run(version_regex, output, capture: :all_but_first) do
          [version | _] -> {:ok, version}
          _ -> :error
        end
    end
  rescue
    _ in [ErlangError, File.Error, ArgumentError, Regex.CompileError, RuntimeError] -> :error
  end

  defp is_executable?(path) do
    case File.stat(path) do
      {:ok, %{access: access}} when access in [:read_write, :read] ->
        case System.cmd("test", ["-x", path], stderr_to_stdout: true) do
          {_, 0} -> true
          _ -> false
        end

      _ ->
        false
    end
  end

  defp create_stub(tool) do
    %{name: name, binary_name: binary_name, version: version} = tool
    bin_dir = Platform.bin_dir()
    File.mkdir_p!(bin_dir)
    stub_path = Path.join(bin_dir, binary_name)
    hint = Map.get(tool, :hint) || "Run bootstrap again"

    stub_content = """
    #!/bin/sh
    # Stub for #{name} - tool not available
    # This stub emits a structured signal for the Prismatic OSINT engine

    cat << 'SIGNAL'
    {
      "type": "tool_unavailable",
      "tool": "#{name}",
      "required_version": "#{version}",
      "hint": "#{hint}",
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    }
    SIGNAL

    exit 127
    """

    File.write!(stub_path, stub_content)
    Downloader.make_executable(stub_path)
  end

  defp result(tool_name, status, version, path, message, start_time) do
    duration = System.monotonic_time(:millisecond) - start_time

    %{
      tool: tool_name,
      status: status,
      version: version,
      path: path,
      message: message,
      duration_ms: duration
    }
  end
end
