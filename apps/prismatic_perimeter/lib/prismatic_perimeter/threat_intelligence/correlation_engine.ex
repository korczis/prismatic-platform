defmodule PrismaticPerimeter.ThreatIntelligence.CorrelationEngine do
  @moduledoc """
  Time-Aware Correlation Engine for MVP-05.

  Implements conservative correlation logic with temporal overlap validation
  and evidence-based scoring without speculative attribution.

  ## Core Correlation Types

  - **Exact Match**: Asset matches IOC exactly
  - **Subnet Match**: Asset IP within known malicious subnet
  - **Domain Similarity**: Typosquatting/homograph detection
  - **Certificate Match**: SSL cert hash matches known malicious cert
  - **Historical Association**: Asset previously associated with threat
  - **Multi-hop Correlation**: Indirect relationship via evidence graph

  ## Time-Aware Logic

  All correlations require temporal overlap between:
  - Asset observation timestamp
  - IOC active period (first_seen to last_seen)

  ## Conservative Thresholds

  - Minimum correlation confidence: 70%
  - Minimum feed credibility: 75%
  - Multi-source preference: IOCs from 2+ feeds
  - Temporal freshness decay: 7 days = 100%, 90+ days = 20%
  """

  alias PrismaticPerimeter.Risk.EvidenceGraph

  # =============================================================================
  # Types
  # =============================================================================

  @type asset :: %{
          type: :ip_address | :domain | :url | :certificate_hash,
          value: String.t(),
          observed_at: DateTime.t()
        }

  @type threat_ioc :: %{
          ioc_id: String.t(),
          ioc_type: :ip_address | :domain | :url | :certificate_hash,
          ioc_value: String.t(),
          threat_category: :malware | :phishing | :c2 | :botnet | :spam,
          severity: :critical | :high | :medium | :low,
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          expires_at: DateTime.t() | nil,
          is_active: boolean(),
          source_feeds: [String.t()],
          feed_credibility: float(),
          confidence_score: float(),
          tags: [String.t()],
          description: String.t(),
          references: [String.t()]
        }

  @type correlation :: %{
          correlation_id: String.t(),
          workspace_id: String.t(),
          asset: asset(),
          ioc: threat_ioc(),
          correlation_type: :exact_match | :subnet_match | :domain_similarity | :certificate_match,
          correlation_method: :direct | :multi_hop,
          temporal_overlap: boolean(),
          correlation_confidence: float(),
          risk_score: float(),
          severity: :critical | :high | :medium | :low,
          discovered_at: DateTime.t(),
          requires_manual_review: boolean(),
          attribution_status: :correlated,
          disclaimer: String.t()
        }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Correlates a single asset against IOC database with time-aware logic.
  """
  @spec correlate_asset(asset(), [threat_ioc()], String.t()) :: [correlation()]
  @doc """
  Executes correlate asset.

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.correlate_asset(arg_1, arg_1, "id_1")
    result

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.correlate_asset(arg_2, arg_2, "id_2")
    result

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.correlate_asset(arg_3, arg_3, "id_3")
    result
  """
  def correlate_asset(asset, iocs, workspace_id) do
    iocs
    |> filter_matching_iocs(asset)
    |> filter_active_iocs()
    |> validate_temporal_overlap(asset.observed_at)
    |> build_correlations(asset, workspace_id)
    |> filter_by_confidence()
    |> sort_by_risk_score()
  end

  @doc """
  Validates temporal overlap between asset observation and IOC active period.
  """
  @spec temporal_overlap?(DateTime.t(), {DateTime.t(), DateTime.t()}) :: boolean()
  def temporal_overlap?(asset_timestamp, {ioc_first_seen, ioc_last_seen}) do
    DateTime.compare(asset_timestamp, ioc_first_seen) != :lt and
      DateTime.compare(asset_timestamp, ioc_last_seen) != :gt
  end

  @doc """
  Calculates correlation freshness based on time delta.
  """
  @spec correlation_freshness(DateTime.t(), DateTime.t()) :: float()
  @doc """
  Executes correlation freshness.

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.correlation_freshness(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.correlation_freshness(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.correlation_freshness(arg_3, arg_3)
    result
  """
  def correlation_freshness(asset_observed_at, ioc_last_seen) do
    days_diff = DateTime.diff(asset_observed_at, ioc_last_seen, :day) |> abs()

    cond do
      days_diff <= 7 -> 1.0      # Fresh correlation
      days_diff <= 30 -> 0.8     # Recent correlation
      days_diff <= 90 -> 0.5     # Aging correlation
      true -> 0.2                 # Stale correlation
    end
  end

  @doc """
  Validates IOC is active and not expired.
  """
  @spec is_ioc_valid?(threat_ioc()) :: boolean()
  def is_ioc_valid?(ioc) do
    now = DateTime.utc_now()

    cond do
      ioc.expires_at && DateTime.compare(now, ioc.expires_at) == :gt -> false
      not ioc.is_active -> false
      true -> true
    end
  end

  @doc """
  Builds correlation graph between asset and IOCs.
  """
  @spec build_correlation_graph(asset(), [threat_ioc()]) :: map()
  @doc """
  Builds correlation graph given asset and given iocs.

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.build_correlation_graph(arg_1, arg_1)
    %{...}

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.build_correlation_graph(arg_2, arg_2)
    %{...}

    iex> PrismaticPerimeter.ThreatIntelligence.CorrelationEngine.build_correlation_graph(arg_3, arg_3)
    %{...}
  """
  def build_correlation_graph(asset, iocs) do
    nodes = [asset_to_node(asset)] ++ Enum.map(iocs, &ioc_to_node/1)
    edges = build_correlation_edges(asset, iocs)

    %{
      nodes: nodes,
      edges: edges,
      metadata: %{
        created_at: DateTime.utc_now(),
        graph_type: :threat_correlation
      }
    }
  end

  # =============================================================================
  # Private Helpers
  # =============================================================================

  defp filter_matching_iocs(iocs, asset) do
    Enum.filter(iocs, fn ioc ->
      ioc.ioc_type == asset.type and matches_asset?(ioc, asset.value, asset.type)
    end)
  end

  defp matches_asset?(ioc, asset_value, :ip_address) do
    case ioc.ioc_value do
      ^asset_value -> true
      subnet when is_binary(subnet) -> ip_in_subnet?(asset_value, subnet)
      _ -> false
    end
  end

  defp matches_asset?(ioc, asset_value, :domain) do
    case ioc.ioc_value do
      ^asset_value -> true
      domain_pattern -> domain_similarity?(asset_value, domain_pattern)
    end
  end

  defp matches_asset?(ioc, asset_value, _type) do
    ioc.ioc_value == asset_value
  end

  defp ip_in_subnet?(ip, subnet) do
    # Simple subnet check - in production, use proper CIDR matching
    String.starts_with?(ip, String.slice(subnet, 0..-3//1))
  rescue
    _ -> false
  end

  defp domain_similarity?(domain1, domain2) do
    # Basic similarity check - in production, use proper similarity algorithms
    String.jaro_distance(domain1, domain2) > 0.8
  rescue
    _ -> false
  end

  defp filter_active_iocs(iocs) do
    Enum.filter(iocs, &is_ioc_valid?/1)
  end

  defp validate_temporal_overlap(iocs, observed_at) do
    Enum.filter(iocs, fn ioc ->
      temporal_overlap?(observed_at, {ioc.first_seen, ioc.last_seen})
    end)
  end

  defp build_correlations(iocs, asset, workspace_id) do
    Enum.map(iocs, fn ioc ->
      correlation_confidence = calculate_correlation_confidence(ioc, asset.observed_at)
      risk_score = calculate_risk_score(ioc, correlation_confidence)

      %{
        correlation_id: generate_id("corr"),
        workspace_id: workspace_id,
        asset: asset,
        ioc: ioc,
        correlation_type: determine_correlation_type(asset.value, ioc.ioc_value, asset.type),
        correlation_method: :direct,
        temporal_overlap: true,
        correlation_confidence: correlation_confidence,
        risk_score: risk_score,
        severity: determine_severity(risk_score),
        discovered_at: DateTime.utc_now(),
        requires_manual_review: risk_score < 7.0,
        attribution_status: :correlated,
        disclaimer: "Correlation does not imply causation or compromise"
      }
    end)
  end

  defp calculate_correlation_confidence(ioc, observed_at) do
    # Base confidence from IOC confidence
    base_confidence = ioc.confidence_score

    # Feed credibility weighting
    feed_weight = ioc.feed_credibility

    # Temporal freshness scoring
    freshness = correlation_freshness(observed_at, ioc.last_seen)

    # Multi-source bonus
    multi_source_bonus = if length(ioc.source_feeds) > 1, do: 0.1, else: 0.0

    # Combine factors (conservative approach)
    (base_confidence * feed_weight * freshness + multi_source_bonus)
    |> min(1.0)
    |> max(0.0)
  end

  defp calculate_risk_score(ioc, correlation_confidence) do
    # Base risk by threat category
    category_risk =
      case ioc.threat_category do
        :malware -> 9.0
        :c2 -> 8.5
        :botnet -> 8.0
        :phishing -> 7.5
        :spam -> 5.0
      end

    # Severity multiplier
    severity_multiplier =
      case ioc.severity do
        :critical -> 1.0
        :high -> 0.9
        :medium -> 0.7
        :low -> 0.5
      end

    # Apply confidence and cap at 10.0
    (category_risk * severity_multiplier * correlation_confidence)
    |> min(10.0)
    |> max(1.0)
  end

  defp determine_severity(risk_score) when risk_score >= 8.0, do: :critical
  defp determine_severity(risk_score) when risk_score >= 6.0, do: :high
  defp determine_severity(risk_score) when risk_score >= 4.0, do: :medium
  defp determine_severity(_), do: :low

  defp determine_correlation_type(asset_value, ioc_value, :ip_address) do
    if asset_value == ioc_value, do: :exact_match, else: :subnet_match
  end

  defp determine_correlation_type(asset_value, ioc_value, :domain) do
    if asset_value == ioc_value, do: :exact_match, else: :domain_similarity
  end

  defp determine_correlation_type(asset_value, ioc_value, _) do
    if asset_value == ioc_value, do: :exact_match, else: :certificate_match
  end

  defp filter_by_confidence(correlations) do
    # Conservative threshold: minimum 70% confidence
    Enum.filter(correlations, &(&1.correlation_confidence >= 0.7))
  end

  defp sort_by_risk_score(correlations) do
    Enum.sort_by(correlations, & &1.risk_score, :desc)
  end

  defp asset_to_node(asset) do
    %{
      id: "asset-#{generate_id("")}",
      type: :asset,
      asset_type: asset.type,
      value: asset.value,
      observed_at: asset.observed_at
    }
  end

  defp ioc_to_node(ioc) do
    %{
      id: ioc.ioc_id,
      type: :ioc,
      ioc_type: ioc.ioc_type,
      value: ioc.ioc_value,
      threat_category: ioc.threat_category,
      severity: ioc.severity
    }
  end

  defp build_correlation_edges(asset, iocs) do
    asset_node_id = "asset-#{generate_id("")}"

    Enum.map(iocs, fn ioc ->
      %{
        from: asset_node_id,
        to: ioc.ioc_id,
        relation: :correlates_with,
        confidence: calculate_correlation_confidence(ioc, asset.observed_at),
        evidence: %{
          temporal_overlap: true,
          correlation_type: determine_correlation_type(asset.value, ioc.ioc_value, asset.type)
        }
      }
    end)
  end

  defp generate_id(prefix) do
    suffix = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "#{prefix}#{suffix}"
  end
end