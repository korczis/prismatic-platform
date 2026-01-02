defmodule PrismaticOsintSources.Features.EntityExtractor do
  @moduledoc """
  Entity feature extraction using visitor intelligence patterns.

  Extracts and scores features from OSINT entities including:
  - Threat indicators
  - Relationship mapping
  - Temporal patterns
  - Behavioral signatures

  ## Pattern Source
  Adapted from PrismaticVisitorIntelligence.Features.IntentExtractor
  ARCHER SUPREME Evolution - Feature extraction architecture
  """

  require Logger

  @type entity :: map()
  @type features :: %{
          threat_indicators: map(),
          relationship_score: float(),
          temporal_patterns: map(),
          confidence_score: float(),
          behavioral_signatures: list()
        }

  @doc """
  Extracts comprehensive features from an OSINT entity.
  """
  @spec extract_features(entity()) :: features()
  @doc """
  Executes extract features.

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_features(arg_1)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_features(arg_2)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_features(arg_3)
    result
  """
  def extract_features(entity) do
    %{
      threat_indicators: extract_threat_indicators(entity),
      relationship_score: calculate_relationship_score(entity),
      temporal_patterns: analyze_temporal_patterns(entity),
      confidence_score: compute_confidence(entity),
      behavioral_signatures: extract_behavioral_signatures(entity)
    }
  end

  @doc """
  Extracts threat indicators from an entity.
  """
  @spec extract_threat_indicators(entity()) :: map()
  @doc """
  Executes extract threat indicators.

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_threat_indicators(arg_1)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_threat_indicators(arg_2)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_threat_indicators(arg_3)
    result
  """
  def extract_threat_indicators(entity) do
    %{
      malicious_domains: detect_malicious_domains(entity),
      suspicious_ips: detect_suspicious_ips(entity),
      threat_keywords: extract_threat_keywords(entity),
      ioc_matches: match_indicators_of_compromise(entity),
      risk_level: calculate_risk_level(entity)
    }
  end

  @doc """
  Calculates relationship score based on entity connections.
  """
  @spec calculate_relationship_score(entity()) :: float()
  @doc """
  Calculates relationship score given entity.

    iex> PrismaticOsintSources.Features.EntityExtractor.calculate_relationship_score(arg_1)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.calculate_relationship_score(arg_2)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.calculate_relationship_score(arg_3)
    result
  """
  def calculate_relationship_score(entity) do
    connections = Map.get(entity, :connections, [])

    if Enum.empty?(connections) do
      0.0
    else
      scores = Enum.map(connections, &score_connection/1)
      Enum.sum(scores) / length(scores)
    end
  end

  @doc """
  Analyzes temporal patterns in entity activity.
  """
  @spec analyze_temporal_patterns(entity()) :: map()
  @doc """
  Executes analyze temporal patterns.

    iex> PrismaticOsintSources.Features.EntityExtractor.analyze_temporal_patterns(arg_1)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.analyze_temporal_patterns(arg_2)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.analyze_temporal_patterns(arg_3)
    result
  """
  def analyze_temporal_patterns(entity) do
    timestamps = extract_timestamps(entity)

    %{
      activity_frequency: calculate_activity_frequency(timestamps),
      peak_hours: identify_peak_hours(timestamps),
      time_zone_pattern: detect_time_zone_pattern(timestamps),
      burst_detection: detect_activity_bursts(timestamps),
      regularity_score: calculate_regularity_score(timestamps)
    }
  end

  @doc """
  Computes overall confidence score for the extracted features.
  """
  @spec compute_confidence(entity()) :: float()
  @doc """
  Computes confidence given entity.

    iex> PrismaticOsintSources.Features.EntityExtractor.compute_confidence(arg_1)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.compute_confidence(arg_2)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.compute_confidence(arg_3)
    result
  """
  def compute_confidence(entity) do
    factors = [
      source_reliability_factor(entity),
      data_completeness_factor(entity),
      corroboration_factor(entity),
      temporal_consistency_factor(entity),
      attribution_confidence_factor(entity)
    ]

    # Weighted average with diminishing returns
    weighted_sum =
      factors
      |> Enum.with_index()
      |> Enum.map(fn {factor, index} ->
        weight = :math.pow(0.9, index)
        factor * weight
      end)
      |> Enum.sum()

    total_weight =
      0..4
      |> Enum.map(&:math.pow(0.9, &1))
      |> Enum.sum()

    min(weighted_sum / total_weight, 1.0)
  end

  @doc """
  Extracts behavioral signatures from entity patterns.
  """
  @spec extract_behavioral_signatures(entity()) :: list()
  @doc """
  Executes extract behavioral signatures.

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_behavioral_signatures(arg_1)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_behavioral_signatures(arg_2)
    result

    iex> PrismaticOsintSources.Features.EntityExtractor.extract_behavioral_signatures(arg_3)
    result
  """
  def extract_behavioral_signatures(entity) do
    signatures = []

    signatures =
      if automated_behavior?(entity),
        do: ["automated_activity" | signatures],
        else: signatures

    signatures =
      if reconnaissance_pattern?(entity),
        do: ["reconnaissance" | signatures],
        else: signatures

    signatures =
      if data_exfiltration_pattern?(entity),
        do: ["data_exfiltration" | signatures],
        else: signatures

    signatures =
      if lateral_movement_pattern?(entity),
        do: ["lateral_movement" | signatures],
        else: signatures

    signatures =
      if persistence_mechanism?(entity),
        do: ["persistence" | signatures],
        else: signatures

    Enum.reverse(signatures)
  end

  # Private helper functions

  defp detect_malicious_domains(entity) do
    domains = get_domains(entity)

    Enum.filter(domains, fn domain ->
      suspicious_tld?(domain) ||
        dga_pattern?(domain) ||
        typosquatting?(domain) ||
        blacklisted?(domain)
    end)
  end

  defp detect_suspicious_ips(entity) do
    ips = get_ips(entity)

    Enum.filter(ips, fn ip ->
      tor_exit_node?(ip) ||
        known_c2_server?(ip) ||
        suspicious_geolocation?(ip) ||
        abnormal_port_activity?(ip)
    end)
  end

  defp extract_threat_keywords(entity) do
    content = Map.get(entity, :content, "")

    threat_terms = [
      "exploit",
      "vulnerability",
      "zero-day",
      "backdoor",
      "trojan",
      "ransomware",
      "phishing",
      "malware",
      "command and control",
      "c2",
      "exfiltration",
      "breach"
    ]

    Enum.filter(threat_terms, &String.contains?(String.downcase(content), &1))
  end

  defp match_indicators_of_compromise(entity) do
    # Match against known IOC patterns
    %{
      file_hashes: extract_file_hashes(entity),
      registry_keys: extract_registry_keys(entity),
      mutex_names: extract_mutex_names(entity),
      user_agents: extract_suspicious_user_agents(entity)
    }
  end

  defp calculate_risk_level(entity) do
    threat_count =
      entity
      |> extract_threat_indicators()
      |> Map.values()
      |> Enum.flat_map(fn
        list when is_list(list) -> list
        map when is_map(map) -> Map.values(map) |> List.flatten()
        _ -> []
      end)
      |> length()

    cond do
      threat_count >= 10 -> :critical
      threat_count >= 5 -> :high
      threat_count >= 2 -> :medium
      threat_count >= 1 -> :low
      true -> :none
    end
  end

  defp score_connection(connection) do
    base_score = 0.5

    adjustments = [
      if(Map.get(connection, :verified, nil), do: 0.2, else: 0),
      if(Map.get(connection, :bidirectional, nil), do: 0.1, else: 0),
      if(Map.get(connection, :frequency, nil) > 5, do: 0.1, else: 0),
      if(Map.get(connection, :recent, nil), do: 0.1, else: 0)
    ]

    min(base_score + Enum.sum(adjustments), 1.0)
  end

  defp extract_timestamps(entity) do
    Map.get(entity, :timestamps, [])
    |> Enum.map(&parse_timestamp/1)
    |> Enum.filter(& &1)
  end

  defp calculate_activity_frequency(timestamps) do
    if length(timestamps) < 2 do
      0.0
    else
      time_span = calculate_time_span(timestamps)
      length(timestamps) / max(time_span, 1)
    end
  end

  defp identify_peak_hours(timestamps) do
    timestamps
    |> Enum.map(&DateTime.to_time/1)
    |> Enum.map(&Time.to_erl/1)
    |> Enum.map(fn {hour, _, _} -> hour end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_hour, count} -> count end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {hour, _} -> hour end)
  end

  defp detect_time_zone_pattern(timestamps) do
    # Analyze timestamp distribution to detect likely time zone
    hours =
      timestamps
      |> Enum.map(&DateTime.to_time/1)
      |> Enum.map(&Time.to_erl/1)
      |> Enum.map(fn {hour, _, _} -> hour end)

    working_hours = Enum.count(hours, &(&1 >= 9 and &1 <= 17))
    total = length(hours)

    cond do
      total == 0 -> :unknown
      working_hours / total > 0.7 -> :business_hours
      working_hours / total < 0.3 -> :after_hours
      true -> :mixed
    end
  end

  defp detect_activity_bursts(timestamps) do
    timestamps
    |> Enum.chunk_every(5, 1, :discard)
    |> Enum.map(&calculate_burst_score/1)
    |> Enum.filter(&(&1 > 0.7))
    |> length()
  end

  defp calculate_regularity_score(timestamps) do
    if length(timestamps) < 3 do
      0.0
    else
      intervals =
        timestamps
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> DateTime.diff(b, a) end)

      if Enum.empty?(intervals) do
        0.0
      else
        mean = Enum.sum(intervals) / length(intervals)

        variance =
          intervals
          |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
          |> Enum.sum()
          |> Kernel./(length(intervals))

        std_dev = :math.sqrt(variance)
        cv = if mean != 0, do: std_dev / abs(mean), else: 0

        # Lower coefficient of variation means more regular
        max(0, 1 - cv)
      end
    end
  end

  defp source_reliability_factor(entity) do
    case Map.get(entity, :source_type) do
      :verified -> 1.0
      :trusted -> 0.8
      :known -> 0.6
      :unknown -> 0.3
      _ -> 0.1
    end
  end

  defp data_completeness_factor(entity) do
    required_fields = [:id, :source, :content, :timestamp]
    present_fields = Enum.count(required_fields, &Map.has_key?(entity, &1))
    present_fields / length(required_fields)
  end

  defp corroboration_factor(entity) do
    corroboration_count = Map.get(entity, :corroboration_count, 0)
    min(corroboration_count / 5, 1.0)
  end

  defp temporal_consistency_factor(entity) do
    timestamps = extract_timestamps(entity)
    if length(timestamps) < 2, do: 0.5, else: calculate_regularity_score(timestamps)
  end

  defp attribution_confidence_factor(entity) do
    Map.get(entity, :attribution_confidence, 0.5)
  end

  # Behavioral pattern detection

  defp automated_behavior?(entity) do
    patterns = Map.get(entity, :behavioral_patterns, %{})

    Map.get(patterns, :request_frequency, nil) > 100 ||
      Map.get(patterns, :user_agent_consistency, nil) == 1.0 ||
      Map.get(patterns, :timing_precision, nil) > 0.95
  end

  defp reconnaissance_pattern?(entity) do
    activities = Map.get(entity, :activities, [])

    Enum.any?(activities, fn act ->
      String.contains?(act, ["scan", "probe", "enumerate", "discovery"])
    end)
  end

  defp data_exfiltration_pattern?(entity) do
    network = Map.get(entity, :network_activity, %{})

    Map.get(network, :outbound_volume, nil) > 1_000_000 ||
      Map.get(network, :suspicious_destinations, nil) > 0 ||
      (Map.get(network, :encrypted_channels, nil) && Map.get(network, :unusual_hours, nil))
  end

  defp lateral_movement_pattern?(entity) do
    connections = Map.get(entity, :internal_connections, [])

    length(connections) > 5 &&
      Enum.any?(connections, fn conn -> Map.get(conn, :privileged, nil) end)
  end

  defp persistence_mechanism?(entity) do
    indicators = Map.get(entity, :persistence_indicators, [])

    Enum.any?(indicators, fn ind ->
      ind in ["scheduled_task", "registry_run_key", "service_creation", "startup_folder"]
    end)
  end

  # Utility functions

  defp get_domains(entity) do
    Map.get(entity, :domains, [])
  end

  defp get_ips(entity) do
    Map.get(entity, :ips, [])
  end

  defp suspicious_tld?(domain) do
    suspicious_tlds = [".tk", ".ml", ".ga", ".cf", ".click", ".download", ".review"]
    Enum.any?(suspicious_tlds, &String.ends_with?(domain, &1))
  end

  defp dga_pattern?(domain) do
    # Check for domain generation algorithm patterns
    consonant_ratio = calculate_consonant_ratio(domain)
    length_check = String.length(domain) > 15
    entropy_check = calculate_entropy(domain) > 4.0

    consonant_ratio > 0.7 && length_check && entropy_check
  end

  defp typosquatting?(_domain) do
    # Would check against known legitimate domains
    false
  end

  defp blacklisted?(_domain) do
    # Would check against threat intelligence feeds
    false
  end

  defp tor_exit_node?(_ip) do
    # Would check against Tor exit node list
    false
  end

  defp known_c2_server?(_ip) do
    # Would check against known C2 infrastructure
    false
  end

  defp suspicious_geolocation?(_ip) do
    # Would check for suspicious geographic locations
    false
  end

  defp abnormal_port_activity?(_ip) do
    # Would analyze port scan patterns
    false
  end

  defp extract_file_hashes(entity) do
    content = Map.get(entity, :content, "")

    Regex.scan(~r/\b[a-f0-9]{32}\b|\b[a-f0-9]{40}\b|\b[a-f0-9]{64}\b/i, content)
    |> Enum.map(&List.first/1)
  end

  defp extract_registry_keys(entity) do
    content = Map.get(entity, :content, "")

    Regex.scan(~r/HKEY_[A-Z_]+\\[\\a-zA-Z0-9_]+/i, content)
    |> Enum.map(&List.first/1)
  end

  defp extract_mutex_names(entity) do
    content = Map.get(entity, :content, "")

    Regex.scan(~r/Global\\[a-zA-Z0-9_-]+|Local\\[a-zA-Z0-9_-]+/i, content)
    |> Enum.map(&List.first/1)
  end

  defp extract_suspicious_user_agents(entity) do
    user_agents = Map.get(entity, :user_agents, [])

    Enum.filter(user_agents, fn ua ->
      String.contains?(ua, ["bot", "crawler", "spider"]) ||
        String.length(ua) < 10 ||
        String.length(ua) > 500
    end)
  end

  defp parse_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp parse_timestamp(%DateTime{} = dt), do: dt
  defp parse_timestamp(_), do: nil

  defp calculate_time_span([]), do: 0
  defp calculate_time_span([_]), do: 0

  defp calculate_time_span(timestamps) do
    sorted = Enum.sort(timestamps, DateTime)
    first = List.first(sorted)
    last = List.last(sorted)
    # Convert to hours
    DateTime.diff(last, first, :second) / 3600
  end

  defp calculate_burst_score(timestamps) do
    if length(timestamps) < 2 do
      0.0
    else
      intervals =
        timestamps
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> DateTime.diff(b, a, :second) end)

      avg_interval = Enum.sum(intervals) / length(intervals)
      if avg_interval < 60, do: 1.0, else: 60 / avg_interval
    end
  end

  defp calculate_consonant_ratio(domain) do
    letters = String.replace(domain, ~r/[^a-zA-Z]/, "")

    case letters do
      "" ->
        0.0

      _ ->
        consonants = String.replace(letters, ~r/[aeiouAEIOU]/, "")
        String.length(consonants) / String.length(letters)
    end
  end

  defp calculate_entropy(string) do
    case string do
      "" ->
        0.0

      _ ->
        frequencies =
          string
          |> String.graphemes()
          |> Enum.frequencies()

        total = String.length(string)

        frequencies
        |> Map.values()
        |> Enum.map(fn count ->
          p = count / total
          -p * :math.log2(p)
        end)
        |> Enum.sum()
    end
  end
end
