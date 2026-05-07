defmodule Sparkline.Perimeter.Monitoring.ChangeDetector do
  @moduledoc """
  Advanced change detection engine for identifying and scoring perimeter modifications.

  This module provides:
  - Deep diff analysis between attack surface states
  - Change scoring and risk assessment
  - Pattern recognition for anomalous changes
  - Change categorization and prioritization
  """

  require Logger

  # Change categories for classification
  # @change_categories [:assets, :vulnerabilities, :exposure, :configuration, :network]
  @significance_thresholds %{
    critical: 0.8,
    high: 0.6,
    medium: 0.4,
    low: 0.2
  }

  @doc """
  Detects changes between two attack surface states.

  Returns a detailed change report with scoring and categorization.
  """
  @spec detect_changes(map() | nil, map()) :: {:ok, map()} | {:error, term()}
  def detect_changes(nil, current_state) do
    # First scan - everything is new
    changes = %{
      type: :initial_scan,
      timestamp: DateTime.utc_now(),
      summary: %{
        new_assets: count_assets(current_state),
        total_vulnerabilities: count_vulnerabilities(current_state),
        initial_exposure_score: Map.get(current_state, :exposure_score, 0),
        initial_risk_score: Map.get(current_state, :risk_score, 0)
      },
      details: %{
        assets: Map.get(current_state, :assets, []),
        vulnerabilities: Map.get(current_state, :vulnerabilities, [])
      },
      significance: :high,
      risk_score: 1.0
    }

    {:ok, changes}
  end

  def detect_changes(previous_state, current_state) do
    Logger.debug("Detecting changes between states")

    with {:ok, asset_changes} <- analyze_asset_changes(previous_state, current_state),
         {:ok, vuln_changes} <- analyze_vulnerability_changes(previous_state, current_state),
         {:ok, exposure_changes} <- analyze_exposure_changes(previous_state, current_state),
         {:ok, network_changes} <- analyze_network_changes(previous_state, current_state) do
      all_changes = %{
        timestamp: DateTime.utc_now(),
        assets: asset_changes,
        vulnerabilities: vuln_changes,
        exposure: exposure_changes,
        network: network_changes
      }

      # Calculate overall significance
      significance = calculate_significance(all_changes)
      risk_score = calculate_risk_score(all_changes)

      # Generate summary
      summary = generate_change_summary(all_changes)

      changes = %{
        type: :incremental_scan,
        timestamp: DateTime.utc_now(),
        previous_scan: Map.get(previous_state, :timestamp),
        current_scan: Map.get(current_state, :timestamp),
        summary: summary,
        details: all_changes,
        significance: significance,
        risk_score: risk_score,
        actionable_items: extract_actionable_items(all_changes)
      }

      {:ok, changes}
    end
  end

  @doc """
  Analyzes a series of changes to detect patterns and trends.
  """
  @spec analyze_change_patterns(list(map())) :: map()
  def analyze_change_patterns(change_history) when is_list(change_history) do
    %{
      trend: detect_trend(change_history),
      velocity: calculate_change_velocity(change_history),
      patterns: identify_patterns(change_history),
      anomalies: detect_anomalies(change_history),
      predictions: generate_predictions(change_history)
    }
  end

  @doc """
  Scores a change based on its potential impact.
  """
  @spec score_change(map()) :: float()
  def score_change(change) do
    base_score = calculate_base_score(change)
    context_multiplier = calculate_context_multiplier(change)
    temporal_factor = calculate_temporal_factor(change)

    min(1.0, base_score * context_multiplier * temporal_factor)
  end

  # Private Functions - Asset Analysis

  defp analyze_asset_changes(previous, current) do
    prev_assets = Map.get(previous, :assets, [])
    curr_assets = Map.get(current, :assets, [])

    # Convert to sets for efficient comparison
    prev_set = MapSet.new(prev_assets, &asset_key/1)
    curr_set = MapSet.new(curr_assets, &asset_key/1)

    added = MapSet.difference(curr_set, prev_set) |> MapSet.to_list()
    removed = MapSet.difference(prev_set, curr_set) |> MapSet.to_list()

    # Check for modified assets
    modified = detect_modified_assets(prev_assets, curr_assets)

    changes = %{
      added: map_assets(added, curr_assets),
      removed: map_assets(removed, prev_assets),
      modified: modified,
      stats: %{
        total_added: length(added),
        total_removed: length(removed),
        total_modified: length(modified),
        net_change: length(added) - length(removed)
      }
    }

    {:ok, changes}
  end

  defp asset_key(asset) do
    {Map.get(asset, :type), Map.get(asset, :value)}
  end

  defp detect_modified_assets(prev_assets, curr_assets) do
    prev_map = Map.new(prev_assets, fn a -> {asset_key(a), a} end)
    curr_map = Map.new(curr_assets, fn a -> {asset_key(a), a} end)

    common_keys =
      MapSet.intersection(
        MapSet.new(Map.keys(prev_map)),
        MapSet.new(Map.keys(curr_map))
      )

    Enum.reduce(common_keys, [], fn key, acc ->
      prev = Map.get(prev_map, key)
      curr = Map.get(curr_map, key)

      if asset_modified?(prev, curr) do
        [
          %{
            asset: key,
            previous: prev,
            current: curr,
            changes: detect_asset_modifications(prev, curr)
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  defp asset_modified?(prev, curr) do
    Map.delete(prev, :last_seen) != Map.delete(curr, :last_seen)
  end

  defp detect_asset_modifications(prev, curr) do
    Enum.reduce(Map.keys(curr), [], fn key, acc ->
      if prev[key] != curr[key] and key != :last_seen do
        [%{field: key, previous: prev[key], current: curr[key]} | acc]
      else
        acc
      end
    end)
  end

  defp map_assets(keys, assets) do
    asset_map = Map.new(assets, fn a -> {asset_key(a), a} end)
    Enum.map(keys, fn key -> Map.get(asset_map, key) end) |> Enum.filter(&(&1 != nil))
  end

  # Private Functions - Vulnerability Analysis

  defp analyze_vulnerability_changes(previous, current) do
    prev_vulns = Map.get(previous, :vulnerabilities, [])
    curr_vulns = Map.get(current, :vulnerabilities, [])

    # Group by severity for analysis
    prev_by_severity = group_by_severity(prev_vulns)
    curr_by_severity = group_by_severity(curr_vulns)

    # Identify new, resolved, and persistent vulnerabilities
    new_vulns = identify_new_vulnerabilities(prev_vulns, curr_vulns)
    resolved_vulns = identify_resolved_vulnerabilities(prev_vulns, curr_vulns)
    persistent_vulns = identify_persistent_vulnerabilities(prev_vulns, curr_vulns)

    changes = %{
      new: new_vulns,
      resolved: resolved_vulns,
      persistent: persistent_vulns,
      severity_changes: %{
        critical:
          severity_delta(
            Map.get(prev_by_severity, :critical),
            Map.get(curr_by_severity, :critical)
          ),
        high: severity_delta(Map.get(prev_by_severity, :high), Map.get(curr_by_severity, :high)),
        medium:
          severity_delta(Map.get(prev_by_severity, :medium), Map.get(curr_by_severity, :medium)),
        low: severity_delta(Map.get(prev_by_severity, :low), Map.get(curr_by_severity, :low))
      },
      stats: %{
        total_new: length(new_vulns),
        total_resolved: length(resolved_vulns),
        total_persistent: length(persistent_vulns),
        net_change: length(new_vulns) - length(resolved_vulns)
      },
      risk_assessment: assess_vulnerability_risk(new_vulns, resolved_vulns, persistent_vulns)
    }

    {:ok, changes}
  end

  defp group_by_severity(vulns) do
    Enum.group_by(vulns, &Map.get(&1, :severity, :unknown))
  end

  defp severity_delta(nil, nil), do: 0
  defp severity_delta(nil, curr), do: length(curr)
  defp severity_delta(prev, nil), do: -length(prev)
  defp severity_delta(prev, curr), do: length(curr) - length(prev)

  defp identify_new_vulnerabilities(prev_vulns, curr_vulns) do
    prev_ids = MapSet.new(prev_vulns, &vuln_identifier/1)

    Enum.filter(curr_vulns, fn vuln ->
      not MapSet.member?(prev_ids, vuln_identifier(vuln))
    end)
  end

  defp identify_resolved_vulnerabilities(prev_vulns, curr_vulns) do
    curr_ids = MapSet.new(curr_vulns, &vuln_identifier/1)

    Enum.filter(prev_vulns, fn vuln ->
      not MapSet.member?(curr_ids, vuln_identifier(vuln))
    end)
  end

  defp identify_persistent_vulnerabilities(prev_vulns, curr_vulns) do
    prev_map = Map.new(prev_vulns, fn v -> {vuln_identifier(v), v} end)

    Enum.filter(curr_vulns, fn vuln ->
      Map.has_key?(prev_map, vuln_identifier(vuln))
    end)
  end

  defp vuln_identifier(vuln) do
    {Map.get(vuln, :type), Map.get(vuln, :identifier), Map.get(vuln, :affected_asset)}
  end

  defp assess_vulnerability_risk(new_vulns, _resolved_vulns, persistent_vulns) do
    critical_new = Enum.count(new_vulns, &(Map.get(&1, :severity) == :critical))
    critical_persistent = Enum.count(persistent_vulns, &(Map.get(&1, :severity) == :critical))

    cond do
      critical_new > 0 -> :critical
      critical_persistent > 2 -> :high
      length(new_vulns) > 5 -> :medium
      true -> :low
    end
  end

  # Private Functions - Exposure Analysis

  defp analyze_exposure_changes(previous, current) do
    prev_score = Map.get(previous, :exposure_score, 0)
    curr_score = Map.get(current, :exposure_score, 0)

    delta = curr_score - prev_score
    percent_change = if prev_score > 0, do: delta / prev_score * 100, else: 100

    changes = %{
      previous_score: prev_score,
      current_score: curr_score,
      delta: delta,
      percent_change: percent_change,
      trend: determine_trend(delta),
      severity: categorize_exposure_change(delta, percent_change)
    }

    {:ok, changes}
  end

  defp determine_trend(delta) when delta > 0, do: :increasing
  defp determine_trend(delta) when delta < 0, do: :decreasing
  defp determine_trend(_), do: :stable

  defp categorize_exposure_change(delta, percent_change) do
    cond do
      abs(delta) > 30 or abs(percent_change) > 50 -> :critical
      abs(delta) > 20 or abs(percent_change) > 30 -> :high
      abs(delta) > 10 or abs(percent_change) > 15 -> :medium
      abs(delta) > 5 or abs(percent_change) > 5 -> :low
      true -> :negligible
    end
  end

  # Private Functions - Network Analysis

  defp analyze_network_changes(previous, current) do
    prev_ports = get_in(previous, [:metadata, :open_ports]) || []
    curr_ports = get_in(current, [:metadata, :open_ports]) || []

    prev_set = MapSet.new(prev_ports)
    curr_set = MapSet.new(curr_ports)

    changes = %{
      new_ports: MapSet.difference(curr_set, prev_set) |> MapSet.to_list(),
      closed_ports: MapSet.difference(prev_set, curr_set) |> MapSet.to_list(),
      persistent_ports: MapSet.intersection(prev_set, curr_set) |> MapSet.to_list(),
      high_risk_ports: identify_high_risk_ports(MapSet.difference(curr_set, prev_set)),
      stats: %{
        total_open: MapSet.size(curr_set),
        net_change: MapSet.size(curr_set) - MapSet.size(prev_set)
      }
    }

    {:ok, changes}
  end

  defp identify_high_risk_ports(port_set) do
    high_risk =
      MapSet.new([
        # Databases
        1433,
        3306,
        5432,
        6379,
        9200,
        27_017,
        # Remote access
        3389,
        5900,
        5901,
        # SMB
        135,
        139,
        445,
        # Telnet
        23,
        2323
      ])

    MapSet.intersection(port_set, high_risk) |> MapSet.to_list()
  end

  # Private Functions - Significance Calculation

  defp calculate_significance(changes) do
    scores = [
      score_asset_changes(changes.assets),
      score_vulnerability_changes(changes.vulnerabilities),
      score_exposure_changes(changes.exposure),
      score_network_changes(changes.network)
    ]

    max_score = Enum.max(scores)

    cond do
      max_score >= @significance_thresholds.critical -> :critical
      max_score >= @significance_thresholds.high -> :high
      max_score >= @significance_thresholds.medium -> :medium
      max_score >= @significance_thresholds.low -> :low
      true -> :negligible
    end
  end

  defp score_asset_changes(%{stats: stats}) do
    added_weight = stats.total_added * 0.1
    removed_weight = stats.total_removed * 0.05
    modified_weight = stats.total_modified * 0.08

    min(1.0, added_weight + removed_weight + modified_weight)
  end

  defp score_vulnerability_changes(%{stats: stats, severity_changes: severity}) do
    critical_weight = abs(severity.critical) * 0.5
    high_weight = abs(severity.high) * 0.3
    medium_weight = abs(severity.medium) * 0.15
    low_weight = abs(severity.low) * 0.05

    new_vuln_weight = stats.total_new * 0.2

    min(1.0, critical_weight + high_weight + medium_weight + low_weight + new_vuln_weight)
  end

  defp score_exposure_changes(%{delta: delta, percent_change: percent}) do
    delta_weight = abs(delta) / 100
    percent_weight = abs(percent) / 100

    min(1.0, (delta_weight + percent_weight) / 2)
  end

  defp score_network_changes(%{new_ports: new_ports, high_risk_ports: high_risk}) do
    new_port_weight = length(new_ports) * 0.1
    high_risk_weight = length(high_risk) * 0.3

    min(1.0, new_port_weight + high_risk_weight)
  end

  # Private Functions - Risk Calculation

  defp calculate_risk_score(changes) do
    weights = %{
      assets: 0.2,
      vulnerabilities: 0.4,
      exposure: 0.25,
      network: 0.15
    }

    asset_risk = score_asset_changes(changes.assets) * weights.assets
    vuln_risk = score_vulnerability_changes(changes.vulnerabilities) * weights.vulnerabilities
    exposure_risk = score_exposure_changes(changes.exposure) * weights.exposure
    network_risk = score_network_changes(changes.network) * weights.network

    min(1.0, asset_risk + vuln_risk + exposure_risk + network_risk)
  end

  # Private Functions - Summary Generation

  defp generate_change_summary(changes) do
    %{
      assets: summarize_asset_changes(changes.assets),
      vulnerabilities: summarize_vulnerability_changes(changes.vulnerabilities),
      exposure: summarize_exposure_changes(changes.exposure),
      network: summarize_network_changes(changes.network),
      key_findings: extract_key_findings(changes)
    }
  end

  defp summarize_asset_changes(%{stats: stats}) do
    "#{stats.total_added} added, #{stats.total_removed} removed, #{stats.total_modified} modified"
  end

  defp summarize_vulnerability_changes(%{stats: stats, risk_assessment: risk}) do
    "#{stats.total_new} new, #{stats.total_resolved} resolved (Risk: #{risk})"
  end

  defp summarize_exposure_changes(%{delta: delta, trend: trend}) do
    "#{abs(delta)} point #{if delta > 0, do: "increase", else: "decrease"} (#{trend})"
  end

  defp summarize_network_changes(%{new_ports: new, closed_ports: closed}) do
    "#{length(new)} ports opened, #{length(closed)} ports closed"
  end

  defp extract_key_findings(changes) do
    findings = []

    # Check for critical vulnerabilities
    findings =
      if changes.vulnerabilities.new != [] do
        critical = Enum.filter(changes.vulnerabilities.new, &(&1.severity == :critical))

        if critical != [] do
          ["#{length(critical)} critical vulnerabilities discovered" | findings]
        else
          findings
        end
      else
        findings
      end

    # Check for significant exposure increase
    findings =
      if changes.exposure.delta > 20 do
        ["Significant exposure increase detected (#{changes.exposure.delta} points)" | findings]
      else
        findings
      end

    # Check for high-risk ports
    findings =
      if changes.network.high_risk_ports != [] do
        ["High-risk ports exposed: #{inspect(changes.network.high_risk_ports)}" | findings]
      else
        findings
      end

    findings
  end

  defp extract_actionable_items(changes) do
    items = []

    # Critical vulnerabilities need immediate action
    critical_vulns = Enum.filter(changes.vulnerabilities.new, &(&1.severity == :critical))

    items =
      items ++
        Enum.map(critical_vulns, fn vuln ->
          %{
            priority: :critical,
            type: :vulnerability,
            action: "Patch critical vulnerability: #{vuln.identifier}",
            details: vuln
          }
        end)

    # High-risk ports need investigation
    items =
      items ++
        Enum.map(changes.network.high_risk_ports, fn port ->
          %{
            priority: :high,
            type: :network,
            action: "Investigate and secure high-risk port: #{port}",
            details: %{port: port}
          }
        end)

    # Sort by priority
    Enum.sort_by(items, &priority_value(&1.priority))
  end

  defp priority_value(:critical), do: 0
  defp priority_value(:high), do: 1
  defp priority_value(:medium), do: 2
  defp priority_value(:low), do: 3

  # Private Functions - Pattern Analysis

  defp detect_trend(change_history) when length(change_history) < 3, do: :insufficient_data

  defp detect_trend(change_history) do
    recent_scores =
      change_history
      |> Enum.take(10)
      |> Enum.map(&Map.get(&1, :risk_score, 0))

    # avg_recent is calculated for future use
    _avg_recent = Enum.sum(recent_scores) / length(recent_scores)
    first_half = Enum.take(recent_scores, div(length(recent_scores), 2))
    second_half = Enum.drop(recent_scores, div(length(recent_scores), 2))

    avg_first = Enum.sum(first_half) / max(1, length(first_half))
    avg_second = Enum.sum(second_half) / max(1, length(second_half))

    cond do
      avg_second > avg_first * 1.2 -> :deteriorating
      avg_second < avg_first * 0.8 -> :improving
      true -> :stable
    end
  end

  defp calculate_change_velocity(change_history) when length(change_history) < 2, do: 0

  defp calculate_change_velocity(change_history) do
    recent = Enum.take(change_history, 5)

    changes_per_scan =
      recent
      |> Enum.map(fn c ->
        get_in(c, [:details, :assets, :stats, :net_change]) ||
          0 +
            get_in(c, [:details, :vulnerabilities, :stats, :net_change]) || 0
      end)

    Enum.sum(changes_per_scan) / length(changes_per_scan)
  end

  defp identify_patterns(change_history) do
    %{
      recurring_vulnerabilities: find_recurring_vulnerabilities(change_history),
      asset_churn: detect_asset_churn(change_history),
      time_patterns: detect_time_patterns(change_history)
    }
  end

  defp find_recurring_vulnerabilities(change_history) do
    change_history
    |> Enum.flat_map(fn c -> get_in(c, [:details, :vulnerabilities, :new]) || [] end)
    |> Enum.group_by(&vuln_identifier/1)
    |> Enum.filter(fn {_id, occurrences} -> length(occurrences) > 1 end)
    |> Enum.map(fn {id, occurrences} ->
      %{identifier: id, occurrences: length(occurrences)}
    end)
  end

  defp detect_asset_churn(change_history) do
    asset_changes =
      change_history
      |> Enum.map(fn c ->
        %{
          added: get_in(c, [:details, :assets, :stats, :total_added]) || 0,
          removed: get_in(c, [:details, :assets, :stats, :total_removed]) || 0
        }
      end)

    total_added = Enum.sum(Enum.map(asset_changes, & &1.added))
    total_removed = Enum.sum(Enum.map(asset_changes, & &1.removed))

    %{
      total_added: total_added,
      total_removed: total_removed,
      churn_rate: if(total_added > 0, do: total_removed / total_added, else: 0)
    }
  end

  defp detect_time_patterns(change_history) do
    # Analyze when changes typically occur
    timestamps =
      change_history
      |> Enum.map(&Map.get(&1, :timestamp))
      |> Enum.filter(&(&1 != nil))

    if timestamps != [] do
      hours = Enum.map(timestamps, &DateTime.to_time(&1).hour)

      most_active_hour =
        hours
        |> Enum.frequencies()
        |> Enum.max_by(fn {_hour, count} -> count end)
        |> elem(0)

      %{most_active_hour: most_active_hour}
    else
      %{most_active_hour: nil}
    end
  end

  defp detect_anomalies(change_history) when length(change_history) < 5, do: []

  defp detect_anomalies(change_history) do
    scores = Enum.map(change_history, &Map.get(&1, :risk_score, 0))
    mean = Enum.sum(scores) / length(scores)
    std_dev = calculate_std_dev(scores, mean)

    change_history
    |> Enum.filter(fn change ->
      score = Map.get(change, :risk_score, 0)
      abs(score - mean) > 2 * std_dev
    end)
    |> Enum.map(fn change ->
      %{
        timestamp: change.timestamp,
        risk_score: change.risk_score,
        deviation: change.risk_score - mean,
        summary: change.summary
      }
    end)
  end

  defp calculate_std_dev(values, mean) do
    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end

  defp generate_predictions(change_history) when length(change_history) < 10, do: %{}

  defp generate_predictions(change_history) do
    trend = detect_trend(change_history)
    velocity = calculate_change_velocity(change_history)

    %{
      next_scan_prediction: %{
        expected_changes: round(velocity),
        risk_trend: trend,
        confidence: min(0.7, length(change_history) / 20)
      }
    }
  end

  # Private Helper Functions

  defp count_assets(state) do
    state
    |> Map.get(:assets, [])
    |> length()
  end

  defp count_vulnerabilities(state) do
    state
    |> Map.get(:vulnerabilities, [])
    |> length()
  end

  defp calculate_base_score(change) do
    case change do
      %{significance: :critical} -> 1.0
      %{significance: :high} -> 0.7
      %{significance: :medium} -> 0.4
      %{significance: :low} -> 0.2
      _ -> 0.1
    end
  end

  defp calculate_context_multiplier(_change) do
    # In production, this would consider business context
    1.0
  end

  defp calculate_temporal_factor(change) do
    # Recent changes are weighted higher
    case Map.get(change, :timestamp) do
      nil ->
        1.0

      ts ->
        hours_ago = DateTime.diff(DateTime.utc_now(), ts, :hour)
        # Decay over a week
        max(0.5, 1.0 - hours_ago / 168)
    end
  end
end
