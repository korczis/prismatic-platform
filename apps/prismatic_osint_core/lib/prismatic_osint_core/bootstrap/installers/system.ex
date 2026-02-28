defmodule PrismaticOsintCore.Bootstrap.Installers.System do
  @moduledoc """
  Installer for system-level tools.

  Handles tools that are expected to be installed via system package managers
  or are typically pre-installed on Unix systems.
  """

  @behaviour PrismaticOsintCore.Bootstrap.InstallerBehaviour

  alias PrismaticOsintCore.Bootstrap.{Downloader, Platform}
  require Logger

  @system_tools %{
    "nmap" => %{
      darwin: "brew install nmap",
      linux: "apt install nmap"
    },
    "exiftool" => %{
      darwin: "brew install exiftool",
      linux: "apt install libimage-exiftool-perl"
    },
    "pdftotext" => %{
      darwin: "brew install poppler",
      linux: "apt install poppler-utils"
    },
    "whois" => %{
      darwin: "Usually pre-installed on macOS",
      linux: "apt install whois"
    },
    "dig" => %{
      darwin: "Usually pre-installed (part of bind-tools)",
      linux: "apt install dnsutils"
    }
  }

  @impl true
  def install_method, do: :system

  @impl true
  def validate(_tool, _platform), do: :ok

  @impl true
  def check_installed(%{binary_name: binary_name}) do
    case System.find_executable(binary_name) do
      nil -> :not_installed
      path when is_binary(path) -> {:ok, "system"}
    end
  end

  @impl true
  def install(tool, platform) do
    start_time = System.monotonic_time(:millisecond)
    %{name: name, binary_name: binary_name} = tool
    {os, _arch} = platform

    case check_installed(tool) do
      {:ok, _version} ->
        path = System.find_executable(binary_name)
        result(name, :skipped, "system", path, "Found in system PATH", start_time)

      :not_installed ->
        # Create stub and mark as manual
        create_stub(tool, os)
        hint = install_hint(tool)
        result(name, :manual_required, nil, nil, hint, start_time)
    end
  end

  @impl true
  def install_hint(%{name: name}) do
    case Map.get(@system_tools, name) do
      nil ->
        "Please install #{name} using your system package manager"

      hints ->
        {os, _} = Platform.detect()
        Map.get(hints, os, "Please install #{name} using your system package manager")
    end
  end

  defp create_stub(tool, _os) do
    %{name: name, binary_name: binary_name} = tool
    bin_dir = Platform.bin_dir()
    File.mkdir_p!(bin_dir)
    stub_path = Path.join(bin_dir, binary_name)
    hint = install_hint(tool)

    stub_content = """
    #!/bin/sh
    # Stub for #{name} - system tool not available
    # This stub emits a structured signal for the Prismatic OSINT engine

    cat << 'SIGNAL'
    {
      "type": "tool_unavailable",
      "tool": "#{name}",
      "install_type": "system",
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
