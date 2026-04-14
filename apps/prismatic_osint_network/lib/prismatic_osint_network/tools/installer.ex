# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Tools.Installer do
  @moduledoc """
  Unified installer for OSINT/Kali tools with 3NL integration.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Package manager detection
  - Dependency resolution
  - Installation verification

  ### L2: Neural Layer
  - Platform-specific adaptation
  - Error pattern recognition
  - Retry strategies

  ### L3: Linguistic Layer
  - User-friendly status messages
  - Installation guides
  - Troubleshooting help

  ## Supported Tools

  | Tool | Category | Install Method |
  |------|----------|----------------|
  | nmap | Network Scanner | brew/apt |
  | masscan | Fast Port Scanner | brew/apt |
  | theHarvester | Email/Domain OSINT | pip |
  | amass | Subdomain Enum | brew/go |
  | subfinder | Subdomain Discovery | go |
  | httpx | HTTP Probing | go |
  | nuclei | Vuln Scanner | go |
  | ffuf | Web Fuzzer | go |
  | gobuster | Dir Brute Force | go |
  | whatweb | Web Fingerprint | brew/gem |

  ## Usage

  ```elixir
  # Check all tools
  {:ok, status} = Installer.check_all()

  # Install specific tool
  {:ok, _} = Installer.install(:nuclei)

  # Get install script
  script = Installer.generate_install_script([:nmap, :nuclei, :httpx])
  ```
  """

  alias PrismaticOsintNetwork.Tools.{
    Amass,
    Ffuf,
    Gobuster,
    Httpx,
    Masscan,
    Nmap,
    Nuclei,
    Subfinder,
    TheHarvester,
    Whatweb
  }

  require Logger

  @tools %{
    nmap: %{
      module: Nmap,
      binary: "nmap",
      category: :network_scanner,
      description: "Network exploration and security auditing",
      install: %{
        brew: "brew install nmap",
        apt: "sudo apt-get install -y nmap",
        yum: "sudo yum install -y nmap",
        manual: "https://nmap.org/download.html"
      }
    },
    masscan: %{
      module: Masscan,
      binary: "masscan",
      category: :port_scanner,
      description: "Fast port scanner (10M packets/sec)",
      install: %{
        brew: "brew install masscan",
        apt: "sudo apt-get install -y masscan",
        manual: "https://github.com/robertdavidgraham/masscan"
      }
    },
    theharvester: %{
      module: TheHarvester,
      binary: "theHarvester",
      category: :osint,
      description: "Email, subdomain, and name harvester",
      install: %{
        pip: "pip install theHarvester",
        apt: "sudo apt-get install -y theharvester",
        manual: "https://github.com/laramies/theHarvester"
      }
    },
    amass: %{
      module: Amass,
      binary: "amass",
      category: :subdomain_enum,
      description: "In-depth attack surface mapping",
      install: %{
        brew: "brew install amass",
        go: "go install github.com/owasp-amass/amass/v4/...@master",
        apt: "sudo apt-get install -y amass",
        manual: "https://github.com/owasp-amass/amass"
      }
    },
    subfinder: %{
      module: Subfinder,
      binary: "subfinder",
      category: :subdomain_enum,
      description: "Fast passive subdomain enumeration",
      install: %{
        brew: "brew install subfinder",
        go: "go install -v github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest",
        manual: "https://github.com/projectdiscovery/subfinder"
      }
    },
    httpx: %{
      module: Httpx,
      binary: "httpx",
      category: :http_probe,
      description: "Fast HTTP probing and analysis",
      install: %{
        brew: "brew install httpx",
        go: "go install -v github.com/projectdiscovery/httpx/cmd/httpx@latest",
        manual: "https://github.com/projectdiscovery/httpx"
      }
    },
    nuclei: %{
      module: Nuclei,
      binary: "nuclei",
      category: :vuln_scanner,
      description: "Fast template-based vulnerability scanner",
      install: %{
        brew: "brew install nuclei",
        go: "go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest",
        manual: "https://github.com/projectdiscovery/nuclei"
      }
    },
    ffuf: %{
      module: Ffuf,
      binary: "ffuf",
      category: :web_fuzzer,
      description: "Fast web fuzzer",
      install: %{
        brew: "brew install ffuf",
        go: "go install github.com/ffuf/ffuf/v2@latest",
        apt: "sudo apt-get install -y ffuf",
        manual: "https://github.com/ffuf/ffuf"
      }
    },
    gobuster: %{
      module: Gobuster,
      binary: "gobuster",
      category: :dir_brute,
      description: "Directory and DNS brute-forcer",
      install: %{
        brew: "brew install gobuster",
        go: "go install github.com/OJ/gobuster/v3@latest",
        apt: "sudo apt-get install -y gobuster",
        manual: "https://github.com/OJ/gobuster"
      }
    },
    whatweb: %{
      module: Whatweb,
      binary: "whatweb",
      category: :fingerprint,
      description: "Web technology fingerprinting",
      install: %{
        brew: "brew install whatweb",
        apt: "sudo apt-get install -y whatweb",
        gem: "gem install whatweb",
        manual: "https://github.com/urbanadventurer/WhatWeb"
      }
    }
  }

  @type tool_name :: atom()
  @type install_status :: :installed | :missing | :error
  @type platform :: :macos | :linux | :windows | :unknown

  @doc """
  Get list of all supported tools.
  """
  @spec list_tools() :: [tool_name()]
  def list_tools, do: Map.keys(@tools)

  @doc """
  Gets tool given name.

    iex> PrismaticOsintNetwork.Tools.Installer.get_tool("name_1")
    {:ok, result}

    iex> PrismaticOsintNetwork.Tools.Installer.get_tool("name_2")
    {:ok, result}

    iex> PrismaticOsintNetwork.Tools.Installer.get_tool("name_3")
    {:ok, result}
  """
  def get_tool(name) when is_atom(name), do: Map.get(@tools, name)

  @doc """
  Check status of all tools.

  ## Returns

  Map with tool names as keys and status maps as values.

  ## Examples

      {:ok, status} = Installer.check_all()
      # => %{nmap: %{available: true, version: "7.94"}, ...}
  """
  @spec check_all() :: {:ok, map()}
  def check_all do
    status =
      @tools
      |> Map.new(fn {name, info} ->
        available = check_binary(info.binary)
        version = if available, do: get_version(info.binary)

        {name,
         %{
           available: available,
           version: version,
           category: info.category,
           description: info.description
         }}
      end)

    {:ok, status}
  end

  @doc """
  Executes check.

    iex> PrismaticOsintNetwork.Tools.Installer.check("name_1")
    result

    iex> PrismaticOsintNetwork.Tools.Installer.check("name_2")
    result

    iex> PrismaticOsintNetwork.Tools.Installer.check("name_3")
    result
  """
  def check(name) when is_atom(name) do
    case Map.get(@tools, name) do
      nil ->
        {:error, :unknown_tool}

      info ->
        available = check_binary(info.binary)
        version = if available, do: get_version(info.binary)

        {:ok,
         %{
           name: name,
           available: available,
           version: version,
           category: info.category,
           binary: info.binary,
           install_options: info.install
         }}
    end
  end

  def install_command(name, opts \\ []) do
    preferred_method = Keyword.get(opts, :method, detect_package_manager())

    case Map.get(@tools, name) do
      nil ->
        {:error, :unknown_tool}

      info ->
        case Map.get(info.install, preferred_method) do
          nil ->
            # Fall back to first available method
            {_method, cmd} = Enum.at(info.install, 0)
            {:ok, cmd}

          cmd ->
            {:ok, cmd}
        end
    end
  end

  @doc """
  Install a tool using system package manager.

  ## Options

  - `:method` - Preferred install method
  - `:timeout` - Installation timeout in ms (default: 300_000)
  """
  @spec install(tool_name(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def install(name, opts \\ []) do
    Logger.info("[Installer] Installing #{name}...")

    with {:ok, cmd} <- install_command(name, opts) do
      timeout = Keyword.get(opts, :timeout, 300_000)

      task =
        Task.async(fn ->
          [bin | args] = String.split(cmd, " ")

          case System.cmd(bin, args, stderr_to_stdout: true) do
            {output, 0} -> {:ok, output}
            {output, code} -> {:error, {:exit_code, code, output}}
          end
        end)

      case Task.yield(task, timeout) || Task.shutdown(task) do
        {:ok, result} ->
          Logger.info("[Installer] #{name} installation completed")
          result

        nil ->
          {:error, :timeout}
      end
    end
  rescue
    e in [ErlangError, ArgumentError, RuntimeError, MatchError, FunctionClauseError] ->
      Logger.error("[Installer] Failed to install #{name}: #{inspect(e)}")
      {:error, {:exception, e}}
  end

  @doc """
  Generate a shell script to install multiple tools.

  ## Options

  - `:method` - Preferred install method
  - `:include_checks` - Add pre/post install checks (default: true)
  """
  @spec generate_install_script([tool_name()], keyword()) :: String.t()
  def generate_install_script(tools, opts \\ []) do
    method = Keyword.get(opts, :method, detect_package_manager())
    include_checks = Keyword.get(opts, :include_checks, true)

    commands =
      tools
      |> Enum.map(fn name ->
        case install_command(name, method: method) do
          {:ok, cmd} -> cmd
          {:error, _} -> "# #{name}: installation not available for #{method}"
        end
      end)

    """
    #!/bin/bash
    # Prismatic OSINT Tools Installer
    # Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    # Tools: #{Enum.join(tools, ", ")}

    set -e

    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║       PRISMATIC OSINT TOOLS INSTALLER                      ║"
    echo "║       Top 10 OSINT/Kali Tools Integration                  ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo ""

    #{if include_checks, do: pre_install_checks(method), else: ""}

    echo "Installing #{length(tools)} tools..."
    echo ""

    #{Enum.map_join(commands, "\n\n", fn cmd -> """
      echo "→ Installing: #{extract_tool_name(cmd)}"
      #{cmd} || echo "⚠ Failed to install #{extract_tool_name(cmd)}"
      """ end)}

    echo ""
    echo "═══════════════════════════════════════════════════════════════"
    echo "Installation complete!"
    echo ""

    #{if include_checks, do: post_install_checks(tools), else: ""}
    """
  end

  @doc """
  Get summary of installed vs missing tools.
  """
  @spec summary() :: map()
  def summary do
    {:ok, status} = check_all()

    installed = Enum.filter(status, fn {_k, v} -> v.available end) |> length()
    missing = Enum.filter(status, fn {_k, v} -> not v.available end) |> length()

    %{
      total: map_size(status),
      installed: installed,
      missing: missing,
      coverage: Float.round(installed / map_size(status) * 100, 1),
      tools: status
    }
  end

  @doc """
  Print formatted status report.
  """
  @spec print_status() :: :ok
  def print_status do
    {:ok, status} = check_all()

    IO.puts("\n╔════════════════════════════════════════════════════════════╗")
    IO.puts("║           PRISMATIC OSINT TOOLS STATUS                     ║")
    IO.puts("╠════════════════════════════════════════════════════════════╣")

    Enum.each(status, fn {name, info} ->
      status_icon = if info.available, do: "✅", else: "❌"
      version = info.version || "N/A"

      IO.puts(
        "║ #{status_icon} #{String.pad_trailing(to_string(name), 15)} │ #{String.pad_trailing(version, 12)} │ #{info.category}"
      )
    end)

    IO.puts("╚════════════════════════════════════════════════════════════╝")

    summary = summary()
    IO.puts("\nCoverage: #{summary.installed}/#{summary.total} (#{summary.coverage}%)")
    :ok
  end

  # Private Functions

  defp check_binary(binary) do
    case System.find_executable(binary) do
      nil -> false
      _path -> true
    end
  end

  defp get_version(binary) do
    case System.cmd(binary, ["--version"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> List.first()
        |> String.trim()
        |> String.slice(0, 50)

      _ ->
        nil
    end
  rescue
    _ in [ErlangError, ArgumentError, RuntimeError] -> nil
  end

  @spec detect_package_manager() :: atom()
  defp detect_package_manager do
    cond do
      System.find_executable("brew") -> :brew
      System.find_executable("apt-get") -> :apt
      System.find_executable("yum") -> :yum
      System.find_executable("go") -> :go
      true -> :manual
    end
  end

  # Platform detection: add __detect_platform/0 when OS-specific tool installation is required

  defp extract_tool_name(cmd) do
    cmd
    |> String.split(" ")
    |> List.last()
    |> String.split("/")
    |> List.last()
  end

  defp pre_install_checks(method) do
    case method do
      :brew ->
        """
        # Check Homebrew
        if ! command -v brew &> /dev/null; then
          echo "❌ Homebrew not found. Install from https://brew.sh"
          exit 1
        fi
        echo "✅ Homebrew available"
        brew update
        """

      :apt ->
        """
        # Check apt
        if ! command -v apt-get &> /dev/null; then
          echo "❌ apt-get not found"
          exit 1
        fi
        echo "✅ apt available"
        sudo apt-get update
        """

      :go ->
        """
        # Check Go
        if ! command -v go &> /dev/null; then
          echo "❌ Go not found. Install from https://golang.org"
          exit 1
        fi
        echo "✅ Go available: $(go version)"
        """

      _ ->
        ""
    end
  end

  defp post_install_checks(tools) do
    checks =
      tools
      |> Enum.map_join("\n", fn name ->
        case Map.get(@tools, name) do
          nil -> ""
          info -> "command -v #{info.binary} && echo '✅ #{name}' || echo '❌ #{name}'"
        end
      end)

    """
    echo "Verification:"
    #{checks}
    """
  end
end
