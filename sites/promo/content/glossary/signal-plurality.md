+++
title = "Signal Plurality"
weight = 33
[extra]
description = "NABLA axiom requiring minimum 2 independent signals for any belief"
category = "epistemic"
related_terms = ["nabla-infinity", "intelligence-fusion", "blue-team", "confidence-threshold", "provenance-mandatory", "censys", "risk-score", "trinity-gate"]
+++

## Definition and Overview

Signal Plurality is a hard-enforced axiom within the NABLA Infinity epistemic framework requiring a minimum of two independent signals before any belief can be formed, any claim accepted, or any decision made. Single-source claims are insufficient regardless of source credibility, urgency, or authority level. This axiom prevents single points of epistemic failure and ensures all platform knowledge has corroborating evidence from genuinely independent origins.

The axiom addresses a fundamental vulnerability in knowledge systems: dependence on single sources creates catastrophic failure modes. A single compromised source, a single biased assessment, or a single misconfigured sensor can propagate incorrect beliefs throughout the system if there is no requirement for independent corroboration. Signal Plurality transforms this single-point-of-failure pattern into a distributed verification model where every belief requires at least two independent supporting signals.

Signal Plurality is more rigorous than simple "second opinion" requirements found in traditional decision-making frameworks. The axiom requires not just multiple signals but genuinely independent signals -- signals from sources that do not share common upstream dependencies, methodologies, or data feeds. Two signals derived from the same underlying data source count as one signal, regardless of how differently they are presented. This independence requirement prevents the illusion of plurality where multiple nominally different sources all trace back to a single origin.

Within the Prismatic Platform, Signal Plurality is enforced at the E2 level (block and rejection). Violations are not warnings -- they are hard blocks that prevent the violating claim from entering the belief system. This enforcement applies across all platform systems: OSINT intelligence fusion, EASM security ratings, Color Team assessments, and quality evaluations.

## Technical Deep Dive

### Axiom Specification

Signal Plurality is one of seven non-negotiable axioms in the NABLA Infinity framework:

| Property | Value |
|----------|-------|
| Axiom Number | 1 (Signal Plurality) |
| Enforcement | HARD -- cannot be bypassed or overridden |
| Minimum Signals | 2 independent sources |
| Violation Response | E2 BLOCK -- immediate rejection |
| Override Authority | None -- no authority level can bypass |
| Scope | All beliefs, claims, and decisions platform-wide |

### Independence Verification

Determining signal independence requires analysis of source provenance:

```elixir
defmodule Prismatic.Epistemic.SignalPlurality do
  @moduledoc """
  Enforces the Signal Plurality axiom: minimum 2 independent signals
  for any belief. Hard enforcement with E2 block on violation.
  """

  @type signal :: %{
    source: String.t(),
    content: term(),
    timestamp: DateTime.t(),
    confidence: float(),
    provenance: provenance()
  }

  @type provenance :: %{
    origin: String.t(),
    methodology: String.t(),
    upstream_sources: [String.t()],
    collection_method: atom(),
    independence_class: String.t()
  }

  @type plurality_result ::
    {:ok, :plural, [signal()]}
    | {:error, :insufficient_plurality, String.t()}

  @spec verify_plurality([signal()]) :: plurality_result()
  def verify_plurality(signals) when length(signals) < 2 do
    {:error, :insufficient_plurality,
     "Only #{length(signals)} signal(s) provided. Minimum 2 independent signals required."}
  end

  def verify_plurality(signals) do
    independent_groups = group_by_independence(signals)

    if map_size(independent_groups) >= 2 do
      {:ok, :plural, signals}
    else
      {:error, :insufficient_plurality,
       "#{length(signals)} signals found but only #{map_size(independent_groups)} " <>
       "independent source(s). Signals share upstream dependencies."}
    end
  end

  defp group_by_independence(signals) do
    signals
    |> Enum.group_by(fn signal ->
      signal.provenance.independence_class
    end)
  end

  @spec are_independent?(signal(), signal()) :: boolean()
  def are_independent?(signal_a, signal_b) do
    prov_a = signal_a.provenance
    prov_b = signal_b.provenance

    # Different origins
    prov_a.origin != prov_b.origin and
      # No shared upstream sources
      MapSet.disjoint?(
        MapSet.new(prov_a.upstream_sources),
        MapSet.new(prov_b.upstream_sources)
      ) and
      # Different collection methodologies
      prov_a.methodology != prov_b.methodology
  end
end
```

### Enforcement Integration

Signal Plurality enforcement integrates with the broader NABLA axiom checking system:

