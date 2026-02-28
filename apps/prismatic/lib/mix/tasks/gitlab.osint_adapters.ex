defmodule Mix.Tasks.Gitlab.OsintAdapters do
  @moduledoc """
  ARCHER SUPREME MISSION: Create GitLab issues for 120 OSINT adapters using 3NL framework.

  ## Usage

      # Create all 120 adapter issues
      mix gitlab.osint_adapters create

      # Create issues for specific category
      mix gitlab.osint_adapters create --category czech
      mix gitlab.osint_adapters create --category global
      mix gitlab.osint_adapters create --category sanctions

      # Preview issues without creating (dry-run)
      mix gitlab.osint_adapters create --dry-run

      # Show adapter inventory
      mix gitlab.osint_adapters inventory

      # Check adapter implementation status
      mix gitlab.osint_adapters status

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"

  ## 3NL Template Structure

  Each issue follows the Three-Layer Neural Learning framework:
  - L1 Logic: Prolog-based validation rules
  - L2 Neural: Pattern recognition and anomaly detection
  - L3 Linguistic: NLP-based entity extraction and classification
  """
  use Mix.Task

  require Logger

  @shortdoc "Create GitLab issues for 120 OSINT adapters"

  @adapters_base_path "apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters"

  @switches [
    category: :string,
    dry_run: :boolean,
    batch_size: :integer,
    delay: :integer
  ]

  @adapter_categories %{
    czech: [
      {"ares", "ARES (Administrativni registr ekonomickych subjektu)", "Czech business registry"},
      {"cedr", "CEDR (Central Register of Subsidies)", "EU subsidy tracking"},
      {"cnb", "CNB (Czech National Bank)", "Banking and financial data"},
      {"commercial_register", "Commercial Register", "Company registration data"},
      {"commercial_register_fallback", "Commercial Register Fallback", "Backup registry source"},
      {"court_cases", "Court Cases", "Czech court case records"},
      {"ctu", "CTU (Czech Telecommunication Office)", "Telecom registry"},
      {"cuzk", "CUZK (Land Registry)", "Property and cadastral data"},
      {"datove_schranky", "Datove Schranky", "Data box system lookup"},
      {"dph", "DPH (VAT Registry)", "VAT registration verification"},
      {"eru", "ERU (Energy Regulatory Office)", "Energy sector registry"},
      {"executors", "Executors Registry", "Executor records lookup"},
      {"hlidac_statu", "Hlidac Statu", "Government transparency data"},
      {"isir", "ISIR (Insolvency Registry)", "Insolvency records"},
      {"isvs", "ISVS (Information Systems)", "Public information systems"},
      {"justice", "Justice.cz", "Ministry of Justice data"},
      {"ml_intelligence", "ML Intelligence", "Machine learning enhanced lookup"},
      {"nespolehlivy_platce", "Nespolehlivy Platce", "Unreliable VAT payer list"},
      {"or_registry", "OR Registry (Obchodni rejstrik)", "Business registry"},
      {"registr_smluv", "Registr Smluv", "Public contracts registry"},
      {"rejstrik_firem", "Rejstrik Firem", "Company registry lookup"},
      {"res", "RES (Register of Economic Subjects)", "Economic entities registry"},
      {"rzp", "RZP (Trade Registry)", "Trade licensing registry"},
      {"smart_router", "Smart Router", "Intelligent source routing"},
      {"sukl", "SUKL (Drug Administration)", "Pharmaceutical registry"},
      {"szif", "SZIF (Agricultural Fund)", "Agricultural subsidies"},
      {"uohs", "UOHS (Competition Office)", "Competition authority data"},
      {"verejne_zakazky", "Verejne Zakazky", "Public procurement"}
    ],
    global: [
      {"abuseipdb", "AbuseIPDB", "IP abuse reports database"},
      {"ahmia", "Ahmia", "Dark web search engine"},
      {"alienvault_otx", "AlienVault OTX", "Threat intelligence platform"},
      {"beneficial_ownership_registry", "Beneficial Ownership Registry", "UBO registry lookup"},
      {"bgpview", "BGPView", "BGP routing information"},
      {"binaryedge", "BinaryEdge", "Internet-wide scanning data"},
      {"bing_visual_search", "Bing Visual Search", "Reverse image search"},
      {"bitcoinabuse", "BitcoinAbuse", "Bitcoin scam reports"},
      {"blockchain_com", "Blockchain.com", "Bitcoin blockchain explorer"},
      {"builtwith", "BuiltWith", "Website technology profiling"},
      {"censys", "Censys", "Internet-wide scanning platform"},
      {"chainalysis", "Chainalysis", "Blockchain analytics"},
      {"clearbit", "Clearbit", "Company enrichment data"},
      {"coingecko", "CoinGecko", "Cryptocurrency data"},
      {"coinmarketcap", "CoinMarketCap", "Crypto market data"},
      {"common_crawl", "Common Crawl", "Web archive data"},
      {"court_records", "Court Records (Global)", "International court data"},
      {"crtsh", "crt.sh", "Certificate transparency logs"},
      {"crunchbase", "Crunchbase", "Company and funding data"},
      {"crystal_blockchain", "Crystal Blockchain", "Blockchain investigations"},
      {"dehashed", "DeHashed", "Breach data search"},
      {"dnsdumpster", "DNSDumpster", "DNS reconnaissance"},
      {"domainbigdata", "DomainBigData", "Domain intelligence"},
      {"duckduckgo", "DuckDuckGo", "Privacy-focused search"},
      {"elliptic", "Elliptic", "Crypto compliance"},
      {"emailrep", "EmailRep", "Email reputation scoring"},
      {"etherscan", "Etherscan", "Ethereum blockchain explorer"},
      {"exif_tool", "ExifTool", "Image metadata extraction"},
      {"exploit_db", "Exploit-DB", "Vulnerability database"},
      {"fullcontact", "FullContact", "Contact enrichment"},
      {"gdelt", "GDELT", "Global events database"},
      {"github_code", "GitHub Code Search", "Code repository search"},
      {"gitlab_code", "GitLab Code Search", "Code repository search"},
      {"google_custom_search", "Google Custom Search", "Programmable search"},
      {"google_safebrowsing", "Google Safe Browsing", "URL threat detection"},
      {"google_vision", "Google Vision", "Image analysis API"},
      {"greynoise", "GreyNoise", "Internet scanner intelligence"},
      {"hibp", "Have I Been Pwned", "Breach notification service"},
      {"hunter", "Hunter.io", "Email finding service"},
      {"intelligencex", "IntelligenceX", "Darknet intelligence"},
      {"ip2location", "IP2Location", "IP geolocation database"},
      {"ipdata", "IPData", "IP intelligence API"},
      {"ipinfo", "IPInfo", "IP address information"},
      {"ipqualityscore", "IPQualityScore", "Fraud detection API"},
      {"ipstack", "IPStack", "IP geolocation API"},
      {"linkedin_sales_navigator", "LinkedIn Sales Navigator", "Professional network data"},
      {"malware_bazaar", "Malware Bazaar", "Malware sample repository"},
      {"maxmind", "MaxMind", "IP geolocation and fraud"},
      {"newsapi", "NewsAPI", "News aggregation API"},
      {"npm_registry", "NPM Registry", "Node.js package data"},
      {"numverify", "Numverify", "Phone number validation"},
      {"nvd", "NVD (National Vulnerability Database)", "CVE database"},
      {"onyphe", "ONYPHE", "Cyber defense search engine"},
      {"open_corporates", "OpenCorporates", "Global company database"},
      {"passivetotal", "PassiveTotal", "Threat intelligence"},
      {"phishtank", "PhishTank", "Phishing URL database"},
      {"phone_reputation", "Phone Reputation", "Phone number intelligence"},
      {"pipl", "Pipl", "People search engine"},
      {"publicwww", "PublicWWW", "Source code search"},
      {"pulsedive", "Pulsedive", "Threat intelligence"},
      {"pypi", "PyPI", "Python package index"},
      {"ripestat", "RIPEstat", "Internet resource statistics"},
      {"robtex", "Robtex", "DNS intelligence"},
      {"securitytrails", "SecurityTrails", "Historical DNS data"},
      {"shodan", "Shodan", "Internet of Things search engine"},
      {"snyk", "Snyk", "Dependency vulnerability scanning"},
      {"social_searcher", "Social Searcher", "Social media monitoring"},
      {"spamhaus", "Spamhaus", "Spam and threat data"},
      {"spyonweb", "SpyOnWeb", "Website analytics tracking"},
      {"sslmate", "SSLMate", "Certificate monitoring"},
      {"team_cymru", "Team Cymru", "Threat intelligence"},
      {"threatcrowd", "ThreatCrowd", "Open threat intelligence"},
      {"threatfox", "ThreatFox", "IOC database"},
      {"tineye", "TinEye", "Reverse image search"},
      {"twilio_lookup", "Twilio Lookup", "Phone number verification"},
      {"urlhaus", "URLhaus", "Malware URL database"},
      {"urlscan", "urlscan.io", "URL scanning service"},
      {"viewdns", "ViewDNS", "DNS tools suite"},
      {"virustotal", "VirusTotal", "Multi-engine malware scanning"},
      {"walletexplorer", "WalletExplorer", "Bitcoin wallet clustering"},
      {"wayback_machine", "Wayback Machine", "Web archive"},
      {"whoisology", "Whoisology", "WHOIS intelligence"},
      {"zoomeye", "ZoomEye", "Cyberspace search engine"},
      {"zoominfo", "ZoomInfo", "B2B contact database"}
    ],
    eu: [
      {"ebr", "EBR (European Business Register)", "Pan-European company data"}
    ],
    uk: [
      {"companies_house", "Companies House", "UK company registry"}
    ],
    us: [
      {"sec_edgar", "SEC EDGAR", "US securities filings"}
    ],
    sanctions: [
      {"eu_sanctions", "EU Sanctions List", "European Union sanctions"},
      {"ofac_sdn", "OFAC SDN", "US Treasury sanctions"},
      {"un_sanctions", "UN Sanctions", "United Nations sanctions"}
    ],
    universal: [
      {"email_intelligence", "Email Intelligence", "Unified email OSINT"},
      {"email_intelligence_rate_limited", "Email Intelligence (Rate Limited)",
       "Rate-limited email OSINT"}
    ]
  }

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Application.ensure_all_started(:req)

    {opts, args_rest, _} = OptionParser.parse(args, switches: @switches)

    case args_rest do
      ["create" | _] -> create_issues(opts)
      ["inventory" | _] -> show_inventory()
      ["status" | _] -> check_status()
      [] -> show_help()
      _ -> show_help()
    end
  end

  # ============================================================================
  # CREATE ISSUES
  # ============================================================================

  defp create_issues(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    category_filter = Keyword.get(opts, :category)
    batch_size = Keyword.get(opts, :batch_size, 10)
    delay_ms = Keyword.get(opts, :delay, 1000)

    Mix.shell().info("""

    ================================================================
    ARCHER SUPREME MISSION: OSINT Adapter GitLab Issue Creation
    ================================================================
    Mode: #{if dry_run, do: "DRY RUN (preview only)", else: "LIVE CREATION"}
    Category Filter: #{category_filter || "ALL"}
    Batch Size: #{batch_size}
    Delay between requests: #{delay_ms}ms
    ================================================================
    """)

    adapters = get_filtered_adapters(category_filter)
    total = length(adapters)

    Mix.shell().info("Total adapters to process: #{total}\n")

    if dry_run do
      preview_issues(adapters)
    else
      create_issues_batch(adapters, batch_size, delay_ms)
    end
  end

  defp get_filtered_adapters(nil), do: get_all_adapters()

  defp get_filtered_adapters(category) do
    category_atom = String.to_existing_atom(category)

    case Map.get(@adapter_categories, category_atom) do
      nil ->
        Mix.shell().error("Unknown category: #{category}")
        Mix.shell().info("Available: #{Map.keys(@adapter_categories) |> Enum.join(", ")}")
        System.halt(1)

      adapters ->
        Enum.map(adapters, fn {file, name, desc} ->
          {category_atom, file, name, desc}
        end)
    end
  end

  defp get_all_adapters do
    Enum.flat_map(@adapter_categories, fn {category, adapters} ->
      Enum.map(adapters, fn {file, name, desc} ->
        {category, file, name, desc}
      end)
    end)
  end

  defp preview_issues(adapters) do
    Mix.shell().info("PREVIEW MODE - Issues that would be created:\n")

    Enum.each(adapters, fn {category, file, name, desc} ->
      Mix.shell().info("""
      ---------------------------------------------------------------
      Title: [OSINT] Implement #{name} Adapter Testing & Verification
      Labels: osint, adapter, #{category}, testing, 3nl
      ---------------------------------------------------------------
      #{String.slice(generate_issue_body(category, file, name, desc), 0, 500)}...
      """)
    end)

    Mix.shell().info("\nTotal issues to create: #{length(adapters)}")
  end

  defp create_issues_batch(adapters, batch_size, delay_ms) do
    total = length(adapters)
    batches = Enum.chunk_every(adapters, batch_size)

    results =
      batches
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {batch, batch_num} ->
        Mix.shell().info("\n--- Batch #{batch_num}/#{length(batches)} ---")

        batch_results =
          Enum.map(batch, fn {category, file, name, desc} ->
            create_single_issue(category, file, name, desc, delay_ms)
          end)

        # Rate limiting between batches with non-blocking delay
        unless batch_num == length(batches) do
          Mix.shell().info("Waiting #{delay_ms * 2}ms before next batch...")

          receive do
          after
            delay_ms * 2 -> :ok
          end
        end

        batch_results
      end)

    # Summary
    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = Enum.count(results, &match?({:error, _}, &1))

    Mix.shell().info("""

    ================================================================
    MISSION COMPLETE
    ================================================================
    Total Processed: #{total}
    Successful: #{successful}
    Failed: #{failed}
    Success Rate: #{Float.round(successful / total * 100, 1)}%
    ================================================================
    """)
  end

  defp create_single_issue(category, file, name, desc, delay_ms) do
    title = "[OSINT] Implement #{name} Adapter Testing & Verification"
    body = generate_issue_body(category, file, name, desc)
    labels = "osint,adapter,#{category},testing,3nl,automation"

    Mix.shell().info("Creating: #{name}...")

    case api_post("/issues", %{
           title: title,
           description: body,
           labels: labels
         }) do
      {:ok, issue} ->
        iid = issue["iid"]
        Mix.shell().info("  Created ##{iid}: #{name}")
        # Rate limiting for GitLab API
        receive do
        after
          delay_ms -> :ok
        end

        {:ok, iid}

      {:error, reason} ->
        Mix.shell().error("  FAILED: #{name} - #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # 3NL ISSUE TEMPLATE
  # ============================================================================

  defp generate_issue_body(category, file, name, desc) do
    module_path = get_module_path(category, file)

    """
    ## Overview

    **Adapter**: #{name}
    **Category**: #{category |> Atom.to_string() |> String.upcase()}
    **Description**: #{desc}
    **Module**: `#{module_path}`

    ---

    ## 3NL Framework Integration

    This issue implements the Three-Layer Neural Learning (3NL) framework for adapter validation:

    ### L1: Logic Layer (Prolog-based Validation)

    ```prolog
    % Validation rules for #{file} adapter
    valid_adapter(#{file}) :-
        implements_behaviour(#{file}, 'PrismaticOsintCore.Behaviours.Source'),
        has_health_check(#{file}),
        has_rate_limiting(#{file}),
        has_error_handling(#{file}).

    % Token/credential verification
    credentials_valid(#{file}) :-
        env_var_set('#{String.upcase(file)}_API_KEY'),
        api_accessible(#{file}).

    % Response validation
    response_valid(#{file}, Response) :-
        is_map(Response),
        has_required_fields(Response, [id, data, timestamp]).
    ```

    ### L2: Neural Layer (Pattern Recognition)

    - **Anomaly Detection**: Monitor response patterns for deviations
    - **Performance Profiling**: Track latency distributions
    - **Error Pattern Recognition**: Identify recurring failure modes
    - **Rate Limit Prediction**: Predict approaching limits

    ### L3: Linguistic Layer (NLP Processing)

    - **Entity Extraction**: Parse response data for entities
    - **Classification**: Categorize response types
    - **Confidence Scoring**: Calculate result reliability
    - **Cross-reference**: Link entities across sources

    ---

    ## Implementation Checklist

    ### Phase 1: Core Implementation (Required)

    - [ ] Verify adapter implements `PrismaticOsintCore.Behaviours.Source`
    - [ ] Confirm `search/2` callback implementation
    - [ ] Confirm `get_details/2` callback implementation
    - [ ] Confirm `health_check/0` callback implementation
    - [ ] Confirm `rate_limit_info/0` callback implementation

    ### Phase 2: Token/Account Setup

    - [ ] Document required environment variables
    - [ ] Create account setup guide (if applicable)
    - [ ] Verify API key/token format validation
    - [ ] Test authentication flow
    - [ ] Document rate limits and quotas

    ### Phase 3: Testing Framework

    - [ ] Create unit tests (`test/#{file}_test.exs`)
    - [ ] Create integration tests with live API (optional, behind flag)
    - [ ] Add property-based tests for response parsing
    - [ ] Implement mock responses for CI/CD
    - [ ] Add telemetry assertions

    ### Phase 4: 3NL Validation

    - [ ] L1: Add Prolog validation rules
    - [ ] L2: Implement pattern monitoring
    - [ ] L3: Add entity extraction tests
    - [ ] Trinity Gate: All 3 layers passing

    ---

    ## Environment Variables

    ```bash
    # Required for #{name}
    export #{String.upcase(file)}_API_KEY="***REMOVED***"
    # Optional configuration
    export #{String.upcase(file)}_BASE_URL="https://api.example.com"
    export #{String.upcase(file)}_TIMEOUT_MS="30000"
    ```

    ---

    ## Testing Commands

    ```bash
    # Run adapter-specific tests
    mix test apps/prismatic_osint_sources/test/adapters/#{category}/#{file}_test.exs

    # Run with live API (requires credentials)
    OSINT_LIVE_TESTS=true mix test apps/prismatic_osint_sources/test/adapters/#{category}/#{file}_test.exs

    # Health check
    mix osint.health_check #{file}

    # Rate limit status
    mix osint.rate_limit #{file}
    ```

    ---

    ## Acceptance Criteria

    - [ ] All unit tests passing
    - [ ] Health check returns `:ok`
    - [ ] Rate limiting properly enforced
    - [ ] Error handling covers all edge cases
    - [ ] Documentation complete
    - [ ] 3NL Trinity Gate validation passes

    ---

    ## Related

    - Parent Epic: OSINT Adapter Modernization
    - Dependencies: `prismatic_osint_core`, `prismatic_osint_sources`
    - Documentation: `apps/prismatic_osint_sources/CLAUDE.md`

    ---

    **Generated by ARCHER SUPREME Mission**
    *3NL Framework Integration - NO MERCY, NO DOUBTS*
    """
  end

  defp get_module_path(:czech, file),
    do: "PrismaticOsintSources.Adapters.Czech.#{Macro.camelize(file)}"

  defp get_module_path(:global, file),
    do: "PrismaticOsintSources.Adapters.Global.#{Macro.camelize(file)}"

  defp get_module_path(:eu, file),
    do: "PrismaticOsintSources.Adapters.EU.#{Macro.camelize(file)}"

  defp get_module_path(:uk, file),
    do: "PrismaticOsintSources.Adapters.UK.#{Macro.camelize(file)}"

  defp get_module_path(:us, file),
    do: "PrismaticOsintSources.Adapters.US.#{Macro.camelize(file)}"

  defp get_module_path(:sanctions, file),
    do: "PrismaticOsintSources.Adapters.Sanctions.#{Macro.camelize(file)}"

  defp get_module_path(:universal, file),
    do: "PrismaticOsintSources.Adapters.Universal.#{Macro.camelize(file)}"

  # ============================================================================
  # INVENTORY
  # ============================================================================

  defp show_inventory do
    Mix.shell().info("""

    ================================================================
    OSINT ADAPTER INVENTORY
    ================================================================
    """)

    total = 0

    Enum.reduce(@adapter_categories, total, fn {category, adapters}, acc ->
      count = length(adapters)
      flag = get_category_flag(category)

      Mix.shell().info("#{flag} #{String.upcase(Atom.to_string(category))} (#{count})")

      Enum.each(adapters, fn {_file, name, desc} ->
        Mix.shell().info("   - #{name}: #{desc}")
      end)

      Mix.shell().info("")
      acc + count
    end)
    |> tap(fn total ->
      Mix.shell().info("================================================================")
      Mix.shell().info("TOTAL ADAPTERS: #{total}")
      Mix.shell().info("================================================================")
    end)
  end

  defp get_category_flag(:czech), do: "[CZ]"
  defp get_category_flag(:global), do: "[GLOBAL]"
  defp get_category_flag(:eu), do: "[EU]"
  defp get_category_flag(:uk), do: "[UK]"
  defp get_category_flag(:us), do: "[US]"
  defp get_category_flag(:sanctions), do: "[SANCTIONS]"
  defp get_category_flag(:universal), do: "[UNIVERSAL]"

  # ============================================================================
  # STATUS CHECK
  # ============================================================================

  defp check_status do
    Mix.shell().info("""

    ================================================================
    OSINT ADAPTER IMPLEMENTATION STATUS
    ================================================================
    """)

    base_path = Path.join(File.cwd!(), @adapters_base_path)

    Enum.each(@adapter_categories, fn {category, adapters} ->
      category_path = Path.join(base_path, Atom.to_string(category))

      Mix.shell().info(
        "\n#{get_category_flag(category)} #{String.upcase(Atom.to_string(category))}"
      )

      Enum.each(adapters, fn {file, name, _desc} ->
        file_path = Path.join(category_path, "#{file}.ex")

        status =
          if File.exists?(file_path) do
            # Check for behaviour implementation
            content = File.read!(file_path)

            cond do
              String.contains?(content, "@behaviour PrismaticOsintCore.Behaviours.Source") ->
                "[OK]"

              String.contains?(content, "defmodule") ->
                "[PARTIAL]"

              true ->
                "[STUB]"
            end
          else
            "[MISSING]"
          end

        Mix.shell().info("  #{status} #{name}")
      end)
    end)

    Mix.shell().info("")
  end

  # ============================================================================
  # API HELPERS
  # ============================================================================

  defp api_post(path, body) do
    url = api_base() <> path
    headers = build_headers()

    case Req.post(url, headers: headers, json: body) do
      {:ok, %{status: status, body: resp}} when status in [200, 201] -> {:ok, resp}
      {:ok, %{status: status, body: resp}} -> {:error, {status, resp}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp api_base do
    project_id = System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform"
    encoded_project = URI.encode_www_form(project_id)
    "https://gitlab.com/api/v4/projects/#{encoded_project}"
  end

  defp build_headers do
    token = System.get_env("GITLAB_TOKEN")

    unless token do
      Mix.shell().error("Error: GITLAB_TOKEN environment variable not set")
      System.halt(1)
    end

    [
      {"Content-Type", "application/json"},
      {"PRIVATE-TOKEN", token}
    ]
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
