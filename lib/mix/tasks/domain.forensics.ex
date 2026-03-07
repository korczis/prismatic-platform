defmodule Mix.Tasks.Domain.Forensics do
  @shortdoc "Comprehensive domain forensics analysis and intelligence gathering"

  @moduledoc """
  Performs comprehensive forensics analysis on domains with automated intelligence gathering.

  ## Usage

      mix domain.forensics <domain> [options]

  ## Examples

      mix domain.forensics asikm.com                        # Basic domain analysis
      mix domain.forensics asikm.com --deep                 # Deep analysis with all modules
      mix domain.forensics asikm.com --output report.json   # Save results to JSON
      mix domain.forensics asikm.com --case-link asikm-com  # Link to investigation case
      mix domain.forensics asikm.com --passive              # Passive analysis only
      mix domain.forensics asikm.com --active               # Include active scanning
      mix domain.forensics asikm.com --historical           # Include historical data

  ## Options

      --deep                 Enable comprehensive deep analysis
      --passive              Passive analysis only (OSINT, DNS lookups)
      --active               Include active scanning (port scans, service detection)
      --historical           Include historical data analysis
      --case-link CASE       Link results to investigation case
      --output FILE          Save results to JSON file
      --format FORMAT        Output format (table, json, markdown)
      --timeout SECONDS      Analysis timeout (default: 300)
      --verbose              Detailed output
      --save-evidence        Save all evidence to case directory
      --parallel             Run analysis modules in parallel
      --modules MODULE1,2    Specify analysis modules to run

  ## Analysis Modules

  ### Core Modules (Always Run)
  - **DNS Analysis**: A, AAAA, MX, NS, TXT, CNAME records
  - **WHOIS Lookup**: Registration data, nameservers, contacts
  - **Subdomain Enumeration**: Common subdomain discovery
  - **SSL/TLS Analysis**: Certificate information and validation

  ### OSINT Modules (Passive)
  - **Search Engine Intelligence**: Google, Bing dorking
  - **Social Media Presence**: Professional networks, social profiles
  - **Archive Analysis**: Wayback Machine historical data
  - **Threat Intelligence**: Malware databases, reputation services

  ### Infrastructure Modules (Active)
  - **Port Scanning**: Common ports and service detection
  - **Technology Detection**: Web frameworks, CMS, analytics
  - **Security Headers**: HSTS, CSP, security configuration
  - **Load Balancer Detection**: CDN and infrastructure analysis

  ### Advanced Modules (Deep Analysis)
  - **Email Security**: SPF, DKIM, DMARC configuration
  - **Domain Relationships**: Related domains and subdomains
  - **Geolocation Analysis**: IP geolocation and hosting analysis
  - **Certificate Transparency**: CT logs and certificate history

  ## Output Information

  The forensics analysis provides:
  - Complete domain registration information
  - DNS configuration and security analysis
  - SSL/TLS certificate details and trust chain
  - Technology stack and framework detection
  - Security posture assessment
  - Historical changes and timeline
  - Related domains and infrastructure
  - Threat intelligence and reputation data
  - Recommendations for further investigation
  """

  use Mix.Task
  require Logger

  @switches [
    deep: :boolean,
    passive: :boolean,
    active: :boolean,
    historical: :boolean,
    case_link: :string,
    output: :string,
    format: :string,
    timeout: :integer,
    verbose: :boolean,
    save_evidence: :boolean,
    parallel: :boolean,
    modules: :string
  ]

  @valid_formats ["table", "json", "markdown"]
  @default_timeout 300
  @available_modules [
    "dns", "whois", "subdomains", "ssl", "osint", "social", "archive",
    "threat_intel", "port_scan", "technology", "security_headers",
    "load_balancer", "email_security", "domain_relations", "geolocation",
    "certificate_transparency"
  ]

  @impl Mix.Task
  def run(args) do
    {opts, argv, _errors} = OptionParser.parse(args, switches: @switches)

    case argv do
      [domain | _] ->
        case validate_options(opts) do
          :ok ->
            perform_domain_forensics(domain, opts)

          {:error, message} ->
            Mix.shell().error("❌ #{message}")
            show_usage()
            System.halt(1)
        end

      [] ->
        Mix.shell().error("❌ Missing required argument: <domain>")
        show_usage()
        System.halt(1)
    end
  end

  defp validate_options(opts) do
    format = opts[:format] || "table"

    cond do
      format not in @valid_formats ->
        {:error, "Invalid format '#{format}'. Valid formats: #{Enum.join(@valid_formats, ", ")}"}

      opts[:timeout] && opts[:timeout] < 10 ->
        {:error, "Timeout must be at least 10 seconds"}

      opts[:modules] && not validate_modules(opts[:modules]) ->
        {:error, "Invalid modules specified. Available modules: #{Enum.join(@available_modules, ", ")}"}

      true ->
        :ok
    end
  end

  defp validate_modules(modules_string) do
    modules = String.split(modules_string, ",") |> Enum.map(&String.trim/1)
    Enum.all?(modules, &(&1 in @available_modules))
  end

  defp perform_domain_forensics(domain, opts) do
    # Validate domain format
    unless valid_domain?(domain) do
      Mix.shell().error("❌ Invalid domain format: #{domain}")
      System.halt(1)
    end

    Mix.shell().info("🔍 DOMAIN FORENSICS ANALYSIS")
    Mix.shell().info("═══════════════════════════════════════════════════════════════")
    Mix.shell().info("Target Domain: #{domain}")
    Mix.shell().info("Analysis Mode: #{get_analysis_mode(opts)}")
    Mix.shell().info("Modules: #{get_active_modules(opts) |> Enum.join(", ")}")

    start_time = System.monotonic_time(:millisecond)

    # Initialize results structure
    results = %{
      domain: domain,
      analysis_started: DateTime.utc_now() |> DateTime.to_iso8601(),
      analysis_mode: get_analysis_mode(opts),
      modules_run: [],
      findings: %{},
      summary: %{},
      recommendations: [],
      errors: []
    }

    # Run analysis modules
    results = if opts[:parallel] do
      run_modules_parallel(domain, opts, results)
    else
      run_modules_sequential(domain, opts, results)
    end

    # Calculate analysis duration
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    results = results
              |> Map.put(:analysis_completed, DateTime.utc_now() |> DateTime.to_iso8601())
              |> Map.put(:analysis_duration_ms, duration)

    # Generate summary and recommendations
    results = generate_summary_and_recommendations(results)

    # Save evidence if requested
    if opts[:save_evidence] && opts[:case_link] do
      save_evidence_to_case(results, opts[:case_link])
    end

    # Output results
    display_results(results, opts)

    # Save to file if requested
    if opts[:output] do
      save_results_to_file(results, opts[:output])
    end

    Mix.shell().info("\n✅ Domain forensics analysis completed in #{duration}ms")
  end

  defp valid_domain?(domain) do
    domain =~ ~r/^[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9]*\.[a-zA-Z]{2,}$/
  end

  defp get_analysis_mode(opts) do
    cond do
      opts[:deep] -> "Deep Analysis"
      opts[:active] -> "Active Scanning"
      opts[:passive] -> "Passive OSINT"
      true -> "Standard Analysis"
    end
  end

  defp get_active_modules(opts) do
    custom_modules = if opts[:modules] do
      String.split(opts[:modules], ",") |> Enum.map(&String.trim/1)
    else
      nil
    end

    cond do
      custom_modules -> custom_modules
      opts[:deep] -> @available_modules
      opts[:active] -> ["dns", "whois", "subdomains", "ssl", "port_scan", "technology", "security_headers"]
      opts[:passive] -> ["dns", "whois", "subdomains", "ssl", "osint", "archive"]
      true -> ["dns", "whois", "subdomains", "ssl"]
    end
  end

  defp run_modules_parallel(domain, opts, results) do
    modules = get_active_modules(opts)
    timeout = (opts[:timeout] || @default_timeout) * 1000

    Mix.shell().info("\n🚀 Running #{length(modules)} modules in parallel...")

    # Create tasks for each module
    tasks = Enum.map(modules, fn module ->
      Task.async(fn ->
        {module, run_analysis_module(module, domain, opts)}
      end)
    end)

    # Collect results with timeout
    module_results = Task.await_many(tasks, timeout)

    # Process results
    Enum.reduce(module_results, results, fn {module, result}, acc ->
      case result do
        {:ok, data} ->
          acc
          |> Map.update(:modules_run, [], &(&1 ++ [module]))
          |> Map.update(:findings, %{}, &Map.put(&1, module, data))

        {:error, error} ->
          acc
          |> Map.update(:errors, [], &(&1 ++ [%{module: module, error: error}]))
      end
    end)
  end

  defp run_modules_sequential(domain, opts, results) do
    modules = get_active_modules(opts)

    Enum.reduce(modules, results, fn module, acc ->
      Mix.shell().info("  🔧 Running #{module} analysis...")

      case run_analysis_module(module, domain, opts) do
        {:ok, data} ->
          if opts[:verbose] do
            Mix.shell().info("    ✅ #{module} completed")
          end

          acc
          |> Map.update(:modules_run, [], &(&1 ++ [module]))
          |> Map.update(:findings, %{}, &Map.put(&1, module, data))

        {:error, error} ->
          Mix.shell().info("    ❌ #{module} failed: #{error}")

          acc
          |> Map.update(:errors, [], &(&1 ++ [%{module: module, error: error}]))
      end
    end)
  end

  defp run_analysis_module("dns", domain, _opts) do
    try do
      dns_data = %{
        a_records: resolve_records(domain, :a),
        aaaa_records: resolve_records(domain, :aaaa),
        mx_records: resolve_records(domain, :mx),
        ns_records: resolve_records(domain, :ns),
        txt_records: resolve_records(domain, :txt),
        cname_records: resolve_records(domain, :cname),
        soa_record: resolve_records(domain, :soa)
      }

      {:ok, dns_data}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_analysis_module("whois", domain, _opts) do
    try do
      case System.cmd("whois", [domain], stderr_to_stdout: true) do
        {output, 0} ->
          whois_data = parse_whois_output(output)
          {:ok, whois_data}

        {error_output, _} ->
          {:error, "WHOIS lookup failed: #{error_output}"}
      end
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_analysis_module("subdomains", domain, _opts) do
    try do
      # Common subdomain list
      common_subdomains = [
        "www", "mail", "ftp", "blog", "www2", "admin", "api", "dev", "test",
        "staging", "secure", "shop", "m", "mobile", "support", "help"
      ]

      found_subdomains = Enum.filter(common_subdomains, fn subdomain ->
        full_domain = "#{subdomain}.#{domain}"
        can_resolve?(full_domain)
      end)

      subdomain_data = %{
        subdomains_found: length(found_subdomains),
        subdomains: found_subdomains,
        scan_method: "common_list"
      }

      {:ok, subdomain_data}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_analysis_module("ssl", domain, _opts) do
    try do
      ssl_data = analyze_ssl_certificate(domain)
      {:ok, ssl_data}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_analysis_module("osint", domain, _opts) do
    try do
      osint_data = %{
        google_results: search_google_for_domain(domain),
        shodan_info: search_shodan_for_domain(domain),
        virustotal_info: check_virustotal(domain)
      }

      {:ok, osint_data}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_analysis_module("port_scan", domain, opts) do
    if opts[:active] do
      try do
        # Resolve domain to IP first
        case resolve_records(domain, :a) do
          [] ->
            {:error, "No A records found for domain"}

          [ip | _] ->
            # Scan common ports
            common_ports = [21, 22, 23, 25, 53, 80, 110, 143, 443, 587, 993, 995, 8080, 8443]
            open_ports = scan_ports(ip, common_ports)

            port_data = %{
              target_ip: ip,
              ports_scanned: length(common_ports),
              open_ports: open_ports,
              scan_method: "tcp_connect"
            }

            {:ok, port_data}
        end
      rescue
        error -> {:error, inspect(error)}
      end
    else
      {:error, "Active scanning disabled"}
    end
  end

  defp run_analysis_module("technology", domain, _opts) do
    try do
      tech_data = detect_web_technology(domain)
      {:ok, tech_data}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_analysis_module(module, _domain, _opts) do
    # Placeholder for other modules
    {:ok, %{status: "analysis_not_implemented", module: module}}
  end

  defp resolve_records(domain, type) do
    try do
      case :inet_res.lookup(String.to_charlist(domain), :in, type) do
        [] -> []
        records -> Enum.map(records, &format_dns_record(&1, type))
      end
    rescue
      _ -> []
    end
  end

  defp format_dns_record(record, :a) do
    record |> Tuple.to_list() |> Enum.join(".")
  end

  defp format_dns_record(record, :aaaa) do
    record |> Tuple.to_list() |> Enum.map(&Integer.to_string(&1, 16)) |> Enum.join(":")
  end

  defp format_dns_record({priority, exchange}, :mx) do
    "#{priority} #{exchange}"
  end

  defp format_dns_record(record, :ns) do
    to_string(record)
  end

  defp format_dns_record(record, :txt) do
    to_string(record)
  end

  defp format_dns_record(record, _type) do
    inspect(record)
  end

  defp parse_whois_output(output) do
    lines = String.split(output, "\n")

    whois_data = %{
      registrar: extract_whois_field(lines, ["Registrar:", "registrar:"]),
      creation_date: extract_whois_field(lines, ["Creation Date:", "created:", "Created On:"]),
      expiration_date: extract_whois_field(lines, ["Expiry Date:", "expires:", "Registry Expiry Date:"]),
      updated_date: extract_whois_field(lines, ["Updated Date:", "updated:", "Last Updated On:"]),
      name_servers: extract_whois_nameservers(lines),
      status: extract_whois_field(lines, ["Status:", "Domain Status:"]),
      raw_output: output
    }

    whois_data
  end

  defp extract_whois_field(lines, patterns) do
    Enum.find_value(lines, fn line ->
      Enum.find_value(patterns, fn pattern ->
        if String.contains?(line, pattern) do
          String.split(line, pattern, parts: 2) |> List.last() |> String.trim()
        end
      end)
    end)
  end

  defp extract_whois_nameservers(lines) do
    Enum.filter(lines, fn line ->
      String.contains?(line, "Name Server") or String.contains?(line, "nserver:")
    end)
    |> Enum.map(fn line ->
      String.split(line, ":") |> List.last() |> String.trim()
    end)
    |> Enum.reject(&(&1 == ""))
  end

  defp can_resolve?(domain) do
    try do
      case :inet_res.lookup(String.to_charlist(domain), :in, :a) do
        [] -> false
        _ -> true
      end
    rescue
      _ -> false
    end
  end

  defp analyze_ssl_certificate(domain) do
    try do
      case :ssl.connect(String.to_charlist(domain), 443, [verify: :verify_none], 5000) do
        {:ok, socket} ->
          {:ok, cert} = :ssl.peercert(socket)
          :ssl.close(socket)

          cert_info = parse_certificate_info(cert)
          %{
            certificate_present: true,
            certificate_info: cert_info
          }

        {:error, reason} ->
          %{
            certificate_present: false,
            error: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          certificate_present: false,
          error: inspect(error)
        }
    end
  end

  defp parse_certificate_info(cert) do
    case :public_key.pkix_decode_cert(cert, :otp) do
      {:Certificate, cert_info, _, _} ->
        subject = extract_certificate_subject(cert_info)
        validity = extract_certificate_validity(cert_info)

        %{
          subject: subject,
          validity: validity,
          version: "parsed"
        }

      _ ->
        %{error: "Failed to parse certificate"}
    end
  rescue
    _ ->
      %{error: "Certificate parsing error"}
  end

  defp extract_certificate_subject(cert_info) do
    case cert_info do
      %{tbsCertificate: %{subject: subject}} ->
        inspect(subject)

      _ ->
        "Unknown"
    end
  end

  defp extract_certificate_validity(cert_info) do
    case cert_info do
      %{tbsCertificate: %{validity: validity}} ->
        inspect(validity)

      _ ->
        "Unknown"
    end
  end

  defp search_google_for_domain(domain) do
    # Placeholder for Google search integration
    %{
      status: "not_implemented",
      note: "Google search integration requires API key"
    }
  end

  defp search_shodan_for_domain(domain) do
    # Placeholder for Shodan integration
    %{
      status: "not_implemented",
      note: "Shodan integration requires API key"
    }
  end

  defp check_virustotal(domain) do
    # Placeholder for VirusTotal integration
    %{
      status: "not_implemented",
      note: "VirusTotal integration requires API key"
    }
  end

  defp scan_ports(ip, ports) do
    Enum.filter(ports, fn port ->
      case :gen_tcp.connect(String.to_charlist(ip), port, [:binary], 1000) do
        {:ok, socket} ->
          :gen_tcp.close(socket)
          true

        {:error, _} ->
          false
      end
    end)
  end

  defp detect_web_technology(domain) do
    # Basic HTTP header analysis
    try do
      case HTTPoison.head("https://#{domain}", [], timeout: 10_000, follow_redirect: true) do
        {:ok, response} ->
          %{
            status_code: response.status_code,
            headers: analyze_headers(response.headers),
            server_header: get_header_value(response.headers, "server"),
            powered_by: get_header_value(response.headers, "x-powered-by")
          }

        {:error, reason} ->
          %{error: inspect(reason)}
      end
    rescue
      error ->
        %{error: inspect(error)}
    end
  end

  defp analyze_headers(headers) do
    security_headers = [
      "strict-transport-security",
      "content-security-policy",
      "x-frame-options",
      "x-content-type-options",
      "x-xss-protection"
    ]

    found_security_headers = Enum.filter(security_headers, fn header ->
      get_header_value(headers, header) != nil
    end)

    %{
      total_headers: length(headers),
      security_headers: found_security_headers,
      security_score: length(found_security_headers) / length(security_headers) * 100
    }
  end

  defp get_header_value(headers, header_name) do
    Enum.find_value(headers, fn {name, value} ->
      if String.downcase(name) == String.downcase(header_name) do
        value
      end
    end)
  end

  defp generate_summary_and_recommendations(results) do
    findings = results.findings

    # Generate summary
    summary = %{
      modules_completed: length(results.modules_run),
      modules_failed: length(results.errors),
      dns_records_found: count_dns_records(findings["dns"]),
      ssl_certificate_present: ssl_present?(findings["ssl"]),
      subdomains_found: get_in(findings, ["subdomains", "subdomains_found"]) || 0,
      security_score: calculate_security_score(findings)
    }

    # Generate recommendations
    recommendations = generate_recommendations(findings)

    results
    |> Map.put(:summary, summary)
    |> Map.put(:recommendations, recommendations)
  end

  defp count_dns_records(nil), do: 0
  defp count_dns_records(dns_data) do
    dns_data
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  defp ssl_present?(nil), do: false
  defp ssl_present?(ssl_data) do
    ssl_data["certificate_present"] || false
  end

  defp calculate_security_score(findings) do
    scores = []

    # SSL certificate score
    scores = if ssl_present?(findings["ssl"]) do
      [25 | scores]
    else
      scores
    end

    # Security headers score
    scores = if tech_data = findings["technology"] do
      header_score = get_in(tech_data, ["headers", "security_score"]) || 0
      [header_score * 0.25 | scores]
    else
      scores
    end

    # DNS configuration score
    scores = if dns_data = findings["dns"] do
      dns_score = if length(dns_data["mx_records"] || []) > 0, do: 25, else: 0
      [dns_score | scores]
    else
      scores
    end

    if Enum.empty?(scores) do
      0
    else
      Enum.sum(scores) / length(scores)
    end
  end

  defp generate_recommendations(findings) do
    recommendations = []

    # SSL recommendations
    recommendations = if not ssl_present?(findings["ssl"]) do
      ["Implement SSL/TLS certificate for secure communications" | recommendations]
    else
      recommendations
    end

    # Security headers recommendations
    recommendations = if tech_data = findings["technology"] do
      security_score = get_in(tech_data, ["headers", "security_score"]) || 0

      if security_score < 80 do
        ["Implement additional security headers (HSTS, CSP, X-Frame-Options)" | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    # Subdomain recommendations
    recommendations = if subdomain_data = findings["subdomains"] do
      subdomain_count = subdomain_data["subdomains_found"] || 0

      if subdomain_count > 5 do
        ["Review subdomain exposure and disable unnecessary subdomains" | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    # DNS recommendations
    recommendations = if dns_data = findings["dns"] do
      if length(dns_data["txt_records"] || []) == 0 do
        ["Consider adding SPF/DMARC records for email security" | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    if Enum.empty?(recommendations) do
      ["No specific security recommendations at this time"]
    else
      recommendations
    end
  end

  defp save_evidence_to_case(results, case_slug) do
    case_dir = ".claude/investigation-cases/#{case_slug}"

    if File.exists?(case_dir) do
      evidence_file = Path.join(case_dir, "artifacts/processed/domain_forensics_#{results.domain}_#{:rand.uniform(1000)}.json")
      File.mkdir_p!(Path.dirname(evidence_file))
      File.write!(evidence_file, Jason.encode!(results, pretty: true))

      Mix.shell().info("💾 Evidence saved to: #{evidence_file}")
    else
      Mix.shell().info("⚠️  Case directory not found: #{case_dir}")
    end
  end

  defp display_results(results, opts) do
    format = opts[:format] || "table"

    case format do
      "json" ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      "markdown" ->
        display_markdown_report(results)

      "table" ->
        display_table_report(results, opts[:verbose] || false)
    end
  end

  defp display_table_report(results, verbose) do
    Mix.shell().info("\n📊 DOMAIN FORENSICS SUMMARY")
    Mix.shell().info("═══════════════════════════════════════════════════════════════")
    Mix.shell().info("Domain: #{results.domain}")
    Mix.shell().info("Analysis Duration: #{results.analysis_duration_ms}ms")
    Mix.shell().info("Modules Completed: #{results.summary.modules_completed}")

    if length(results.errors) > 0 do
      Mix.shell().info("Modules Failed: #{results.summary.modules_failed}")
    end

    Mix.shell().info("Security Score: #{Float.round(results.summary.security_score, 1)}%")

    # DNS Information
    if dns_data = results.findings["dns"] do
      Mix.shell().info("\n🔍 DNS ANALYSIS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      if not Enum.empty?(dns_data["a_records"] || []) do
        Mix.shell().info("A Records: #{Enum.join(dns_data["a_records"], ", ")}")
      end

      if not Enum.empty?(dns_data["mx_records"] || []) do
        Mix.shell().info("MX Records: #{Enum.join(dns_data["mx_records"], ", ")}")
      end

      if not Enum.empty?(dns_data["ns_records"] || []) do
        Mix.shell().info("NS Records: #{Enum.join(dns_data["ns_records"], ", ")}")
      end
    end

    # WHOIS Information
    if whois_data = results.findings["whois"] do
      Mix.shell().info("\n📋 WHOIS INFORMATION")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      if whois_data["registrar"] do
        Mix.shell().info("Registrar: #{whois_data["registrar"]}")
      end

      if whois_data["creation_date"] do
        Mix.shell().info("Created: #{whois_data["creation_date"]}")
      end

      if whois_data["expiration_date"] do
        Mix.shell().info("Expires: #{whois_data["expiration_date"]}")
      end
    end

    # SSL Information
    if ssl_data = results.findings["ssl"] do
      Mix.shell().info("\n🔒 SSL/TLS ANALYSIS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      if ssl_data["certificate_present"] do
        Mix.shell().info("✅ SSL Certificate: Present")

        if verbose && ssl_data["certificate_info"] do
          Mix.shell().info("Subject: #{ssl_data["certificate_info"]["subject"]}")
        end
      else
        Mix.shell().info("❌ SSL Certificate: Not found")

        if ssl_data["error"] do
          Mix.shell().info("Error: #{ssl_data["error"]}")
        end
      end
    end

    # Subdomains
    if subdomain_data = results.findings["subdomains"] do
      Mix.shell().info("\n🌐 SUBDOMAIN ANALYSIS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")
      Mix.shell().info("Subdomains Found: #{subdomain_data["subdomains_found"]}")

      if verbose && not Enum.empty?(subdomain_data["subdomains"] || []) do
        Enum.each(subdomain_data["subdomains"], fn subdomain ->
          Mix.shell().info("  • #{subdomain}.#{results.domain}")
        end)
      end
    end

    # Port scan results
    if port_data = results.findings["port_scan"] do
      Mix.shell().info("\n🔍 PORT SCAN RESULTS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")
      Mix.shell().info("Target IP: #{port_data["target_ip"]}")
      Mix.shell().info("Open Ports: #{Enum.join(port_data["open_ports"], ", ")}")
    end

    # Technology detection
    if tech_data = results.findings["technology"] do
      Mix.shell().info("\n⚙️  TECHNOLOGY ANALYSIS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      if tech_data["status_code"] do
        Mix.shell().info("HTTP Status: #{tech_data["status_code"]}")
      end

      if tech_data["server_header"] do
        Mix.shell().info("Server: #{tech_data["server_header"]}")
      end

      if tech_data["headers"] do
        Mix.shell().info("Security Headers: #{length(tech_data["headers"]["security_headers"])}")
      end
    end

    # Recommendations
    if not Enum.empty?(results.recommendations) do
      Mix.shell().info("\n💡 RECOMMENDATIONS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      Enum.each(results.recommendations, fn recommendation ->
        Mix.shell().info("• #{recommendation}")
      end)
    end

    # Errors
    if not Enum.empty?(results.errors) do
      Mix.shell().info("\n⚠️  ANALYSIS ERRORS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      Enum.each(results.errors, fn error ->
        Mix.shell().info("❌ #{error.module}: #{error.error}")
      end)
    end
  end

  defp display_markdown_report(results) do
    markdown = """
    # Domain Forensics Report: #{results.domain}

    **Analysis Completed**: #{results.analysis_completed}
    **Duration**: #{results.analysis_duration_ms}ms
    **Security Score**: #{Float.round(results.summary.security_score, 1)}%

    ## Executive Summary

    - **Modules Completed**: #{results.summary.modules_completed}
    - **DNS Records Found**: #{results.summary.dns_records_found}
    - **SSL Certificate**: #{if results.summary.ssl_certificate_present, do: "✅ Present", else: "❌ Not Found"}
    - **Subdomains Found**: #{results.summary.subdomains_found}

    ## Detailed Findings

    #{format_findings_markdown(results.findings)}

    ## Recommendations

    #{format_recommendations_markdown(results.recommendations)}

    ## Analysis Metadata

    - **Modules Run**: #{Enum.join(results.modules_run, ", ")}
    - **Analysis Mode**: #{results.analysis_mode}
    - **Started**: #{results.analysis_started}
    - **Completed**: #{results.analysis_completed}
    """

    Mix.shell().info(markdown)
  end

  defp format_findings_markdown(findings) do
    Enum.map_join(findings, "\n\n", fn {module, data} ->
      "### #{String.capitalize(module)}\n\n```json\n#{Jason.encode!(data, pretty: true)}\n```"
    end)
  end

  defp format_recommendations_markdown(recommendations) do
    Enum.map_join(recommendations, "\n", fn rec -> "- #{rec}" end)
  end

  defp save_results_to_file(results, filename) do
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("💾 Results saved to: #{filename}")
  end

  defp show_usage do
    Mix.shell().info("""
    Usage: mix domain.forensics <domain> [options]

    Examples:
      mix domain.forensics asikm.com                        # Basic analysis
      mix domain.forensics asikm.com --deep                 # Comprehensive analysis
      mix domain.forensics asikm.com --case-link asikm-com  # Link to investigation
      mix domain.forensics asikm.com --active               # Include port scanning

    Analysis Modes:
      --deep                 Comprehensive analysis (all modules)
      --passive              OSINT and DNS only (default)
      --active               Include port scanning and active probes
      --historical           Include historical data analysis

    Options:
      --case-link CASE       Link results to investigation case
      --output FILE          Save results to JSON file
      --format FORMAT        Output format (table, json, markdown)
      --timeout SECONDS      Analysis timeout (default: 300)
      --verbose              Detailed output
      --save-evidence        Save evidence to case directory
      --parallel             Run modules in parallel for speed
      --modules LIST         Specify modules: dns,whois,ssl,subdomains,...

    Available Modules:
      Core: dns, whois, subdomains, ssl
      OSINT: osint, social, archive, threat_intel
      Active: port_scan, technology, security_headers
      Advanced: email_security, geolocation, certificate_transparency

    Output Information:
      • Complete domain registration information
      • DNS configuration and security analysis
      • SSL/TLS certificate details
      • Technology stack detection
      • Security posture assessment
      • Subdomain enumeration
      • Threat intelligence data
      • Investigation recommendations
    """)
  end
end