```elixir
defmodule Prismatic.Epistemic.AxiomEnforcer do
  @moduledoc """
  Enforces all NABLA Infinity axioms with appropriate violation levels.
  Signal Plurality is Axiom 1 with E2 (hard block) enforcement.
  """

  require Logger

  @type enforcement_level :: :e1_warning | :e2_block | :e3_halt | :e4_investigation

  @axioms [
    {:signal_plurality, :hard, :e2_block},
    {:contradiction_preservation, :hard, :e2_block},
    {:absence_informative, :soft, :e1_warning},
    {:time_decay, :hard, :e2_block},
    {:unknown_valid, :hard, :e2_block},
    {:source_independence, :soft, :e1_warning},
    {:provenance_mandatory, :hard, :e2_block}
  ]

  @spec enforce_all([signal()], map()) :: {:ok, map()} | {:error, enforcement_level(), String.t()}
  def enforce_all(signals, claim) do
    Enum.reduce_while(@axioms, {:ok, claim}, fn {axiom, _hardness, level}, {:ok, acc} ->
      case check_axiom(axiom, signals, acc) do
        :ok ->
          {:cont, {:ok, acc}}

        {:violation, reason} ->
          Logger.error("NABLA Axiom violation: #{axiom} - #{reason}")
          {:halt, {:error, level, "#{axiom}: #{reason}"}}
      end
    end)
  end

  defp check_axiom(:signal_plurality, signals, _claim) do
    case Prismatic.Epistemic.SignalPlurality.verify_plurality(signals) do
      {:ok, :plural, _} -> :ok
      {:error, :insufficient_plurality, reason} -> {:violation, reason}
    end
  end

  defp check_axiom(:provenance_mandatory, signals, _claim) do
    missing = Enum.filter(signals, fn s -> is_nil(s.provenance) end)
    if Enum.empty?(missing), do: :ok, else: {:violation, "#{length(missing)} signals lack provenance"}
  end
end
```

### Signal Plurality in Security Ratings

The EASM Security Rating system enforces signal plurality at the dimension level:

```elixir
defmodule PrismaticPerimeter.Rating.PluralityEnforcer do
  @moduledoc """
  Enforces signal plurality for each security rating dimension.
  No dimension score is accepted without at least 2 independent evidence sources.
  """

  @spec enforce_dimension_plurality(map()) :: {:ok, map()} | {:error, [atom()]}
  def enforce_dimension_plurality(dimension_scores) do
    insufficient =
      dimension_scores
      |> Enum.filter(fn {_dim, score} ->
        independent_sources = count_independent_sources(score.evidence)
        independent_sources < 2
      end)
      |> Enum.map(fn {dim, _} -> dim end)

    case insufficient do
      [] -> {:ok, dimension_scores}
      dims -> {:error, dims}
    end
  end

  defp count_independent_sources(evidence) do
    evidence
    |> Enum.map(& &1.source)
    |> Enum.uniq()
    |> length()
  end
end
```

## Architecture and Implementation

### Platform-Wide Enforcement Points

Signal Plurality is enforced at every point where beliefs or claims are formed:

| System | Enforcement Point | Signals Required |
|--------|------------------|-----------------|
| Intelligence Fusion | OSINT assessment formation | 2+ OSINT providers |
| Security Ratings | Per-dimension scoring | 2+ evidence sources per dimension |
| Color Teams | Red Team finding validation | 2+ attack vector confirmations |
| Blue Team | Defensive posture assessment | 2+ monitoring signals |
| Quality Assessment | Quality domain scoring | 2+ verification tools |
| Threat Intelligence | Threat indicator acceptance | 2+ threat feeds |
| Compliance Assessment | Compliance finding validation | 2+ compliance checks |

### Signal Quality Weighting

Not all signals carry equal weight. While plurality requires at least two signals, the system weights signals based on quality factors:

```elixir
defmodule Prismatic.Epistemic.SignalWeighting do
  @moduledoc """
  Weights signals based on quality factors while maintaining
  the hard minimum of 2 independent signals for plurality.
  """

  @type quality_factors :: %{
    freshness: float(),
    source_reliability: float(),
    methodology_rigor: float(),
    corroboration_count: non_neg_integer()
  }

  @spec weighted_confidence([signal()]) :: float()
  def weighted_confidence(signals) do
    total_weight =
      signals
      |> Enum.map(&signal_weight/1)
      |> Enum.sum()

    weighted_sum =
      signals
      |> Enum.map(fn s -> s.confidence * signal_weight(s) end)
      |> Enum.sum()

    weighted_sum / max(total_weight, 1.0)
  end

  defp signal_weight(signal) do
    freshness = calculate_freshness(signal.timestamp)
    reliability = signal.provenance |> Map.get(:source_reliability, 0.5)

    freshness * 0.4 + reliability * 0.6
  end

  defp calculate_freshness(timestamp) do
    age_hours = DateTime.diff(DateTime.utc_now(), timestamp, :hour)

    cond do
      age_hours < 1 -> 1.0
      age_hours < 24 -> 0.9
      age_hours < 168 -> 0.7
      age_hours < 720 -> 0.4
      true -> 0.1
    end
  end
end
```

