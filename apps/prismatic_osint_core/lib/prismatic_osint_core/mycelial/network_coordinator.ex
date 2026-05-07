# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintCore.Mycelial.NetworkCoordinator do
  @moduledoc """
  Mycelial Network OSINT Coordinator.

  Coordinates network-level OSINT operations including port scanning,
  service detection, DNS reconnaissance, and result correlation.
  All operations are for **authorized defensive security analysis only**.

  ## Responsibilities

  - Coordinate multi-target network scans with prioritization
  - Merge results from multiple scanning sources
  - Prioritize targets based on risk indicators
  - Correlate findings across network services

  ## Design

  Pure functional module -- no GenServer state. All functions accept
  data structures and return transformed results. Integrates with
  `PrismaticOsintCore.Mycelial.Hub` for publishing results to the
  mycelial network.

  ## Scan Types

  - `:port_scan` - TCP/UDP port enumeration
  - `:service_detection` - Service version fingerprinting
  - `:dns_recon` - DNS record enumeration and zone analysis
  - `:ssl_analysis` - Certificate and TLS configuration review
  - `:whois_lookup` - Domain/IP registration data
  - `:banner_grab` - Service banner collection

  ## Usage

      # Coordinate a network scan
      {:ok, results} = NetworkCoordinator.coordinate_scan(targets, opts)

      # Merge results from multiple sources
      {:ok, merged} = NetworkCoordinator.merge_results(scan_a, scan_b)

      # Prioritize targets for further investigation
      {:ok, prioritized} = NetworkCoordinator.prioritize_targets(targets, opts)

      # Correlate findings across services
      {:ok, correlated} = NetworkCoordinator.correlate_findings(findings, opts)
  """

  require Logger

  @type target :: %{
          host: String.t(),
          ip: String.t() | nil,
          ports: [non_neg_integer()] | nil,
          protocol: :tcp | :udp | :both,
          metadata: map()
        }

  @type scan_result :: %{
          target: target(),
          scan_type: scan_type(),
          findings: [finding()],
          started_at: DateTime.t(),
          completed_at: DateTime.t(),
          status: :completed | :partial | :failed,
          metadata: map()
        }

  @type finding :: %{
          type: finding_type(),
          port: non_neg_integer() | nil,
          service: String.t() | nil,
          version: String.t() | nil,
          severity: :info | :low | :medium | :high | :critical,
          description: String.t(),
          evidence: map(),
          confidence: float()
        }

  @type scan_type ::
          :port_scan
          | :service_detection
          | :dns_recon
          | :ssl_analysis
          | :whois_lookup
          | :banner_grab

  @type finding_type ::
          :open_port
          | :service_identified
          | :dns_record
          | :ssl_issue
          | :registration_data
          | :banner_info
          | :correlation

  @type priority_level :: :critical | :high | :medium | :low | :informational

  @type scan_opts :: %{
          optional(:scan_types) => [scan_type()],
          optional(:port_range) => Range.t() | [non_neg_integer()],
          optional(:timeout_ms) => non_neg_integer(),
          optional(:max_concurrent) => non_neg_integer(),
          optional(:protocol) => :tcp | :udp | :both,
          optional(:publish_to_hub) => boolean()
        }

  # Well-known ports grouped by risk level
  @high_risk_ports [
    21,
    22,
    23,
    25,
    53,
    110,
    135,
    139,
    143,
    445,
    993,
    995,
    1433,
    1521,
    3306,
    3389,
    5432,
    5900,
    6379,
    8080,
    8443,
    9200,
    27_017
  ]

  @common_service_ports %{
    21 => "ftp",
    22 => "ssh",
    23 => "telnet",
    25 => "smtp",
    53 => "dns",
    80 => "http",
    110 => "pop3",
    143 => "imap",
    443 => "https",
    445 => "smb",
    993 => "imaps",
    995 => "pop3s",
    1433 => "mssql",
    1521 => "oracle",
    3306 => "mysql",
    3389 => "rdp",
    5432 => "postgresql",
    5900 => "vnc",
    6379 => "redis",
    8080 => "http-proxy",
    8443 => "https-alt",
    9200 => "elasticsearch",
    27_017 => "mongodb"
  }

  @dns_record_types [:a, :aaaa, :mx, :ns, :txt, :cname, :soa, :ptr, :srv]

  # ===== Public API =====

  @doc """
  Coordinate a network scan across one or more targets.

  Orchestrates scan operations by building a scan plan, validating targets,
  applying rate-limiting parameters, and assembling the result set.

  ## Parameters

  - `targets` - List of target maps or a single target map
  - `opts` - Scan configuration options

  ## Options

  - `:scan_types` - List of scan types to execute (default: `[:port_scan]`)
  - `:port_range` - Port range or list (default: common ports)
  - `:timeout_ms` - Per-target timeout in milliseconds (default: `30_000`)
  - `:max_concurrent` - Maximum parallel scans (default: `10`)
  - `:protocol` - Protocol to scan (default: `:tcp`)
  - `:publish_to_hub` - Whether to publish results to the mycelial hub (default: `false`)

  ## Returns

  - `{:ok, results}` - Coordinated scan results with per-target breakdowns
  - `{:error, reason}` - If coordination fails

  ## Examples

      targets = [
        %{host: "example.com", ip: "93.184.216.34", ports: nil, protocol: :tcp, metadata: %{}}, # REAL:DOCTEST_OK - documentation/test example
        %{host: "test.example.com", ip: "93.184.216.35", ports: [80, 443], protocol: :tcp, metadata: %{}}
      ]

      {:ok, results} = NetworkCoordinator.coordinate_scan(targets, %{
        scan_types: [:port_scan, :service_detection],
        timeout_ms: 60_000
      })
  """
  @spec coordinate_scan([target()] | target(), scan_opts()) ::
          {:ok, map()} | {:error, term()}
  def coordinate_scan(targets, opts \\ %{})

  def coordinate_scan(targets, opts) when is_list(targets) do
    with {:ok, validated_targets} <- validate_targets(targets),
         {:ok, scan_plan} <- build_scan_plan(validated_targets, opts) do
      results = execute_scan_plan(scan_plan)

      coordination_result = %{
        scan_id: generate_id("scan"),
        targets_count: length(validated_targets),
        scan_types: Map.get(opts, :scan_types, [:port_scan]),
        results: results,
        summary: build_scan_summary(results),
        coordinated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      maybe_publish_to_hub(coordination_result, opts)

      {:ok, coordination_result}
    end
  end

  def coordinate_scan(%{host: _} = target, opts) do
    coordinate_scan([target], opts)
  end

  def coordinate_scan(_invalid, _opts) do
    {:error, :invalid_targets}
  end

  @doc """
  Merge results from multiple scan sources into a unified result set.

  Deduplicates findings, resolves conflicts between sources, and
  produces a consolidated view of all discovered information.

  ## Parameters

  - `results_a` - First set of scan results
  - `results_b` - Second set of scan results

  ## Returns

  - `{:ok, merged}` - Merged and deduplicated results
  - `{:error, reason}` - If merging fails

  ## Examples

      {:ok, merged} = NetworkCoordinator.merge_results(nmap_results, masscan_results)
  """
  @spec merge_results(map(), map()) :: {:ok, map()} | {:error, term()}
  def merge_results(results_a, results_b) when is_map(results_a) and is_map(results_b) do
    findings_a = extract_findings(results_a)
    findings_b = extract_findings(results_b)

    # Merge and deduplicate
    all_findings = findings_a ++ findings_b
    deduplicated = deduplicate_findings(all_findings)

    # Identify conflicts and resolve them
    conflicts = detect_conflicts(findings_a, findings_b)
    resolved = resolve_conflicts(conflicts)

    merged = %{
      merge_id: generate_id("merge"),
      source_a: summarize_source(results_a),
      source_b: summarize_source(results_b),
      findings: deduplicated,
      conflicts_detected: length(conflicts),
      conflicts_resolved: resolved,
      total_findings: length(deduplicated),
      unique_hosts: count_unique_hosts(deduplicated),
      unique_ports: count_unique_ports(deduplicated),
      merged_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, merged}
  end

  def merge_results(_results_a, _results_b) do
    {:error, :invalid_results}
  end

  @doc """
  Prioritize targets for further investigation based on risk indicators.

  Assigns priority scores based on open ports, detected services,
  known vulnerabilities, and exposure level.

  ## Parameters

  - `targets` - List of targets with their scan findings
  - `opts` - Prioritization configuration

  ## Options

  - `:risk_weight` - Weight for risk-based scoring (default: `0.4`)
  - `:exposure_weight` - Weight for exposure-based scoring (default: `0.3`)
  - `:freshness_weight` - Weight for data freshness (default: `0.15`)
  - `:confidence_weight` - Weight for finding confidence (default: `0.15`)
  - `:min_priority` - Minimum priority to include (default: `:informational`)

  ## Returns

  - `{:ok, prioritized}` - Targets sorted by priority with scores
  - `{:error, reason}` - If prioritization fails

  ## Examples

      targets = [
        %{host: "web.example.com", findings: [%{port: 80, severity: :low}, %{port: 443, severity: :low}]},
        %{host: "db.example.com", findings: [%{port: 3306, severity: :high}, %{port: 22, severity: :medium}]}
      ]

      {:ok, prioritized} = NetworkCoordinator.prioritize_targets(targets, %{})
  """
  @spec prioritize_targets([map()], map()) :: {:ok, [map()]} | {:error, term()}
  def prioritize_targets(targets, opts \\ %{})

  def prioritize_targets(targets, opts) when is_list(targets) do
    risk_weight = Map.get(opts, :risk_weight, 0.4)
    exposure_weight = Map.get(opts, :exposure_weight, 0.3)
    freshness_weight = Map.get(opts, :freshness_weight, 0.15)
    confidence_weight = Map.get(opts, :confidence_weight, 0.15)
    min_priority = Map.get(opts, :min_priority, :informational)

    weights = %{
      risk: risk_weight,
      exposure: exposure_weight,
      freshness: freshness_weight,
      confidence: confidence_weight
    }

    prioritized =
      targets
      |> Enum.map(fn target ->
        score = compute_priority_score(target, weights)
        priority = score_to_priority(score)

        %{
          target: target,
          priority_score: score,
          priority_level: priority,
          risk_indicators: extract_risk_indicators(target),
          recommended_actions: recommend_target_actions(target, priority),
          scored_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)
      |> filter_by_min_priority(min_priority)
      |> Enum.sort_by(& &1.priority_score, :desc)

    {:ok, prioritized}
  end

  def prioritize_targets(_targets, _opts) do
    {:error, :invalid_targets}
  end

  @doc """
  Correlate findings across different scan types and targets.

  Identifies relationships between findings, such as services running
  on the same host, shared infrastructure patterns, and cross-target
  similarities.

  ## Parameters

  - `findings` - List of findings from various scans
  - `opts` - Correlation configuration

  ## Options

  - `:correlation_threshold` - Minimum similarity for correlation (default: `0.6`)
  - `:max_depth` - Maximum correlation chain depth (default: `3`)
  - `:include_weak` - Include weak correlations (default: `false`)

  ## Returns

  - `{:ok, correlated}` - Correlation analysis with grouped findings
  - `{:error, reason}` - If correlation fails

  ## Examples

      findings = [
        %{type: :open_port, port: 443, service: "https", host: "web.example.com"},
        %{type: :ssl_issue, port: 443, host: "web.example.com", description: "Weak cipher"},
        %{type: :dns_record, host: "web.example.com", record_type: :a, value: "93.184.216.34"}
      ]

      {:ok, correlated} = NetworkCoordinator.correlate_findings(findings, %{})
  """
  @spec correlate_findings([map()], map()) :: {:ok, map()} | {:error, term()}
  def correlate_findings(findings, opts \\ %{})

  def correlate_findings(findings, opts) when is_list(findings) do
    threshold = Map.get(opts, :correlation_threshold, 0.6)
    max_depth = Map.get(opts, :max_depth, 3)
    include_weak = Map.get(opts, :include_weak, false)

    # Group findings by host
    host_groups = group_by_host(findings)

    # Group findings by port
    port_groups = group_by_port(findings)

    # Group findings by service
    service_groups = group_by_service(findings)

    # Build correlation graph
    correlations = build_correlations(findings, threshold, max_depth)

    # Identify patterns
    patterns = identify_correlation_patterns(host_groups, port_groups, service_groups)

    # Filter weak correlations if not requested
    filtered_correlations =
      if include_weak do
        correlations
      else
        Enum.filter(correlations, &(&1.strength >= threshold))
      end

    result = %{
      correlation_id: generate_id("corr"),
      total_findings: length(findings),
      host_groups: format_groups(host_groups),
      port_groups: format_groups(port_groups),
      service_groups: format_groups(service_groups),
      correlations: filtered_correlations,
      patterns: patterns,
      correlation_count: length(filtered_correlations),
      pattern_count: length(patterns),
      config: %{
        threshold: threshold,
        max_depth: max_depth,
        include_weak: include_weak
      },
      correlated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, result}
  end

  def correlate_findings(_findings, _opts) do
    {:error, :invalid_findings}
  end

  # ===== Utility Functions =====

  @doc """
  Look up the well-known service name for a given port number.

  ## Examples

      NetworkCoordinator.service_for_port(443)
      # => "https"

      NetworkCoordinator.service_for_port(12345)
      # => nil
  """
  @spec service_for_port(non_neg_integer()) :: String.t() | nil
  def service_for_port(port) when is_integer(port) and port >= 0 do
    Map.get(@common_service_ports, port)
  end

  @doc """
  Return the list of high-risk port numbers.

  ## Examples

      NetworkCoordinator.high_risk_ports()
      # => [21, 22, 23, 25, ...]
  """
  @spec high_risk_ports() :: [non_neg_integer()]
  def high_risk_ports, do: @high_risk_ports

  @doc """
  Return the supported DNS record types.

  ## Examples

      NetworkCoordinator.dns_record_types()
      # => [:a, :aaaa, :mx, :ns, :txt, :cname, :soa, :ptr, :srv]
  """
  @spec dns_record_types() :: [atom()]
  def dns_record_types, do: @dns_record_types

  # ===== Private Implementation =====

  defp validate_targets([]), do: {:error, :empty_targets}

  defp validate_targets(targets) when is_list(targets) do
    validated =
      targets
      |> Enum.map(&normalize_target/1)
      |> Enum.reject(&is_nil/1)

    if validated == [] do
      {:error, :no_valid_targets}
    else
      {:ok, validated}
    end
  end

  defp normalize_target(%{host: host} = target) when is_binary(host) and host != "" do
    %{
      host: host,
      ip: Map.get(target, :ip),
      ports: Map.get(target, :ports),
      protocol: Map.get(target, :protocol, :tcp),
      metadata: Map.get(target, :metadata, %{})
    }
  end

  defp normalize_target(_), do: nil

  defp build_scan_plan(targets, opts) do
    scan_types = Map.get(opts, :scan_types, [:port_scan])
    timeout_ms = Map.get(opts, :timeout_ms, 30_000)
    max_concurrent = Map.get(opts, :max_concurrent, 10)
    protocol = Map.get(opts, :protocol, :tcp)

    plan = %{
      targets: targets,
      scan_types: scan_types,
      timeout_ms: timeout_ms,
      max_concurrent: max_concurrent,
      protocol: protocol,
      port_range: Map.get(opts, :port_range, @high_risk_ports),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, plan}
  end

  defp execute_scan_plan(plan) do
    # Build simulated scan results for each target and scan type
    # In production, this would delegate to actual scanning tools
    Enum.flat_map(plan.targets, fn target ->
      Enum.map(plan.scan_types, fn scan_type ->
        execute_target_scan(target, scan_type, plan)
      end)
    end)
  end

  defp execute_target_scan(target, scan_type, plan) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    ports = target.ports || plan.port_range

    findings = build_scan_findings(target, scan_type, ports)

    %{
      target: target,
      scan_type: scan_type,
      findings: findings,
      started_at: now,
      completed_at: now,
      status: :completed,
      metadata: %{
        protocol: plan.protocol,
        timeout_ms: plan.timeout_ms
      }
    }
  end

  defp build_scan_findings(target, :port_scan, ports) when is_list(ports) do
    # Generate findings based on port list
    ports
    |> Enum.map(fn port ->
      service = service_for_port(port)
      severity = if port in @high_risk_ports, do: :medium, else: :low

      %{
        type: :open_port,
        port: port,
        service: service,
        version: nil,
        severity: severity,
        description: "Port #{port} open#{if service, do: " (#{service})", else: ""}",
        evidence: %{host: target.host, port: port, protocol: target.protocol},
        confidence: 0.95
      }
    end)
  end

  defp build_scan_findings(target, :service_detection, ports) when is_list(ports) do
    ports
    |> Enum.filter(&(service_for_port(&1) != nil))
    |> Enum.map(fn port ->
      service = service_for_port(port)

      %{
        type: :service_identified,
        port: port,
        service: service,
        version: "unknown",
        severity: :info,
        description: "Service #{service} detected on port #{port}",
        evidence: %{host: target.host, port: port, service: service},
        confidence: 0.85
      }
    end)
  end

  defp build_scan_findings(target, :dns_recon, _ports) do
    @dns_record_types
    |> Enum.take(3)
    |> Enum.map(fn record_type ->
      %{
        type: :dns_record,
        port: nil,
        service: "dns",
        version: nil,
        severity: :info,
        description: "#{String.upcase(to_string(record_type))} record for #{target.host}",
        evidence: %{host: target.host, record_type: record_type},
        confidence: 0.90
      }
    end)
  end

  defp build_scan_findings(target, :ssl_analysis, _ports) do
    [
      %{
        type: :ssl_issue,
        port: 443,
        service: "https",
        version: nil,
        severity: :info,
        description: "SSL/TLS analysis for #{target.host}",
        evidence: %{host: target.host, port: 443},
        confidence: 0.88
      }
    ]
  end

  defp build_scan_findings(target, :whois_lookup, _ports) do
    [
      %{
        type: :registration_data,
        port: nil,
        service: nil,
        version: nil,
        severity: :info,
        description: "WHOIS data for #{target.host}",
        evidence: %{host: target.host},
        confidence: 0.92
      }
    ]
  end

  defp build_scan_findings(target, :banner_grab, ports) when is_list(ports) do
    ports
    |> Enum.take(5)
    |> Enum.map(fn port ->
      %{
        type: :banner_info,
        port: port,
        service: service_for_port(port),
        version: nil,
        severity: :info,
        description: "Banner collected from #{target.host}:#{port}",
        evidence: %{host: target.host, port: port},
        confidence: 0.80
      }
    end)
  end

  defp build_scan_findings(_target, _scan_type, _ports), do: []

  defp build_scan_summary(results) do
    total_findings =
      results
      |> Enum.flat_map(& &1.findings)

    severity_counts =
      total_findings
      |> Enum.group_by(& &1.severity)
      |> Enum.map(fn {severity, findings} -> {severity, length(findings)} end)
      |> Enum.into(%{})

    type_counts =
      total_findings
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, findings} -> {type, length(findings)} end)
      |> Enum.into(%{})

    %{
      total_findings: length(total_findings),
      total_scans: length(results),
      completed: Enum.count(results, &(&1.status == :completed)),
      partial: Enum.count(results, &(&1.status == :partial)),
      failed: Enum.count(results, &(&1.status == :failed)),
      severity_distribution: severity_counts,
      type_distribution: type_counts,
      unique_hosts: results |> Enum.map(& &1.target.host) |> Enum.uniq() |> length(),
      avg_confidence:
        if total_findings != [] do
          total_findings
          |> Enum.map(& &1.confidence)
          |> Enum.sum()
          |> Kernel./(length(total_findings))
          |> Float.round(3)
        else
          0.0
        end
    }
  end

  defp extract_findings(%{results: results}) when is_list(results) do
    Enum.flat_map(results, fn result ->
      findings = Map.get(result, :findings, [])

      Enum.map(findings, fn finding ->
        host = get_in(result, [:target, :host]) || Map.get(finding, :host)
        Map.put(finding, :host, host)
      end)
    end)
  end

  defp extract_findings(%{findings: findings}) when is_list(findings), do: findings
  defp extract_findings(_), do: []

  defp deduplicate_findings(findings) do
    findings
    |> Enum.uniq_by(fn finding ->
      {
        Map.get(finding, :host),
        Map.get(finding, :port),
        Map.get(finding, :type),
        Map.get(finding, :service)
      }
    end)
  end

  defp detect_conflicts(findings_a, findings_b) do
    # Find findings that refer to the same host:port but disagree on details
    a_index = index_findings(findings_a)
    b_index = index_findings(findings_b)

    common_keys =
      MapSet.intersection(MapSet.new(Map.keys(a_index)), MapSet.new(Map.keys(b_index)))

    common_keys
    |> Enum.filter(fn key ->
      fa = Map.get(a_index, key)
      fb = Map.get(b_index, key)
      has_conflict?(fa, fb)
    end)
    |> Enum.map(fn key ->
      %{
        key: key,
        finding_a: Map.get(a_index, key),
        finding_b: Map.get(b_index, key),
        conflict_type: :service_disagreement
      }
    end)
  end

  defp index_findings(findings) do
    Enum.reduce(findings, %{}, fn finding, acc ->
      key = {Map.get(finding, :host), Map.get(finding, :port)}
      Map.put_new(acc, key, finding)
    end)
  end

  defp has_conflict?(finding_a, finding_b) do
    service_a = Map.get(finding_a, :service)
    service_b = Map.get(finding_b, :service)

    service_a != nil and service_b != nil and service_a != service_b
  end

  defp resolve_conflicts(conflicts) do
    Enum.map(conflicts, fn conflict ->
      # Prefer the finding with higher confidence
      conf_a = Map.get(conflict.finding_a, :confidence, 0.5)
      conf_b = Map.get(conflict.finding_b, :confidence, 0.5)

      winner = if conf_a >= conf_b, do: :source_a, else: :source_b

      %{
        key: conflict.key,
        resolution: winner,
        confidence_a: conf_a,
        confidence_b: conf_b
      }
    end)
  end

  defp summarize_source(%{scan_id: id}), do: %{id: id, type: :scan}
  defp summarize_source(%{merge_id: id}), do: %{id: id, type: :merge}
  defp summarize_source(result), do: %{id: Map.get(result, :id, "unknown"), type: :unknown}

  defp count_unique_hosts(findings) do
    findings
    |> Enum.map(&Map.get(&1, :host))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_unique_ports(findings) do
    findings
    |> Enum.map(&Map.get(&1, :port))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end

  defp compute_priority_score(target, weights) do
    findings = Map.get(target, :findings, [])

    risk_score = compute_risk_score(findings)
    exposure_score = compute_exposure_score(findings)
    freshness_score = compute_freshness_score(target)
    confidence_score = compute_confidence_score(findings)

    weighted =
      risk_score * weights.risk +
        exposure_score * weights.exposure +
        freshness_score * weights.freshness +
        confidence_score * weights.confidence

    Float.round(min(weighted, 1.0), 3)
  end

  defp compute_risk_score(findings) do
    if findings == [] do
      0.0
    else
      severity_scores = %{
        critical: 1.0,
        high: 0.8,
        medium: 0.5,
        low: 0.2,
        info: 0.05
      }

      max_severity =
        findings
        |> Enum.map(fn f ->
          Map.get(severity_scores, Map.get(f, :severity, :info), 0.05)
        end)
        |> Enum.max()

      high_risk_count =
        findings
        |> Enum.count(fn f ->
          port = Map.get(f, :port)
          port != nil and port in @high_risk_ports
        end)

      port_factor = min(high_risk_count * 0.1, 0.3)

      Float.round(min(max_severity + port_factor, 1.0), 3)
    end
  end

  defp compute_exposure_score(findings) do
    if findings == [] do
      0.0
    else
      port_count =
        findings
        |> Enum.map(&Map.get(&1, :port))
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()
        |> length()

      # More open ports = higher exposure
      Float.round(min(port_count * 0.15, 1.0), 3)
    end
  end

  defp compute_freshness_score(target) do
    case Map.get(target, :scanned_at) do
      nil ->
        0.5

      %DateTime{} = scanned_at ->
        age_hours = DateTime.diff(DateTime.utc_now(), scanned_at, :second) / 3600.0
        # Newer data scores higher, decays over 72 hours
        Float.round(max(1.0 - age_hours / 72.0, 0.0), 3)
    end
  end

  defp compute_confidence_score(findings) do
    if findings == [] do
      0.0
    else
      findings
      |> Enum.map(&Map.get(&1, :confidence, 0.5))
      |> Enum.sum()
      |> Kernel./(length(findings))
      |> Float.round(3)
    end
  end

  defp score_to_priority(score) when score >= 0.8, do: :critical
  defp score_to_priority(score) when score >= 0.6, do: :high
  defp score_to_priority(score) when score >= 0.4, do: :medium
  defp score_to_priority(score) when score >= 0.2, do: :low
  defp score_to_priority(_score), do: :informational

  defp extract_risk_indicators(target) do
    findings = Map.get(target, :findings, [])

    %{
      high_risk_ports:
        findings
        |> Enum.map(&Map.get(&1, :port))
        |> Enum.filter(&(&1 != nil and &1 in @high_risk_ports))
        |> Enum.uniq(),
      critical_findings: Enum.count(findings, &(Map.get(&1, :severity) == :critical)),
      high_findings: Enum.count(findings, &(Map.get(&1, :severity) == :high)),
      total_findings: length(findings),
      services_detected:
        findings
        |> Enum.map(&Map.get(&1, :service))
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()
    }
  end

  defp recommend_target_actions(_target, :critical) do
    [
      "Immediate investigation required",
      "Verify authorization for exposed services",
      "Check for known CVEs on detected versions",
      "Review firewall rules",
      "Conduct detailed vulnerability assessment"
    ]
  end

  defp recommend_target_actions(_target, :high) do
    [
      "Schedule detailed scan within 24 hours",
      "Review service configurations",
      "Check for unnecessary exposed ports",
      "Verify patch levels"
    ]
  end

  defp recommend_target_actions(_target, :medium) do
    [
      "Include in next scheduled assessment",
      "Review service necessity",
      "Monitor for changes"
    ]
  end

  defp recommend_target_actions(_target, :low) do
    ["Monitor periodically", "Include in quarterly review"]
  end

  defp recommend_target_actions(_target, :informational) do
    ["Document findings", "No immediate action needed"]
  end

  defp filter_by_min_priority(targets, :informational), do: targets

  defp filter_by_min_priority(targets, min_priority) do
    priority_order = %{
      critical: 4,
      high: 3,
      medium: 2,
      low: 1,
      informational: 0
    }

    min_level = Map.get(priority_order, min_priority, 0)

    Enum.filter(targets, fn target ->
      level = Map.get(priority_order, target.priority_level, 0)
      level >= min_level
    end)
  end

  defp group_by_host(findings) do
    Enum.group_by(findings, &Map.get(&1, :host, "unknown"))
  end

  defp group_by_port(findings) do
    findings
    |> Enum.filter(&(Map.get(&1, :port) != nil))
    |> Enum.group_by(&Map.get(&1, :port))
  end

  defp group_by_service(findings) do
    findings
    |> Enum.filter(&(Map.get(&1, :service) != nil))
    |> Enum.group_by(&Map.get(&1, :service))
  end

  defp build_correlations(findings, threshold, max_depth) do
    # Build pairwise correlations between findings
    findings
    |> pairs()
    |> Enum.map(fn {a, b} ->
      strength = compute_correlation_strength(a, b)

      %{
        finding_a: summarize_finding(a),
        finding_b: summarize_finding(b),
        strength: Float.round(strength, 3),
        correlation_type: determine_correlation_type(a, b),
        depth: min(1, max_depth)
      }
    end)
    |> Enum.filter(&(&1.strength >= threshold * 0.5))
    |> Enum.sort_by(& &1.strength, :desc)
  end

  defp compute_correlation_strength(finding_a, finding_b) do
    same_host =
      Map.get(finding_a, :host) == Map.get(finding_b, :host) and Map.get(finding_a, :host) != nil

    same_port =
      Map.get(finding_a, :port) == Map.get(finding_b, :port) and Map.get(finding_a, :port) != nil

    same_service =
      Map.get(finding_a, :service) == Map.get(finding_b, :service) and
        Map.get(finding_a, :service) != nil

    base = 0.0
    base = if same_host, do: base + 0.5, else: base
    base = if same_port, do: base + 0.3, else: base
    base = if same_service, do: base + 0.2, else: base

    min(base, 1.0)
  end

  defp determine_correlation_type(finding_a, finding_b) do
    cond do
      Map.get(finding_a, :host) == Map.get(finding_b, :host) and
          Map.get(finding_a, :port) == Map.get(finding_b, :port) ->
        :same_endpoint

      Map.get(finding_a, :host) == Map.get(finding_b, :host) ->
        :same_host

      Map.get(finding_a, :service) == Map.get(finding_b, :service) ->
        :same_service

      true ->
        :indirect
    end
  end

  defp identify_correlation_patterns(host_groups, port_groups, service_groups) do
    patterns = []

    # Pattern: Multi-service hosts (high exposure)
    multi_service_hosts =
      host_groups
      |> Enum.filter(fn {_host, findings} -> length(findings) >= 3 end)
      |> Enum.map(fn {host, findings} ->
        %{
          type: :multi_service_host,
          host: host,
          service_count: length(findings),
          description: "Host #{host} exposes #{length(findings)} services"
        }
      end)

    patterns = patterns ++ multi_service_hosts

    # Pattern: Widely-shared ports
    shared_port_patterns =
      port_groups
      |> Enum.filter(fn {_port, findings} -> length(findings) >= 2 end)
      |> Enum.map(fn {port, findings} ->
        hosts = findings |> Enum.map(&Map.get(&1, :host)) |> Enum.uniq()

        %{
          type: :shared_port,
          port: port,
          host_count: length(hosts),
          description: "Port #{port} found on #{length(hosts)} hosts"
        }
      end)

    patterns = patterns ++ shared_port_patterns

    # Pattern: Common services
    common_service_patterns =
      service_groups
      |> Enum.filter(fn {_service, findings} -> length(findings) >= 2 end)
      |> Enum.map(fn {service, findings} ->
        %{
          type: :common_service,
          service: service,
          instance_count: length(findings),
          description: "Service #{service} found #{length(findings)} times"
        }
      end)

    patterns ++ common_service_patterns
  end

  defp summarize_finding(finding) do
    %{
      type: Map.get(finding, :type),
      host: Map.get(finding, :host),
      port: Map.get(finding, :port),
      service: Map.get(finding, :service)
    }
  end

  defp format_groups(groups) do
    Enum.map(groups, fn {key, findings} ->
      %{key: key, count: length(findings)}
    end)
  end

  defp pairs(list) do
    for {a, i} <- Enum.with_index(list),
        {b, j} <- Enum.with_index(list),
        i < j,
        do: {a, b}
  end

  defp maybe_publish_to_hub(result, opts) do
    if Map.get(opts, :publish_to_hub, false) do
      try do
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:domain:network", %{
          type: :scan_completed,
          scan_id: result.scan_id,
          targets_count: result.targets_count,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })
      rescue
        _ in [ArgumentError, RuntimeError] -> :ok
      end
    end
  end

  defp generate_id(prefix) do
    random =
      :crypto.strong_rand_bytes(8)
      |> Base.hex_encode32(case: :lower, padding: false)
      |> binary_part(0, 12)

    "#{prefix}_#{random}"
  end
end
