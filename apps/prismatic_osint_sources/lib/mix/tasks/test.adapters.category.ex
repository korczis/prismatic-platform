defmodule Mix.Tasks.Test.Adapters.Category do
  @shortdoc "Run OSINT adapter tests for a specific category"
  @moduledoc """
  Run tests for a specific category of OSINT adapters.

  ## Usage

      mix test.adapters.category czech
      mix test.adapters.category global
      mix test.adapters.category sanctions
      mix test.adapters.category eu
      mix test.adapters.category uk
      mix test.adapters.category us
      mix test.adapters.category universal

  ## Categories

  | Category | Count | Description |
  |----------|-------|-------------|
  | czech | 28 | Czech government registries |
  | global | 84 | Commercial and security APIs |
  | eu | 1 | European Business Register |
  | uk | 1 | UK Companies House |
  | us | 1 | SEC EDGAR filings |
  | sanctions | 3 | UN, EU, OFAC sanctions |
  | universal | 2 | Email intelligence |

  ## Options

      --integration    Run integration tests (live API)
      --parallel       Run tests in parallel
      --verbose        Verbose output
      --timeout MS     Test timeout in milliseconds

  ## Examples

      # Run all Czech adapter tests
      mix test.adapters.category czech

      # Run Czech adapter integration tests
      mix test.adapters.category czech --integration

      # Run global adapters with 2-minute timeout
      mix test.adapters.category global --timeout 120000
  """

  use Mix.Task

  @categories %{
    "czech" => [
      "ares",
      "cedr",
      "cnb",
      "commercial_register",
      "court_cases",
      "ctu",
      "cuzk",
      "datove_schranky",
      "dph",
      "eru",
      "executors",
      "hlidac_statu",
      "isir",
      "isvs",
      "justice",
      "ml_intelligence",
      "nespolehlivy_platce",
      "or_registry",
      "registr_smluv",
      "rejstrik_firem",
      "res",
      "rzp",
      "smart_router",
      "sukl",
      "szif",
      "uohs",
      "verejne_zakazky",
      "commercial_register_fallback"
    ],
    "global" => [
      "abuseipdb",
      "ahmia",
      "alienvault_otx",
      "beneficial_ownership_registry",
      "bgpview",
      "binaryedge",
      "bing_visual_search",
      "bitcoinabuse",
      "blockchain_com",
      "builtwith",
      "censys",
      "chainalysis",
      "clearbit",
      "coingecko",
      "coinmarketcap",
      "common_crawl",
      "court_records",
      "crunchbase",
      "crtsh",
      "crystal_blockchain",
      "dehashed",
      "dnsdumpster",
      "domainbigdata",
      "duckduckgo",
      "elliptic",
      "emailrep",
      "etherscan",
      "exif_tool",
      "exploit_db",
      "fullcontact",
      "gdelt",
      "github_code",
      "gitlab_code",
      "google_custom_search",
      "google_safebrowsing",
      "google_vision",
      "greynoise",
      "hibp",
      "hunter",
      "intelligencex",
      "ip2location",
      "ipdata",
      "ipinfo",
      "ipqualityscore",
      "ipstack",
      "linkedin_sales_navigator",
      "malware_bazaar",
      "maxmind",
      "newsapi",
      "npm_registry",
      "numverify",
      "nvd",
      "onyphe",
      "open_corporates",
      "passivetotal",
      "phone_reputation",
      "phishtank",
      "pipl",
      "publicwww",
      "pulsedive",
      "pypi",
      "ripestat",
      "robtex",
      "securitytrails",
      "shodan",
      "snyk",
      "social_searcher",
      "spamhaus",
      "spyonweb",
      "sslmate",
      "team_cymru",
      "threatcrowd",
      "threatfox",
      "tineye",
      "twilio_lookup",
      "urlhaus",
      "urlscan",
      "viewdns",
      "virustotal",
      "walletexplorer",
      "wayback_machine",
      "whoisology",
      "zoominfo",
      "zoomeye"
    ],
    "eu" => ["ebr"],
    "uk" => ["companies_house"],
    "us" => ["sec_edgar"],
    "sanctions" => ["eu_sanctions", "un_sanctions", "ofac"],
    "universal" => ["email_intelligence", "email_intelligence_rate_limited"]
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Adapters.Category.run(arg_1)
    result

    iex> Mix.Tasks.Test.Adapters.Category.run(arg_2)
    result

    iex> Mix.Tasks.Test.Adapters.Category.run(arg_3)
    result
  """
  def run([]) do
    Mix.shell().error("""

    Error: Category required

    Usage: mix test.adapters.category <category>

    Available categories:
    #{format_categories()}

    """)
  end

  def run([category | rest]) do
    category = String.downcase(category)

    unless Map.has_key?(@categories, category) do
      Mix.shell().error("""

      Error: Unknown category '#{category}'

      Available categories:
      #{format_categories()}

      """)

      System.halt(1)
    end

    adapters = Map.get(@categories, category)

    Mix.shell().info("""

    ========================================================
    OSINT ADAPTER TESTS: #{String.upcase(category)}
    ========================================================
    Adapters: #{length(adapters)}
    #{Enum.join(adapters, ", ")}
    ========================================================

    """)

    # Build test path pattern
    test_path = "apps/prismatic_osint_sources/test/adapters/#{category}/"

    args =
      [test_path, "--trace"]
      |> maybe_add_integration(rest)
      |> maybe_add_parallel(rest)

    Mix.Task.run("test", args)
  end

  defp format_categories do
    @categories
    |> Enum.map(fn {name, adapters} ->
      "  #{String.pad_trailing(name, 12)} (#{length(adapters)} adapters)"
    end)
    |> Enum.join("\n")
  end

  defp maybe_add_integration(args, rest) do
    if "--integration" in rest do
      args ++ ["--only", "integration"]
    else
      args
    end
  end

  defp maybe_add_parallel(args, rest) do
    if "--parallel" in rest do
      args ++ ["--max-cases", "8"]
    else
      args
    end
  end
end