### Contradiction Handling with Plural Signals

When plural signals contradict each other, the Contradiction Preservation axiom takes precedence:

```elixir
defmodule Prismatic.Epistemic.ContradictionHandler do
  @moduledoc """
  Handles contradictions between plural signals.
  Contradictions are preserved, not resolved by discarding one signal.
  """

  @spec handle_contradiction([signal()]) :: {:contradiction, signal(), signal(), String.t()}
  def handle_contradiction(signals) do
    pairs = for a <- signals, b <- signals, a != b, do: {a, b}

    contradictions =
      Enum.filter(pairs, fn {a, b} ->
        contradicts?(a.content, b.content)
      end)

    case contradictions do
      [] ->
        {:ok, :no_contradictions}

      [{signal_a, signal_b} | _] ->
        {:contradiction, signal_a, signal_b,
         "Signals from #{signal_a.provenance.origin} and #{signal_b.provenance.origin} contradict. " <>
         "Both preserved per Contradiction Preservation axiom."}
    end
  end
end
```

## Usage in Prismatic Platform

### Checking Signal Plurality

```elixir
# Verify plurality before forming a belief
signals = [
  %{source: "shodan", content: %{ports: [80, 443]}, provenance: %{origin: "shodan", ...}},
  %{source: "censys", content: %{ports: [80, 443, 8080]}, provenance: %{origin: "censys", ...}}
]

case Prismatic.Epistemic.SignalPlurality.verify_plurality(signals) do
  {:ok, :plural, verified_signals} ->
    # Safe to form belief
    form_belief(verified_signals)

  {:error, :insufficient_plurality, reason} ->
    # BLOCKED - cannot proceed
    Logger.error("Signal Plurality violation: #{reason}")
end
```

### Common Integration Patterns

| Pattern | Implementation | Example |
|---------|---------------|---------|
| OSINT Fusion | Multiple provider queries | Shodan + Censys for port scanning |
| Certificate Validation | Multiple CT log queries | CT transparency + direct SSL scan |
| DNS Verification | Multiple resolver queries | Public DNS + authoritative nameserver |
| Reputation Check | Multiple reputation databases | GreyNoise + AbuseIPDB |

## Best Practices

1. **Design data collection for plurality from the start**. Do not build single-source systems and try to add plurality later. Multiple independent sources should be the default collection pattern.

2. **Verify independence rigorously**. Two APIs from the same vendor are not independent. Two analyses of the same dataset are not independent. Independence requires genuinely separate data origins.

3. **Document provenance for all signals**. Without provenance, independence cannot be verified. Every signal entering the system must carry its origin, methodology, and upstream dependencies.

4. **Handle the cost of plurality explicitly**. Querying multiple sources takes more time and resources. Design systems with appropriate concurrency and timeout handling for plural collection.

5. **Do not weaken plurality requirements under pressure**. The axiom is hard-enforced precisely because pressure situations are when single-source errors are most dangerous.

## Common Pitfalls

- **Confusing quantity with plurality**: Ten signals from the same source still count as one independent signal. Plurality requires independent origins, not high volume.

- **Assuming API independence**: Different API endpoints from the same provider share the same underlying data. They do not constitute independent signals.

- **Relaxing plurality for "trusted" sources**: No source is trusted enough to bypass plurality. Even the most reliable source can be compromised, misconfigured, or outdated.

- **Treating plurality as sufficient for truth**: Plurality is necessary but not sufficient. Two independent signals can both be wrong. Plurality reduces but does not eliminate epistemic risk.

## Related Concepts

- [NABLA Infinity](@/glossary/nabla-infinity.md) -- Parent epistemic framework defining this axiom
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) -- Multi-source correlation requiring signal plurality
- [Blue Team](@/glossary/blue-team.md) -- Signal aggregation with plurality enforcement
- [Trinity Gate](@/glossary/trinity-gate.md) -- Verification gate complementing plurality requirements
- [Confidence Threshold](@/glossary/confidence-threshold.md) -- Scoring system for evaluating plural signals
- [Contradiction Preservation](@/glossary/contradiction-preservation.md) -- Handling contradictions between plural signals
- [Provenance Mandatory](@/glossary/provenance-mandatory.md) -- Traceability requirement enabling independence verification

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Agents](@/agents/_index.md) -- Agent catalog including Blue Team aggregators

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)