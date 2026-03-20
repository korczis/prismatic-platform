# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Risk.EvidenceChain do
  @moduledoc """
  Evidence Chain for Risk Factor Explainability.

  Tracks and links evidence for each risk factor, providing full explainability
  for risk scores. Each piece of evidence is traceable to its source data,
  enabling audit trails and compliance reporting.

  ## Evidence Structure

  ```
  +-----------------------------------------------------------------+
  |                      EVIDENCE CHAIN                              |
  +-----------------------------------------------------------------+
  |                                                                  |
  |  [Risk Factor: Network Security]                                 |
  |       |                                                          |
  |       +---> [Finding: Port 22 exposed]                          |
  |       |         |                                                |
  |       |         +---> Source: Shodan scan                       |
  |       |         +---> Timestamp: 2025-01-28T10:00:00Z           |
  |       |         +---> Confidence: 0.95                          |
  |       |         +---> Impact: +0.15 to factor score             |
  |       |                                                          |
  |       +---> [Finding: Telnet service active]                    |
  |                 |                                                |
  |                 +---> Source: Service detection                 |
  |                 +---> Corroboration: Censys, Nmap               |
  |                 +---> Severity: Critical                        |
  |                 +---> Impact: +0.35 to factor score             |
  |                                                                  |
  +-----------------------------------------------------------------+
  ```

  ## Usage

      # Create an evidence chain for a risk assessment
      chain = EvidenceChain.new("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Add evidence for a risk factor
      chain = EvidenceChain.add_evidence(chain, :network_security, %{
        finding_id: "NS-001",
        source: :shodan,
        description: "SSH port exposed on public IP",
        severity: :high,
        confidence: 0.95,
        raw_data: %{port: 22, protocol: "ssh"}
      })

      # Get factor explanation
      {:ok, explanation} = EvidenceChain.explain_factor(chain, :network_security)

      # Generate audit trail
      {:ok, audit} = EvidenceChain.audit_trail(chain)
  """

  require Logger

  @type evidence_id :: String.t()
  @type factor_name :: atom()
  @type severity :: :critical | :high | :medium | :low | :minimal

  @type evidence_item :: %{
          id: evidence_id(),
          factor: factor_name(),
          source: atom(),
          source_id: String.t() | nil,
          description: String.t(),
          severity: severity(),
          confidence: float(),
          impact: float(),
          raw_data: map(),
          timestamp: DateTime.t(),
          corroborating_sources: [atom()],
          metadata: map()
        }

  @type factor_evidence :: %{
          factor: factor_name(),
          items: [evidence_item()],
          total_impact: float(),
          confidence: float(),
          item_count: non_neg_integer()
        }

  @type chain :: %{
          domain: String.t(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          factors: %{factor_name() => factor_evidence()},
          total_evidence_count: non_neg_integer(),
          hash: String.t() | nil
        }

  @type explanation :: %{
          factor: factor_name(),
          summary: String.t(),
          evidence_items: [map()],
          total_impact: float(),
          confidence: float(),
          recommendations: [String.t()]
        }

  @type audit_entry :: %{
          id: evidence_id(),
          timestamp: DateTime.t(),
          factor: factor_name(),
          source: atom(),
          description: String.t(),
          impact: float(),
          hash: String.t()
        }

  # Risk factors with their weights
  @risk_factors %{
    network_security: %{weight: 0.20, name: "Network Security"},
    application_security: %{weight: 0.20, name: "Application Security"},
    patching_cadence: %{weight: 0.15, name: "Patching Cadence"},
    dns_email_security: %{weight: 0.10, name: "DNS/Email Security"},
    threat_intelligence: %{weight: 0.15, name: "Threat Intelligence"},
    compliance: %{weight: 0.10, name: "Compliance"},
    cloud_security: %{weight: 0.10, name: "Cloud Security"}
  }

  # Severity to impact multipliers
  @severity_impact %{
    critical: 1.0,
    high: 0.7,
    medium: 0.4,
    low: 0.2,
    minimal: 0.05
  }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Creates a new evidence chain for a domain.

  ## Examples

      chain = EvidenceChain.new("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec new(String.t()) :: chain()
  def new(domain) do
    now = DateTime.utc_now()

    factors =
      @risk_factors
      |> Map.keys()
      |> Enum.map(fn factor ->
        {factor,
         %{
           factor: factor,
           items: [],
           total_impact: 0.0,
           confidence: 0.5,
           item_count: 0
         }}
      end)
      |> Map.new()

    %{
      domain: domain,
      created_at: now,
      updated_at: now,
      factors: factors,
      total_evidence_count: 0,
      hash: nil
    }
  end

  @doc """
  Adds evidence to a specific risk factor in the chain.

  ## Parameters

  - `chain` - The evidence chain
  - `factor` - Risk factor atom (e.g., `:network_security`)
  - `evidence` - Evidence map with required fields

  ## Required Evidence Fields

  - `:source` - Source of the evidence (e.g., `:shodan`, `:virustotal`)
  - `:description` - Human-readable description
  - `:severity` - Severity level

  ## Optional Evidence Fields

  - `:finding_id` - Unique identifier for the finding
  - `:source_id` - ID from the source system
  - `:confidence` - Confidence level (0.0-1.0), default 0.8
  - `:raw_data` - Original data from source
  - `:corroborating_sources` - List of additional sources
  - `:metadata` - Additional metadata

  ## Examples

      chain = EvidenceChain.add_evidence(chain, :network_security, %{
        source: :shodan,
        description: "SSH exposed on port 22",
        severity: :high,
        raw_data: %{port: 22}
      })
  """
  @spec add_evidence(chain(), factor_name(), map()) :: chain()
  def add_evidence(chain, factor, evidence) when is_atom(factor) and is_map(evidence) do
    unless Map.has_key?(@risk_factors, factor) do
      Logger.warning("[EvidenceChain] Unknown risk factor: #{inspect(factor)}")
      chain
    else
      evidence_item = build_evidence_item(factor, evidence)
      add_evidence_item(chain, factor, evidence_item)
    end
  end

  @doc """
  Adds multiple evidence items to a factor at once.

  ## Examples

      chain = EvidenceChain.add_evidence_batch(chain, :network_security, [
        %{source: :shodan, description: "Port 22 exposed", severity: :high},
        %{source: :censys, description: "Port 23 exposed", severity: :critical}
      ])
  """
  @spec add_evidence_batch(chain(), factor_name(), [map()]) :: chain()
  def add_evidence_batch(chain, factor, evidence_list) when is_list(evidence_list) do
    Enum.reduce(evidence_list, chain, fn evidence, acc ->
      add_evidence(acc, factor, evidence)
    end)
  end

  @doc """
  Returns explanation for a specific risk factor.

  Provides human-readable summary of evidence contributing to the factor score.

  ## Examples

      {:ok, explanation} = EvidenceChain.explain_factor(chain, :network_security)
  """
  @spec explain_factor(chain(), factor_name()) :: {:ok, explanation()} | {:error, term()}
  def explain_factor(chain, factor) when is_atom(factor) do
    case Map.get(chain.factors, factor) do
      nil ->
        {:error, :unknown_factor}

      factor_evidence ->
        explanation = build_explanation(factor, factor_evidence)
        {:ok, explanation}
    end
  end

  @doc """
  Returns full explanation for all risk factors.

  ## Examples

      {:ok, explanations} = EvidenceChain.explain_all(chain)
  """
  @spec explain_all(chain()) :: {:ok, [explanation()]}
  def explain_all(chain) do
    explanations =
      @risk_factors
      |> Map.keys()
      |> Enum.map(fn factor ->
        factor_evidence = Map.get(chain.factors, factor)
        build_explanation(factor, factor_evidence)
      end)
      |> Enum.sort_by(& &1.total_impact, :desc)

    {:ok, explanations}
  end

  @doc """
  Generates audit trail for compliance and reporting.

  ## Examples

      {:ok, audit} = EvidenceChain.audit_trail(chain)
  """
  @spec audit_trail(chain()) :: {:ok, [audit_entry()]}
  def audit_trail(chain) do
    entries =
      chain.factors
      |> Enum.flat_map(fn {_factor, factor_evidence} ->
        Enum.map(factor_evidence.items, fn item ->
          %{
            id: item.id,
            timestamp: item.timestamp,
            factor: item.factor,
            source: item.source,
            description: item.description,
            impact: item.impact,
            hash: hash_evidence(item)
          }
        end)
      end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

    {:ok, entries}
  end

  @doc """
  Links evidence from one factor to another, establishing a relationship.

  ## Examples

      chain = EvidenceChain.link_evidence(chain, "evidence-123", "evidence-456", :causes)
  """
  @spec link_evidence(chain(), evidence_id(), evidence_id(), atom()) :: chain()
  def link_evidence(chain, from_id, to_id, relationship_type) do
    # Find the evidence items
    from_item = find_evidence_item(chain, from_id)
    to_item = find_evidence_item(chain, to_id)

    case {from_item, to_item} do
      {nil, _} ->
        Logger.warning("[EvidenceChain] Source evidence not found: #{from_id}")
        chain

      {_, nil} ->
        Logger.warning("[EvidenceChain] Target evidence not found: #{to_id}")
        chain

      {from, _to} ->
        # Update metadata to record the link
        updated_metadata =
          Map.update(from.metadata, :links, [{to_id, relationship_type}], fn links ->
            [{to_id, relationship_type} | links]
          end)

        update_evidence_item(chain, from.factor, from.id, %{metadata: updated_metadata})
    end
  end

  @doc """
  Returns the evidence chain summary statistics.

  ## Examples

      {:ok, stats} = EvidenceChain.stats(chain)
  """
  @spec stats(chain()) :: {:ok, map()}
  def stats(chain) do
    factor_stats =
      chain.factors
      |> Enum.map(fn {factor, evidence} ->
        {factor,
         %{
           item_count: evidence.item_count,
           total_impact: Float.round(evidence.total_impact, 3),
           confidence: Float.round(evidence.confidence, 3),
           sources:
             evidence.items
             |> Enum.map(& &1.source)
             |> Enum.uniq()
         }}
      end)
      |> Map.new()

    {:ok,
     %{
       domain: chain.domain,
       created_at: chain.created_at,
       updated_at: chain.updated_at,
       total_evidence_count: chain.total_evidence_count,
       factors: factor_stats,
       integrity_hash: chain.hash
     }}
  end

  @doc """
  Calculates the integrity hash for the entire evidence chain.

  Used for tamper detection and audit compliance.

  ## Examples

      chain = EvidenceChain.calculate_hash(chain)
  """
  @spec calculate_hash(chain()) :: chain()
  def calculate_hash(chain) do
    hash_data =
      chain.factors
      |> Enum.flat_map(fn {_factor, evidence} ->
        Enum.map(evidence.items, &hash_evidence/1)
      end)
      |> Enum.join("|")

    hash = :crypto.hash(:sha256, hash_data) |> Base.encode16(case: :lower)

    %{chain | hash: hash, updated_at: DateTime.utc_now()}
  end

  @doc """
  Gets evidence items for a specific factor.

  ## Examples

      {:ok, items} = EvidenceChain.get_factor_evidence(chain, :network_security)
  """
  @spec get_factor_evidence(chain(), factor_name()) :: {:ok, [evidence_item()]} | {:error, term()}
  def get_factor_evidence(chain, factor) do
    case Map.get(chain.factors, factor) do
      nil -> {:error, :unknown_factor}
      factor_evidence -> {:ok, factor_evidence.items}
    end
  end

  @doc """
  Gets evidence items by source.

  ## Examples

      {:ok, items} = EvidenceChain.get_evidence_by_source(chain, :shodan)
  """
  @spec get_evidence_by_source(chain(), atom()) :: {:ok, [evidence_item()]}
  def get_evidence_by_source(chain, source) do
    items =
      chain.factors
      |> Enum.flat_map(fn {_factor, evidence} ->
        Enum.filter(evidence.items, fn item -> item.source == source end)
      end)

    {:ok, items}
  end

  @doc """
  Gets evidence items by severity.

  ## Examples

      {:ok, critical_items} = EvidenceChain.get_evidence_by_severity(chain, :critical)
  """
  @spec get_evidence_by_severity(chain(), severity()) :: {:ok, [evidence_item()]}
  def get_evidence_by_severity(chain, severity) do
    items =
      chain.factors
      |> Enum.flat_map(fn {_factor, evidence} ->
        Enum.filter(evidence.items, fn item -> item.severity == severity end)
      end)

    {:ok, items}
  end

  @doc """
  Returns the risk factors configuration.

  ## Examples

      factors = EvidenceChain.risk_factors()
  """
  @spec risk_factors() :: map()
  def risk_factors, do: @risk_factors

  @doc """
  Converts evidence chain to a map for JSON serialization.

  ## Examples

      map = EvidenceChain.to_map(chain)
  """
  @spec to_map(chain()) :: map()
  def to_map(chain) do
    factors_map =
      chain.factors
      |> Enum.map(fn {factor, evidence} ->
        {factor,
         %{
           factor: evidence.factor,
           items:
             Enum.map(evidence.items, fn item ->
               item
               |> Map.update!(:timestamp, &DateTime.to_iso8601/1)
             end),
           total_impact: evidence.total_impact,
           confidence: evidence.confidence,
           item_count: evidence.item_count
         }}
      end)
      |> Map.new()

    %{
      domain: chain.domain,
      created_at: DateTime.to_iso8601(chain.created_at),
      updated_at: DateTime.to_iso8601(chain.updated_at),
      factors: factors_map,
      total_evidence_count: chain.total_evidence_count,
      hash: chain.hash
    }
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  @spec build_evidence_item(factor_name(), map()) :: evidence_item()
  defp build_evidence_item(factor, evidence) do
    severity = Map.get(evidence, :severity, :medium)
    confidence = Map.get(evidence, :confidence, 0.8)
    impact = calculate_impact(severity, confidence)

    %{
      id: Map.get(evidence, :finding_id) || generate_id(),
      factor: factor,
      source: Map.fetch!(evidence, :source),
      source_id: Map.get(evidence, :source_id),
      description: Map.fetch!(evidence, :description),
      severity: severity,
      confidence: confidence,
      impact: impact,
      raw_data: Map.get(evidence, :raw_data, %{}),
      timestamp: Map.get(evidence, :timestamp, DateTime.utc_now()),
      corroborating_sources: Map.get(evidence, :corroborating_sources, []),
      metadata: Map.get(evidence, :metadata, %{})
    }
  end

  @spec add_evidence_item(chain(), factor_name(), evidence_item()) :: chain()
  defp add_evidence_item(chain, factor, item) do
    factor_evidence = Map.get(chain.factors, factor)

    updated_factor =
      %{
        factor_evidence
        | items: [item | factor_evidence.items],
          total_impact: factor_evidence.total_impact + item.impact,
          confidence: recalculate_confidence(factor_evidence.items ++ [item]),
          item_count: factor_evidence.item_count + 1
      }

    updated_factors = Map.put(chain.factors, factor, updated_factor)

    %{
      chain
      | factors: updated_factors,
        total_evidence_count: chain.total_evidence_count + 1,
        updated_at: DateTime.utc_now()
    }
  end

  @spec find_evidence_item(chain(), evidence_id()) :: evidence_item() | nil
  defp find_evidence_item(chain, id) do
    chain.factors
    |> Enum.find_value(fn {_factor, evidence} ->
      Enum.find(evidence.items, fn item -> item.id == id end)
    end)
  end

  @spec update_evidence_item(chain(), factor_name(), evidence_id(), map()) :: chain()
  defp update_evidence_item(chain, factor, id, updates) do
    factor_evidence = Map.get(chain.factors, factor)

    updated_items =
      Enum.map(factor_evidence.items, fn item ->
        if item.id == id do
          Map.merge(item, updates)
        else
          item
        end
      end)

    updated_factor = %{factor_evidence | items: updated_items}
    updated_factors = Map.put(chain.factors, factor, updated_factor)

    %{chain | factors: updated_factors, updated_at: DateTime.utc_now()}
  end

  @spec calculate_impact(severity(), float()) :: float()
  defp calculate_impact(severity, confidence) do
    base_impact = Map.get(@severity_impact, severity, 0.3)
    Float.round(base_impact * confidence, 3)
  end

  @spec recalculate_confidence([evidence_item()]) :: float()
  defp recalculate_confidence([]), do: 0.5

  defp recalculate_confidence(items) do
    confidences = Enum.map(items, & &1.confidence)
    avg = Enum.sum(confidences) / length(confidences)

    # Boost confidence when multiple sources agree
    source_count = items |> Enum.map(& &1.source) |> Enum.uniq() |> length()
    boost = min(0.15, source_count * 0.03)

    min(1.0, avg + boost)
  end

  @spec build_explanation(factor_name(), factor_evidence()) :: explanation()
  defp build_explanation(factor, factor_evidence) do
    factor_info = Map.get(@risk_factors, factor, %{name: to_string(factor)})

    evidence_items =
      factor_evidence.items
      |> Enum.sort_by(& &1.impact, :desc)
      |> Enum.map(fn item ->
        %{
          id: item.id,
          source: item.source,
          description: item.description,
          severity: item.severity,
          confidence: item.confidence,
          impact: item.impact,
          timestamp: item.timestamp,
          corroborating_sources: item.corroborating_sources
        }
      end)

    summary = build_summary(factor_info.name, factor_evidence)
    recommendations = build_recommendations(factor, factor_evidence)

    %{
      factor: factor,
      factor_name: factor_info.name,
      weight: factor_info.weight,
      summary: summary,
      evidence_items: evidence_items,
      total_impact: Float.round(factor_evidence.total_impact, 3),
      confidence: Float.round(factor_evidence.confidence, 3),
      recommendations: recommendations
    }
  end

  @spec build_summary(String.t(), factor_evidence()) :: String.t()
  defp build_summary(factor_name, factor_evidence) do
    case factor_evidence.item_count do
      0 ->
        "#{factor_name}: No evidence collected. Unable to assess."

      count ->
        severity_counts =
          factor_evidence.items
          |> Enum.group_by(& &1.severity)
          |> Enum.map(fn {severity, items} -> {severity, length(items)} end)
          |> Map.new()

        critical = Map.get(severity_counts, :critical, 0)
        high = Map.get(severity_counts, :high, 0)

        impact_level =
          cond do
            factor_evidence.total_impact >= 0.7 -> "Critical"
            factor_evidence.total_impact >= 0.5 -> "High"
            factor_evidence.total_impact >= 0.3 -> "Medium"
            factor_evidence.total_impact >= 0.1 -> "Low"
            true -> "Minimal"
          end

        "#{factor_name}: #{count} findings with #{impact_level} impact" <>
          if(critical > 0, do: " (#{critical} critical)", else: "") <>
          if(high > 0, do: " (#{high} high)", else: "")
    end
  end

  @spec build_recommendations(factor_name(), factor_evidence()) :: [String.t()]
  defp build_recommendations(factor, factor_evidence) do
    base_recommendations = factor_recommendations(factor)

    # Add specific recommendations based on evidence
    specific_recs =
      factor_evidence.items
      |> Enum.filter(fn item -> item.severity in [:critical, :high] end)
      |> Enum.take(3)
      |> Enum.map(fn item ->
        "Address #{item.severity} finding: #{truncate(item.description, 80)}"
      end)

    (specific_recs ++ base_recommendations)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  @spec factor_recommendations(factor_name()) :: [String.t()]
  defp factor_recommendations(:network_security) do
    [
      "Review and restrict exposed network services",
      "Implement network segmentation",
      "Enable firewall rules for all public-facing services"
    ]
  end

  defp factor_recommendations(:application_security) do
    [
      "Implement Web Application Firewall (WAF)",
      "Enable security headers (CSP, HSTS, X-Frame-Options)",
      "Regular vulnerability scanning and patching"
    ]
  end

  defp factor_recommendations(:patching_cadence) do
    [
      "Establish automated patch management",
      "Prioritize critical and high severity CVEs",
      "Reduce mean time to patch (MTTP)"
    ]
  end

  defp factor_recommendations(:dns_email_security) do
    [
      "Implement DMARC with reject policy",
      "Enable DNSSEC for all domains",
      "Configure SPF and DKIM properly"
    ]
  end

  defp factor_recommendations(:threat_intelligence) do
    [
      "Investigate matched IOCs immediately",
      "Block known malicious indicators",
      "Implement threat intelligence feeds"
    ]
  end

  defp factor_recommendations(:compliance) do
    [
      "Address critical compliance gaps first",
      "Document security controls",
      "Schedule regular compliance assessments"
    ]
  end

  defp factor_recommendations(:cloud_security) do
    [
      "Review cloud resource access controls",
      "Enable cloud security posture management",
      "Restrict public access to sensitive resources"
    ]
  end

  defp factor_recommendations(_), do: []

  @spec generate_id() :: String.t()
  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  @spec hash_evidence(evidence_item()) :: String.t()
  defp hash_evidence(item) do
    data = "#{item.id}|#{item.source}|#{item.description}|#{item.severity}|#{item.timestamp}"
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> String.slice(0, 16)
  end

  @spec truncate(String.t(), non_neg_integer()) :: String.t()
  defp truncate(string, max_length) when byte_size(string) <= max_length, do: string
  defp truncate(string, max_length), do: String.slice(string, 0, max_length - 3) <> "..."
end
