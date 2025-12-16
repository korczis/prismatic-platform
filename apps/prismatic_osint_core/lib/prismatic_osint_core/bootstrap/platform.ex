defmodule PrismaticOsintCore.Bootstrap.Platform do
  @moduledoc """
  Platform detection for OSINT tools bootstrap.

  Detects the current operating system and architecture to determine
  which tool binaries to download.
  """

  alias PrismaticOsintCore.Bootstrap.Types

  @doc """
  Detects the current platform (OS and architecture).

  ## Examples

      iex> {os, arch} = Platform.detect()
      iex> os in [:darwin, :linux, :windows, :unknown]
      true
      iex> arch in [:amd64, :arm64, :x86, :unknown]
      true
  """
  @spec detect() :: Types.platform()
  def detect do
    {detect_os(), detect_arch()}
  end

  @doc """
  Detects the current operating system.
  """
  @spec detect_os() :: Types.os()
  def detect_os do
    case :os.type() do
      {:unix, :darwin} -> :darwin
      {:unix, :linux} -> :linux
      {:win32, _} -> :windows
      _ -> :unknown
    end
  end

  @doc """
  Detects the current CPU architecture.
  """
  @spec detect_arch() :: Types.arch()
  def detect_arch do
    arch_string =
      :erlang.system_info(:system_architecture)
      |> to_string()
      |> String.downcase()

    cond do
      String.contains?(arch_string, "x86_64") -> :amd64
      String.contains?(arch_string, "amd64") -> :amd64
      String.contains?(arch_string, "aarch64") -> :arm64
      String.contains?(arch_string, "arm64") -> :arm64
      String.contains?(arch_string, "i686") -> :x86
      String.contains?(arch_string, "i386") -> :x86
      true -> :unknown
    end
  end

  @doc """
  Returns the OS name as used in GitHub release assets.

  Different projects use different naming conventions:
  - ProjectDiscovery: "macOS", "linux", "windows"
  - Many others: "darwin", "linux", "windows"

  ## Options
  - `:style` - :projectdiscovery | :standard (default)
  """
  @spec os_name(Types.os(), keyword()) :: String.t()
  def os_name(os, opts \\ [])

  def os_name(:darwin, opts) do
    case Keyword.get(opts, :style, :standard) do
      :projectdiscovery -> "macOS"
      :ffuf -> "macOS"
      :gh -> "macOS"
      _ -> "darwin"
    end
  end

  def os_name(:linux, _opts), do: "linux"
  def os_name(:windows, _opts), do: "windows"
  def os_name(:unknown, _opts), do: "unknown"

  @doc """
  Returns the architecture name as used in GitHub release assets.
  """
  @spec arch_name(Types.arch()) :: String.t()
  def arch_name(:amd64), do: "amd64"
  def arch_name(:arm64), do: "arm64"
  def arch_name(:x86), do: "386"
  def arch_name(:unknown), do: "unknown"

  @doc """
  Checks if the platform supports a given tool.
  """
  @spec supports_tool?(Types.platform(), Types.tool_definition()) :: boolean()
  def supports_tool?({os, _arch}, %{platforms: platforms}) when is_list(platforms) do
    os in platforms
  end

  def supports_tool?(_platform, _tool), do: true

  @doc """
  Returns the target triple for Rust-based tools.
  """
  @spec rust_target(Types.platform()) :: String.t() | nil
  def rust_target({:darwin, :amd64}), do: "x86_64-apple-darwin"
  def rust_target({:darwin, :arm64}), do: "aarch64-apple-darwin"
  def rust_target({:linux, :amd64}), do: "x86_64-unknown-linux-musl"
  def rust_target({:linux, :arm64}), do: "aarch64-unknown-linux-musl"
  def rust_target(_), do: nil

  @doc """
  Returns project root directory.
  """
  @spec project_root() :: String.t()
  def project_root do
    # Find the project root by looking for mix.exs in parent directories
    # Starting from the current file location
    find_project_root(Path.expand(__DIR__))
  end

  defp find_project_root(path) do
    umbrella_mix = Path.join(path, "mix.exs")
    apps_dir = Path.join(path, "apps")

    cond do
      # Found umbrella root (has mix.exs and apps directory)
      File.exists?(umbrella_mix) and File.dir?(apps_dir) ->
        path

      # Reached filesystem root
      path == "/" or path == Path.dirname(path) ->
        # Fallback to current directory
        File.cwd!()

      # Keep searching up
      true ->
        find_project_root(Path.dirname(path))
    end
  end

  @doc """
  Returns the bin/external directory path.
  """
  @spec bin_dir() :: String.t()
  def bin_dir do
    Path.join(project_root(), "bin/external")
  end

  @doc """
  Returns the cache directory path.
  """
  @spec cache_dir() :: String.t()
  def cache_dir do
    Path.join(bin_dir(), ".cache")
  end
end
