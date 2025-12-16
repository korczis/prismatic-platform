defmodule PrismaticOsintCore.Bootstrap.Installers.Pip do
  @moduledoc """
  Installer for Python-based tools via pip.

  Handles tools that are installed via pip (Python package manager).
  """

  @behaviour PrismaticOsintCore.Bootstrap.InstallerBehaviour

  alias PrismaticOsintCore.Bootstrap.{Downloader, Platform}
  require Logger

  @pip_packages %{
    "theHarvester" => "theHarvester",
    "sherlock" => "sherlock-project",
    "maigret" => "maigret",
    "holehe" => "holehe",
    "spiderfoot" => "spiderfoot",
    "recon-ng" => "recon-ng"
  }

  @impl true
  def install_method, do: :pip_install

  @impl true
  def validate(_tool, _platform) do
    # Check if pip/pip3 is available
    cond do
      System.find_executable("pip3") -> :ok
      System.find_executable("pip") -> :ok
      true -> {:error, "pip/pip3 not found. Please install Python first."}
    end
  end

  @impl true
  def check_installed(%{binary_name: binary_name}) do
    # Check if command exists in PATH (installed by pip)
    case System.find_executable(binary_name) do
      nil -> :not_installed
      _path -> {:ok, "pip"}
    end
  end

  @impl true
  def install(tool, _platform) do
    start_time = System.monotonic_time(:millisecond)
    %{name: name, binary_name: binary_name} = tool

    case check_installed(tool) do
      {:ok, _version} ->
        path = System.find_executable(binary_name)
        result(name, :skipped, "pip", path, "Found in PATH (installed via pip)", start_time)

      :not_installed ->
        # Create stub and mark as manual
        create_stub(tool)
        hint = install_hint(tool)
        result(name, :manual_required, nil, nil, hint, start_time)
    end
  end

  @impl true
  def install_hint(%{name: name}) do
    package = Map.get(@pip_packages, name, name)
    "pip install #{package}"
  end

  defp create_stub(tool) do
    %{name: name, binary_name: binary_name} = tool
    bin_dir = Platform.bin_dir()
    File.mkdir_p!(bin_dir)
    stub_path = Path.join(bin_dir, binary_name)
    hint = install_hint(tool)

    stub_content = """
    #!/bin/sh
    # Stub for #{name} - Python tool not available
    # This stub emits a structured signal for the Prismatic OSINT engine

    cat << 'SIGNAL'
    {
      "type": "tool_unavailable",
      "tool": "#{name}",
      "install_type": "pip",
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
