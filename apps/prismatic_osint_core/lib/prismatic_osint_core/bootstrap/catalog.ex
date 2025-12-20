defmodule PrismaticOsintCore.Bootstrap.Catalog do
  @moduledoc """
  OSINT Tools Catalog.

  Central registry of all OSINT tools with their definitions, versions,
  and installation configurations. This module is the single source of truth
  for tool metadata.

  ## Adding New Tools

  To add a new tool, add an entry to the appropriate category in `@tools`.
  Each tool must have:
  - `name`: Tool identifier
  - `version`: Version to install
  - `binary_name`: Name of the binary after installation
  - `category`: One of the defined categories
  - `install_method`: How to install the tool

  For GitHub releases, also specify:
  - `repo`: GitHub repository (owner/repo)
  - `archive_type`: :zip or :tar_gz
  - Optional: `asset_pattern`, `binary_path_in_archive`, `version_cmd`, `version_regex`
  """

  alias PrismaticOsintCore.Bootstrap.Types

  @doc """
  Returns all tool definitions organized by category.
  """
  @spec all() :: [Types.tool_definition()]
  def all do
    core_reality() ++
      infrastructure() ++ identity() ++ artifacts() ++ noisy_collectors() ++ glue()
  end

  @doc """
  Returns tools for the specified category.
  """
  @spec by_category(Types.tool_category()) :: [Types.tool_definition()]
  def by_category(category) do
    all()
    |> Enum.filter(&(Map.get(&1, :category) == category))
  end

  @doc """
  Finds a tool by name.
  """
  @spec find(String.t()) :: Types.tool_definition() | nil
  def find(name) do
    Enum.find(all(), &(Map.get(&1, :name) == name))
  end

  @doc """
  Returns tools that can be automatically installed.
  """
  @spec auto_installable() :: [Types.tool_definition()]
  def auto_installable do
    all()
    |> Enum.filter(
      &(Map.get(&1, :install_method) in [
          :github_release,
          :github_release_zip,
          :github_release_binary
        ])
    )
  end

  @doc """
  Returns tools requiring manual installation.
  """
  @spec manual_install() :: [Types.tool_definition()]
  def manual_install do
    all()
    |> Enum.filter(&(Map.get(&1, :install_method) in [:pip_install, :system, :manual]))
  end

  # ============================================================================
  # CORE REALITY PROBES
  # ============================================================================

  defp core_reality do
    [
      # HTTP Probe - fundamental reality check
      %{
        name: "httpx",
        version: "1.6.9",
        binary_name: "httpx",
        category: :core_reality,
        install_method: :github_release,
        repo: "projectdiscovery/httpx",
        archive_type: :zip,
        platforms: [:darwin, :linux],
        version_cmd: ["-version"],
        version_regex: ~r/(\d+\.\d+\.\d+)/
      },

      # Wayback Machine URLs
      %{
        name: "waybackurls",
        version: "0.1.0",
        binary_name: "waybackurls",
        category: :core_reality,
        install_method: :github_release,
        repo: "tomnomnom/waybackurls",
        archive_type: :tar_gz,
        asset_pattern: "waybackurls-{os}-{arch}-{version}.tgz",
        platforms: [:darwin, :linux]
      },

      # GetAllUrls
      %{
        name: "gau",
        version: "2.2.4",
        binary_name: "gau",
        category: :core_reality,
        install_method: :github_release,
        repo: "lc/gau",
        archive_type: :tar_gz,
        asset_pattern: "gau_{version}_{os}_{arch}.tar.gz",
        platforms: [:darwin, :linux]
      },

      # DNS lookup (system)
      %{
        name: "dig",
        version: "system",
        binary_name: "dig",
        category: :core_reality,
        install_method: :system,
        hint: "apt install dnsutils (Linux) - usually pre-installed"
      },

      # WHOIS lookup (system)
      %{
        name: "whois",
        version: "system",
        binary_name: "whois",
        category: :core_reality,
        install_method: :system,
        hint: "Usually pre-installed on Unix systems"
      }
    ]
  end

  # ============================================================================
  # INFRASTRUCTURE RECONNAISSANCE
  # ============================================================================

  defp infrastructure do
    [
      # OWASP Amass - attack surface mapping
      %{
        name: "amass",
        version: "4.2.0",
        binary_name: "amass",
        category: :infrastructure,
        install_method: :github_release,
        repo: "owasp-amass/amass",
        archive_type: :zip,
        asset_pattern: "amass_{os}_{arch}.zip",
        binary_path_in_archive: "amass_{os}_{arch}/amass",
        platforms: [:darwin, :linux],
        version_cmd: ["-version"],
        version_regex: ~r/v(\d+\.\d+\.\d+)/
      },

      # Subfinder - subdomain discovery
      %{
        name: "subfinder",
        version: "2.6.7",
        binary_name: "subfinder",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/subfinder",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # Nuclei - vulnerability scanner
      %{
        name: "nuclei",
        version: "3.3.6",
        binary_name: "nuclei",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/nuclei",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # Naabu - port scanner
      %{
        name: "naabu",
        version: "2.3.2",
        binary_name: "naabu",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/naabu",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # DNSx - DNS toolkit
      %{
        name: "dnsx",
        version: "1.2.1",
        binary_name: "dnsx",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/dnsx",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # Katana - crawler
      %{
        name: "katana",
        version: "1.1.0",
        binary_name: "katana",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/katana",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # ffuf - web fuzzer
      %{
        name: "ffuf",
        version: "2.1.0",
        binary_name: "ffuf",
        category: :infrastructure,
        install_method: :github_release,
        repo: "ffuf/ffuf",
        archive_type: :tar_gz,
        asset_pattern: "ffuf_{version}_{os}_{arch}.tar.gz",
        platforms: [:darwin, :linux],
        version_cmd: ["-V"],
        version_regex: ~r/v(\d+\.\d+\.\d+)/
      },

      # TLSx - TLS prober
      %{
        name: "tlsx",
        version: "1.1.7",
        binary_name: "tlsx",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/tlsx",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # Uncover - API exposure discovery
      %{
        name: "uncover",
        version: "1.0.9",
        binary_name: "uncover",
        category: :infrastructure,
        install_method: :github_release,
        repo: "projectdiscovery/uncover",
        archive_type: :zip,
        platforms: [:darwin, :linux]
      },

      # GoWitness - screenshot tool
      %{
        name: "gowitness",
        version: "3.0.5",
        binary_name: "gowitness",
        category: :infrastructure,
        install_method: :github_release,
        repo: "sensepost/gowitness",
        archive_type: :binary,
        asset_pattern: "gowitness-{version}-{os}-{arch}",
        platforms: [:darwin, :linux]
      },

      # Nmap - network scanner (system)
      %{
        name: "nmap",
        version: "system",
        binary_name: "nmap",
        category: :infrastructure,
        install_method: :system,
        hint: "brew install nmap (macOS) / apt install nmap (Linux)"
      }
    ]
  end

  # ============================================================================
  # IDENTITY RECONNAISSANCE
  # ============================================================================

  defp identity do
    [
      # GitHub CLI
      %{
        name: "gh",
        version: "2.62.0",
        binary_name: "gh",
        category: :identity,
        install_method: :github_release,
        repo: "cli/cli",
        archive_type: :tar_gz,
        asset_pattern: "gh_{version}_{os}_{arch}.tar.gz",
        binary_path_in_archive: "gh_{version}_{os}_{arch}/bin/gh",
        platforms: [:darwin, :linux],
        version_cmd: ["--version"],
        version_regex: ~r/(\d+\.\d+\.\d+)/
      },

      # Sherlock - username search (pip)
      %{
        name: "sherlock",
        version: "latest",
        binary_name: "sherlock",
        category: :identity,
        install_method: :pip_install,
        hint: "pip install sherlock-project"
      },

      # Maigret - username search (pip)
      %{
        name: "maigret",
        version: "latest",
        binary_name: "maigret",
        category: :identity,
        install_method: :pip_install,
        hint: "pip install maigret"
      },

      # Holehe - email checker (pip)
      %{
        name: "holehe",
        version: "latest",
        binary_name: "holehe",
        category: :identity,
        install_method: :pip_install,
        hint: "pip install holehe"
      }
    ]
  end

  # ============================================================================
  # ARTIFACT ANALYSIS
  # ============================================================================

  defp artifacts do
    [
      # ExifTool - metadata extraction (system)
      %{
        name: "exiftool",
        version: "system",
        binary_name: "exiftool",
        category: :artifacts,
        install_method: :system,
        hint: "brew install exiftool (macOS) / apt install libimage-exiftool-perl (Linux)"
      },

      # pdftotext - PDF text extraction (system)
      %{
        name: "pdftotext",
        version: "system",
        binary_name: "pdftotext",
        category: :artifacts,
        install_method: :system,
        hint: "brew install poppler (macOS) / apt install poppler-utils (Linux)"
      }
    ]
  end

  # ============================================================================
  # NOISY COLLECTORS
  # ============================================================================

  defp noisy_collectors do
    [
      # SpiderFoot - OSINT automation (pip)
      %{
        name: "spiderfoot",
        version: "latest",
        binary_name: "spiderfoot",
        category: :noisy_collectors,
        install_method: :pip_install,
        hint: "pip install spiderfoot"
      },

      # Recon-ng - reconnaissance framework (pip)
      %{
        name: "recon-ng",
        version: "latest",
        binary_name: "recon-ng",
        category: :noisy_collectors,
        install_method: :pip_install,
        hint: "pip install recon-ng"
      },

      # theHarvester - email/domain harvester (pip)
      %{
        name: "theHarvester",
        version: "latest",
        binary_name: "theHarvester",
        category: :noisy_collectors,
        install_method: :pip_install,
        hint: "pip install theHarvester"
      }
    ]
  end

  # ============================================================================
  # GLUE UTILITIES
  # ============================================================================

  defp glue do
    [
      # jq - JSON processor
      %{
        name: "jq",
        version: "1.7.1",
        binary_name: "jq",
        category: :glue,
        install_method: :github_release,
        repo: "jqlang/jq",
        archive_type: :binary,
        asset_pattern: "jq-{os}-{arch}",
        platforms: [:darwin, :linux],
        version_cmd: ["--version"],
        version_regex: ~r/jq-(\d+\.\d+\.?\d*)/
      },

      # yq - YAML processor
      %{
        name: "yq",
        version: "4.44.6",
        binary_name: "yq",
        category: :glue,
        install_method: :github_release,
        repo: "mikefarah/yq",
        archive_type: :binary,
        asset_pattern: "yq_{os}_{arch}",
        platforms: [:darwin, :linux],
        version_cmd: ["--version"],
        version_regex: ~r/(\d+\.\d+\.\d+)/
      },

      # ripgrep - fast grep
      %{
        name: "ripgrep",
        version: "14.1.1",
        binary_name: "rg",
        category: :glue,
        install_method: :github_release,
        repo: "BurntSushi/ripgrep",
        archive_type: :tar_gz,
        asset_pattern: "ripgrep-{version}-{rust_target}.tar.gz",
        binary_path_in_archive: "ripgrep-{version}-{rust_target}/rg",
        platforms: [:darwin, :linux],
        version_cmd: ["--version"],
        version_regex: ~r/(\d+\.\d+\.\d+)/
      }
    ]
  end

  @doc """
  Returns a summary of the catalog.
  """
  @spec summary() :: map()
  def summary do
    tools = all()

    %{
      total: length(tools),
      by_category:
        tools
        |> Enum.group_by(&Map.get(&1, :category))
        |> Map.new(fn {k, v} -> {k, length(v)} end),
      by_install_method:
        tools
        |> Enum.group_by(&Map.get(&1, :install_method))
        |> Map.new(fn {k, v} -> {k, length(v)} end),
      auto_installable: length(auto_installable()),
      manual_required: length(manual_install())
    }
  end
end
