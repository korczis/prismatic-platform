defmodule PrismaticOsintCore.Bootstrap.Engine do
  @moduledoc """
  Main bootstrap engine for OSINT tools.

  Orchestrates the installation of all OSINT tools using the appropriate
  installers. Provides summary reports and handles errors gracefully.

  ## Usage

      # Install all tools
      {:ok, summary} = Engine.bootstrap()

      # Install specific category
      {:ok, summary} = Engine.bootstrap(category: :infrastructure)

      # Install specific tools
      {:ok, summary} = Engine.bootstrap(tools: ["httpx", "nuclei"])

      # Dry run (check what would be installed)
      {:ok, summary} = Engine.bootstrap(dry_run: true)
  """

  alias PrismaticOsintCore.Bootstrap.{
    Catalog,
    Installers,
    Platform,
    Types
  }

  require Logger

  @doc """
  Runs the bootstrap process.

  ## Options
  - `:category` - Only install tools from this category
  - `:tools` - Only install these specific tools (list of names)
  - `:dry_run` - If true, only check what would be installed
  - `:parallel` - If true, install tools in parallel (default: false)
  - `:verbose` - If true, log detailed progress

  ## Returns
  - `{:ok, summary}` with installation summary
  - `{:error, reason}` if bootstrap fails completely
  """
  @spec bootstrap(keyword()) :: {:ok, Types.bootstrap_summary()} | {:error, term()}
  def bootstrap(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting OSINT tools bootstrap")

    # Setup directories
    bin_dir = Platform.bin_dir()
    cache_dir = Platform.cache_dir()
    File.mkdir_p!(bin_dir)
    File.mkdir_p!(cache_dir)

    # Get platform
    platform = Platform.detect()
    {os, arch} = platform
    Logger.info("Platform detected: #{os}/#{arch}")

    # Get tools to install
    tools = get_tools_to_install(opts)
    Logger.info("Tools to install: #{length(tools)}")

    # Run installation
    results =
      if Keyword.get(opts, :dry_run, false) do
        dry_run(tools, platform)
      else
        if Keyword.get(opts, :parallel, false) do
          install_parallel(tools, platform, opts)
        else
          install_sequential(tools, platform, opts)
        end
      end

    # Build summary
    summary = build_summary(results, start_time)

    Logger.info(
      "Bootstrap complete: #{summary.installed} installed, #{summary.skipped} skipped, #{summary.failed} failed, #{summary.manual_required} manual"
    )

    {:ok, summary}
  end

  @doc """
  Checks the status of all tools without installing.
  """
  @spec status() :: {:ok, [Types.install_result()]}
  def status do
    results =
      Catalog.all()
      |> Enum.map(fn tool ->
        installer = get_installer(tool)
        status = check_tool_status(tool, installer)

        %{
          tool: Map.get(tool, :name, nil),
          status: status,
          version: Map.get(tool, :version, nil),
          path: get_tool_path(tool),
          message: status_message(status),
          duration_ms: 0
        }
      end)

    {:ok, results}
  end

  @doc """
  Cleans up the cache directory.
  """
  @spec clean_cache() :: :ok
  def clean_cache do
    cache_dir = Platform.cache_dir()

    if File.exists?(cache_dir) do
      File.rm_rf!(cache_dir)
      Logger.info("Cache cleaned: #{cache_dir}")
    end

    :ok
  end

  @doc """
  Removes all installed tools.
  """
  @spec uninstall_all() :: :ok
  def uninstall_all do
    bin_dir = Platform.bin_dir()

    if File.exists?(bin_dir) do
      File.rm_rf!(bin_dir)
      Logger.info("All tools removed: #{bin_dir}")
    end

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_tools_to_install(opts) do
    cond do
      Keyword.has_key?(opts, :tools) ->
        tool_names = Keyword.get(opts, :tools)
        Enum.filter(Catalog.all(), fn tool -> Map.get(tool, :name, nil) in tool_names end)

      Keyword.has_key?(opts, :category) ->
        Catalog.by_category(Keyword.get(opts, :category))

      true ->
        Catalog.all()
    end
  end

  defp install_sequential(tools, platform, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Enum.map(tools, fn tool ->
      if verbose do
        Logger.info("Installing #{Map.get(tool, :name, nil)}...")
      end

      installer = get_installer(tool)
      installer.install(tool, platform)
    end)
  end

  defp install_parallel(tools, platform, _opts) do
    tools
    |> Task.async_stream(
      fn tool ->
        installer = get_installer(tool)
        installer.install(tool, platform)
      end,
      max_concurrency: 4,
      timeout: 120_000
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, reason} ->
        %{tool: "unknown", status: :failed, message: "Task failed: #{inspect(reason)}"}
    end)
  end

  defp dry_run(tools, _platform) do
    Enum.map(tools, fn tool ->
      installer = get_installer(tool)

      case installer.check_installed(tool) do
        {:ok, version} ->
          %{
            tool: Map.get(tool, :name, nil),
            status: :skipped,
            version: version,
            path: get_tool_path(tool),
            message: "Would skip (already installed)",
            duration_ms: 0
          }

        :not_installed ->
          %{
            tool: Map.get(tool, :name, nil),
            status: :pending,
            version: Map.get(tool, :version, nil),
            path: nil,
            message: "Would install",
            duration_ms: 0
          }
      end
    end)
  end

  defp get_installer(tool) do
    case Map.get(tool, :install_method, nil) do
      method when method in [:github_release, :github_release_zip, :github_release_binary] ->
        Installers.GithubRelease

      :pip_install ->
        Installers.Pip

      :system ->
        Installers.System

      _other ->
        Installers.System
    end
  end

  defp check_tool_status(tool, installer) do
    case installer.check_installed(tool) do
      {:ok, _version} ->
        :installed

      :not_installed ->
        if Map.get(tool, :install_method, nil) in [:pip_install, :system, :manual] do
          :manual_required
        else
          :unavailable
        end
    end
  end

  defp get_tool_path(tool) do
    path = Path.join(Platform.bin_dir(), Map.get(tool, :binary_name, nil))

    if File.exists?(path),
      do: path,
      else: System.find_executable(Map.get(tool, :binary_name, nil))
  end

  defp status_message(status) do
    case status do
      :installed -> "Installed"
      :skipped -> "Already installed"
      :failed -> "Installation failed"
      :manual_required -> "Manual installation required"
      :unavailable -> "Not installed"
      :pending -> "Pending installation"
      other -> "Unknown status: #{other}"
    end
  end

  defp build_summary(results, start_time) do
    duration = System.monotonic_time(:millisecond) - start_time

    counts =
      results
      |> Enum.group_by(fn result -> Map.get(result, :status, nil) end)
      |> Map.new(fn {status, items} -> {status, length(items)} end)

    %{
      installed: Map.get(counts, :installed, 0),
      skipped: Map.get(counts, :skipped, 0),
      failed: Map.get(counts, :failed, 0),
      manual_required: Map.get(counts, :manual_required, 0),
      total_duration_ms: duration,
      results: results
    }
  end
end
