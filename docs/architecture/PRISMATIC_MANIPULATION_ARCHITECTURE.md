# Prismatic Manipulation System - Complete Architectural Specification

**Version**: 1.0.0
**Status**: DRAFT - Strategic Planning Document
**Author**: Claude Opus 4.5
**Date**: 2025-01-26
**Classification**: Research/Educational Framework

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [System Architecture Overview](#2-system-architecture-overview)
3. [Ethical Framework and Variant Classification](#3-ethical-framework-and-variant-classification)
4. [Core Modules Architecture](#4-core-modules-architecture)
5. [DIL Integration Design](#5-dil-integration-design)
6. [Storage Layer Integration](#6-storage-layer-integration)
7. [Agent Integration Architecture](#7-agent-integration-architecture)
8. [Web Layer and Dashboards](#8-web-layer-and-dashboards)
9. [Composability Design](#9-composability-design)
10. [Performance Architecture](#10-performance-architecture)
11. [Safety and Safeguards](#11-safety-and-safeguards)
12. [Implementation Roadmap](#12-implementation-roadmap)
13. [API Reference](#13-api-reference)

---

## 1. Executive Summary

### 1.1 Purpose

The `prismatic_manipulation` system provides a comprehensive framework for:
- **Detection**: Identifying manipulation patterns in communications, media, and behavior
- **Prevention**: Protecting users and systems from manipulation attempts
- **Research**: Academic study of manipulation techniques and countermeasures

### 1.2 Design Philosophy

```
                    NO MERCY, NO DOUBTS DOCTRINE
                              |
                    +---------+---------+
                    |                   |
              DETECTION             PREVENTION
             (Research)             (Defense)
                    |                   |
                    +---------+---------+
                              |
                    ETHICAL SAFEGUARDS
                   (Trinity Gate Enforced)
```

### 1.3 Key Principles

1. **Defensive First**: System optimized for detection and prevention, not creation
2. **Research Transparency**: All capabilities documented for academic scrutiny
3. **Layered Safeguards**: Multiple independent safety mechanisms
4. **Audit Trail**: Complete provenance for all operations
5. **Composable Security**: Components combine safely with verified boundaries

---

## 2. System Architecture Overview

### 2.1 High-Level Architecture

```
                            ┌─────────────────────────────────────────────────────────────┐
                            │                    PRISMATIC MANIPULATION                     │
                            │                      SYSTEM BOUNDARY                          │
                            └─────────────────────────────────────────────────────────────┘
                                                         │
                    ┌────────────────────────────────────┼────────────────────────────────────┐
                    │                                    │                                    │
              ┌─────┴─────┐                        ┌─────┴─────┐                        ┌─────┴─────┐
              │   WHITE   │                        │   GRAY    │                        │   BLACK   │
              │ DEFENSIVE │                        │ RESEARCH  │                        │ DETECTION │
              └─────┬─────┘                        └─────┬─────┘                        └─────┬─────┘
                    │                                    │                                    │
              ┌─────┴─────┐                        ┌─────┴─────┐                        ┌─────┴─────┐
              │Protection │                        │ Analysis  │                        │ Pattern   │
              │ Shields   │                        │ Sandbox   │                        │ Detection │
              │ Detection │                        │ Modeling  │                        │ Forensics │
              │ Alerting  │                        │ Research  │                        │ Hunting   │
              └───────────┘                        └───────────┘                        └───────────┘
                    │                                    │                                    │
                    └────────────────────────────────────┼────────────────────────────────────┘
                                                         │
                            ┌─────────────────────────────────────────────────────────────┐
                            │                    SAFETY INFRASTRUCTURE                     │
                            │  Trinity Gate | DIL Envelope | Weaponization Prevention     │
                            └─────────────────────────────────────────────────────────────┘
                                                         │
                    ┌────────────────────────────────────┼────────────────────────────────────┐
                    │                                    │                                    │
              ┌─────┴─────┐                        ┌─────┴─────┐                        ┌─────┴─────┐
              │  STORAGE  │                        │  AGENTS   │                        │    WEB    │
              │   LAYER   │                        │   LAYER   │                        │   LAYER   │
              └───────────┘                        └───────────┘                        └───────────┘
```

### 2.2 Application Structure

```
apps/prismatic_manipulation/
├── lib/
│   ├── prismatic_manipulation.ex                    # Main API module
│   ├── prismatic_manipulation/
│   │   ├── application.ex                           # OTP Application
│   │   │
│   │   ├── core/                                    # Core manipulation primitives
│   │   │   ├── technique.ex                         # Technique struct and behavior
│   │   │   ├── pattern.ex                           # Pattern detection structs
│   │   │   ├── taxonomy.ex                          # Manipulation taxonomy
│   │   │   ├── indicator.ex                         # Indicator of manipulation
│   │   │   └── signature.ex                         # Technique signatures
│   │   │
│   │   ├── variants/                                # White/Gray/Black implementations
│   │   │   ├── white/                               # Defensive operations
│   │   │   │   ├── shield.ex                        # Protection mechanisms
│   │   │   │   ├── detector.ex                      # Real-time detection
│   │   │   │   ├── alerter.ex                       # Alert generation
│   │   │   │   ├── educator.ex                      # User education
│   │   │   │   └── immunity.ex                      # Immunity building
│   │   │   │
│   │   │   ├── gray/                                # Research operations
│   │   │   │   ├── sandbox.ex                       # Isolated analysis
│   │   │   │   ├── modeler.ex                       # Technique modeling
│   │   │   │   ├── simulator.ex                     # Controlled simulation
│   │   │   │   ├── analyzer.ex                      # Deep analysis
│   │   │   │   └── researcher.ex                    # Research workflows
│   │   │   │
│   │   │   └── black/                               # Detection operations
│   │   │       ├── hunter.ex                        # Active threat hunting
│   │   │       ├── forensics.ex                     # Forensic analysis
│   │   │       ├── attribution.ex                   # Source attribution
│   │   │       ├── timeline.ex                      # Attack timeline
│   │   │       └── evidence.ex                      # Evidence collection
│   │   │
│   │   ├── techniques/                              # Technique implementations
│   │   │   ├── cognitive/                           # Cognitive manipulation
│   │   │   │   ├── anchoring.ex                     # Anchoring bias exploitation
│   │   │   │   ├── framing.ex                       # Framing effects
│   │   │   │   ├── priming.ex                       # Priming detection
│   │   │   │   ├── overload.ex                      # Information overload
│   │   │   │   └── scarcity.ex                      # Scarcity tactics
│   │   │   │
│   │   │   ├── emotional/                           # Emotional manipulation
│   │   │   │   ├── fear.ex                          # Fear-based manipulation
│   │   │   │   ├── urgency.ex                       # Artificial urgency
│   │   │   │   ├── trust.ex                         # Trust exploitation
│   │   │   │   ├── reciprocity.ex                   # Reciprocity abuse
│   │   │   │   └── authority.ex                     # False authority
│   │   │   │
│   │   │   ├── social/                              # Social manipulation
│   │   │   │   ├── social_proof.ex                  # Social proof manipulation
│   │   │   │   ├── consensus.ex                     # False consensus
│   │   │   │   ├── isolation.ex                     # Information isolation
│   │   │   │   ├── groupthink.ex                    # Groupthink induction
│   │   │   │   └── polarization.ex                  # Polarization tactics
│   │   │   │
│   │   │   ├── informational/                       # Information manipulation
│   │   │   │   ├── disinformation.ex                # Disinformation detection
│   │   │   │   ├── misinformation.ex                # Misinformation patterns
│   │   │   │   ├── propaganda.ex                    # Propaganda techniques
│   │   │   │   ├── narrative.ex                     # Narrative manipulation
│   │   │   │   └── gaslighting.ex                   # Gaslighting patterns
│   │   │   │
│   │   │   └── technical/                           # Technical manipulation
│   │   │       ├── dark_patterns.ex                 # UI dark patterns
│   │   │       ├── algorithmic.ex                   # Algorithmic manipulation
│   │   │       ├── synthetic.ex                     # Synthetic content
│   │   │       ├── deepfake.ex                      # Deepfake detection
│   │   │       └── bot_network.ex                   # Bot network patterns
│   │   │
│   │   ├── detection/                               # Detection engines
│   │   │   ├── engine.ex                            # Main detection engine
│   │   │   ├── classifier.ex                        # ML-based classification
│   │   │   ├── rules.ex                             # Rule-based detection
│   │   │   ├── heuristics.ex                        # Heuristic detection
│   │   │   ├── hybrid.ex                            # Hybrid detection
│   │   │   └── realtime.ex                          # Real-time processing
│   │   │
│   │   ├── analysis/                                # Analysis modules
│   │   │   ├── behavioral.ex                        # Behavioral analysis
│   │   │   ├── linguistic.ex                        # Linguistic analysis
│   │   │   ├── temporal.ex                          # Temporal analysis
│   │   │   ├── network.ex                           # Network analysis
│   │   │   └── correlation.ex                       # Correlation analysis
│   │   │
│   │   ├── dil/                                     # DIL Integration
│   │   │   ├── envelope.ex                          # Manipulation envelope
│   │   │   ├── validator.ex                         # Validation rules
│   │   │   ├── flows.ex                             # Bidirectional flows
│   │   │   └── invariants.ex                        # DIL invariants
│   │   │
│   │   ├── storage/                                 # Storage integration
│   │   │   ├── adapter.ex                           # Storage adapter
│   │   │   ├── schemas/                             # Database schemas
│   │   │   │   ├── technique_schema.ex
│   │   │   │   ├── detection_schema.ex
│   │   │   │   ├── incident_schema.ex
│   │   │   │   └── evidence_schema.ex
│   │   │   └── graph/                               # Graph storage (KuzuDB)
│   │   │       ├── manipulation_graph.ex
│   │   │       └── relationship_types.ex
│   │   │
│   │   ├── safety/                                  # Safety infrastructure
│   │   │   ├── gate.ex                              # Access control gate
│   │   │   ├── authorization.ex                    # Operation authorization
│   │   │   ├── rate_limiter.ex                     # Rate limiting
│   │   │   ├── audit_log.ex                        # Audit logging
│   │   │   └── circuit_breaker.ex                  # Circuit breaker
│   │   │
│   │   └── telemetry/                              # Telemetry and metrics
│   │       ├── metrics.ex                          # Metrics definitions
│   │       ├── handlers.ex                         # Telemetry handlers
│   │       └── dashboard.ex                        # Metrics dashboard
│   │
│   └── mix/tasks/                                  # Mix tasks
│       ├── manipulation.detect.ex
│       ├── manipulation.analyze.ex
│       └── manipulation.report.ex
│
├── test/                                           # Test suite
│   ├── prismatic_manipulation_test.exs
│   ├── variants/
│   ├── techniques/
│   ├── detection/
│   └── property/
│
├── priv/                                           # Private assets
│   ├── patterns/                                   # Pattern databases
│   │   ├── cognitive.json
│   │   ├── emotional.json
│   │   ├── social.json
│   │   └── technical.json
│   └── models/                                     # ML models
│
├── CLAUDE.md                                       # App-specific documentation
├── README.md                                       # User documentation
└── mix.exs                                         # Mix project
```

---

## 3. Ethical Framework and Variant Classification

### 3.1 Variant Definitions

#### 3.1.1 WHITE Variant (Defensive)

**Purpose**: Protection and defense against manipulation

**Authorized Operations**:
- Detection of manipulation attempts
- User protection and alerting
- Educational content generation
- Immunity building through exposure
- Defensive shields and filters

**Access Level**: Open (no special authorization)

```elixir
defmodule PrismaticManipulation.Variants.White do
  @moduledoc """
  WHITE variant - Defensive operations only.

  All operations are:
  - Read-only regarding manipulation techniques
  - Detection and protection focused
  - User-beneficial
  - Fully transparent
  """

  @authorized_operations [
    :detect,
    :protect,
    :alert,
    :educate,
    :immunize,
    :shield,
    :filter,
    :report
  ]

  @forbidden_operations [
    :create_manipulation,
    :deploy_technique,
    :target_user,
    :amplify_effect
  ]
end
```

#### 3.1.2 GRAY Variant (Research)

**Purpose**: Academic research and understanding

**Authorized Operations**:
- Technique modeling (sandboxed)
- Pattern analysis
- Controlled simulation
- Academic publishing
- Countermeasure development

**Access Level**: Restricted (requires research authorization)

```elixir
defmodule PrismaticManipulation.Variants.Gray do
  @moduledoc """
  GRAY variant - Research operations in controlled environments.

  All operations are:
  - Sandboxed (no real-world impact)
  - Logged and audited
  - Time-limited
  - Review-required
  """

  @authorization_requirements %{
    min_clearance: :research,
    requires_irb_approval: true,  # Institutional Review Board
    sandbox_required: true,
    audit_level: :detailed,
    max_duration_hours: 24,
    review_interval_hours: 4
  }

  @authorized_operations [
    :model_technique,
    :simulate_controlled,
    :analyze_deep,
    :develop_countermeasure,
    :academic_publish
  ]
end
```

#### 3.1.3 BLACK Variant (Detection)

**Purpose**: Active threat hunting and forensics

**Authorized Operations**:
- Threat hunting
- Forensic analysis
- Attribution research
- Evidence collection
- Incident response

**Access Level**: Highly Restricted (requires security clearance)

```elixir
defmodule PrismaticManipulation.Variants.Black do
  @moduledoc """
  BLACK variant - Detection and forensic operations.

  All operations are:
  - Passive observation only
  - Evidence-focused
  - Chain-of-custody maintained
  - Legal compliance verified
  """

  @authorization_requirements %{
    min_clearance: :security_analyst,
    requires_incident_context: true,
    legal_authorization_required: true,
    chain_of_custody: true,
    evidence_integrity: true,
    audit_level: :forensic
  }

  @authorized_operations [
    :hunt_threats,
    :forensic_analyze,
    :attribute_source,
    :collect_evidence,
    :respond_incident,
    :build_timeline
  ]
end
```

### 3.2 Authorization Matrix

| Operation Category | WHITE | GRAY | BLACK | Required Authorization |
|-------------------|-------|------|-------|------------------------|
| Pattern Detection | Yes | Yes | Yes | None |
| User Protection | Yes | Yes | Yes | None |
| Alert Generation | Yes | Yes | Yes | None |
| Technique Modeling | No | Yes | No | Research + IRB |
| Controlled Simulation | No | Yes | No | Research + Sandbox |
| Threat Hunting | No | No | Yes | Security + Incident |
| Forensic Analysis | No | No | Yes | Security + Legal |
| Evidence Collection | No | No | Yes | Security + CoC |
| Attribution Research | No | Limited | Yes | Context-dependent |

### 3.3 Safety Gates

```elixir
defmodule PrismaticManipulation.Safety.Gate do
  @moduledoc """
  Multi-layer safety gate for manipulation operations.
  """

  alias PrismaticSafety.{
    TrinityGate,
    WeaponizationPrevention,
    ImmutableCore
  }

  @doc """
  Authorize an operation through all safety layers.
  """
  @spec authorize(operation :: atom(), context :: map(), opts :: keyword()) ::
          {:ok, authorization :: map()} | {:error, reason :: term()}
  def authorize(operation, context, opts \\ []) do
    with :ok <- check_variant_authorization(operation, context),
         :ok <- check_weaponization_prevention(operation, context),
         :ok <- check_trinity_gate(operation, context),
         :ok <- check_immutable_core(operation, context),
         :ok <- check_rate_limits(operation, context),
         :ok <- check_audit_requirements(operation, context) do
      authorization = build_authorization(operation, context, opts)
      log_authorization(authorization)
      {:ok, authorization}
    end
  end
end
```

---

## 4. Core Modules Architecture

### 4.1 Technique Module

```elixir
defmodule PrismaticManipulation.Core.Technique do
  @moduledoc """
  Core technique representation and behavior.

  Represents a manipulation technique with:
  - Classification taxonomy
  - Detection signatures
  - Countermeasures
  - Risk assessment
  """

  @type category :: :cognitive | :emotional | :social | :informational | :technical

  @type severity :: :low | :medium | :high | :critical

  @type t :: %__MODULE__{
    id: String.t(),
    name: String.t(),
    category: category(),
    subcategory: String.t(),
    description: String.t(),
    severity: severity(),
    indicators: [Indicator.t()],
    signatures: [Signature.t()],
    countermeasures: [Countermeasure.t()],
    metadata: map()
  }

  defstruct [
    :id,
    :name,
    :category,
    :subcategory,
    :description,
    :severity,
    indicators: [],
    signatures: [],
    countermeasures: [],
    metadata: %{}
  ]

  @doc """
  Check if content matches this technique.
  """
  @spec matches?(t(), content :: term(), opts :: keyword()) ::
          {:match, confidence :: float(), evidence :: map()} | :no_match
  def matches?(%__MODULE__{} = technique, content, opts \\ []) do
    # Implementation...
  end

  @doc """
  Get recommended countermeasures for this technique.
  """
  @spec countermeasures(t()) :: [Countermeasure.t()]
  def countermeasures(%__MODULE__{countermeasures: cms}), do: cms
end
```

### 4.2 Pattern Module

```elixir
defmodule PrismaticManipulation.Core.Pattern do
  @moduledoc """
  Manipulation pattern detection and matching.
  """

  @type pattern_type :: :textual | :behavioral | :temporal | :structural | :network

  @type t :: %__MODULE__{
    id: String.t(),
    type: pattern_type(),
    matcher: (term() -> boolean()),
    extractor: (term() -> map()),
    confidence_weight: float(),
    false_positive_rate: float(),
    metadata: map()
  }

  defstruct [
    :id,
    :type,
    :matcher,
    :extractor,
    confidence_weight: 1.0,
    false_positive_rate: 0.05,
    metadata: %{}
  ]

  @doc """
  Apply pattern to content and extract matches.
  """
  @spec apply(t(), content :: term()) ::
          {:ok, matches :: [map()]} | {:error, term()}
  def apply(%__MODULE__{} = pattern, content) do
    # Implementation...
  end
end
```

### 4.3 Taxonomy Module

```elixir
defmodule PrismaticManipulation.Core.Taxonomy do
  @moduledoc """
  Manipulation technique taxonomy.

  Hierarchical classification system based on:
  - MITRE ATT&CK for influence operations
  - Academic research on persuasion
  - Dark pattern catalogs
  - Psychological manipulation literature
  """

  @taxonomy %{
    cognitive: %{
      name: "Cognitive Manipulation",
      description: "Exploits cognitive biases and heuristics",
      subcategories: %{
        anchoring: "Anchoring bias exploitation",
        framing: "Framing and presentation effects",
        priming: "Unconscious priming",
        overload: "Information overload",
        scarcity: "Artificial scarcity",
        confirmation: "Confirmation bias amplification",
        availability: "Availability heuristic manipulation"
      }
    },
    emotional: %{
      name: "Emotional Manipulation",
      description: "Exploits emotional responses",
      subcategories: %{
        fear: "Fear-based manipulation",
        urgency: "Artificial urgency creation",
        trust: "Trust exploitation",
        reciprocity: "Reciprocity obligation",
        authority: "False authority claims",
        guilt: "Guilt manipulation",
        hope: "False hope generation"
      }
    },
    social: %{
      name: "Social Manipulation",
      description: "Exploits social dynamics",
      subcategories: %{
        social_proof: "Social proof manipulation",
        consensus: "False consensus creation",
        isolation: "Information isolation",
        groupthink: "Groupthink induction",
        polarization: "Polarization tactics",
        tribalism: "In-group/out-group exploitation",
        peer_pressure: "Peer pressure amplification"
      }
    },
    informational: %{
      name: "Information Manipulation",
      description: "Manipulates information and narratives",
      subcategories: %{
        disinformation: "Deliberate false information",
        misinformation: "Unintentional false information",
        propaganda: "Coordinated messaging",
        narrative: "Narrative manipulation",
        gaslighting: "Reality denial",
        cherry_picking: "Selective evidence presentation",
        whataboutism: "Deflection through comparison"
      }
    },
    technical: %{
      name: "Technical Manipulation",
      description: "Uses technology for manipulation",
      subcategories: %{
        dark_patterns: "UI/UX manipulation",
        algorithmic: "Algorithm exploitation",
        synthetic: "Synthetic content",
        deepfake: "Deepfake media",
        bot_network: "Automated amplification",
        astroturfing: "Fake grassroots",
        data_exploitation: "Personal data misuse"
      }
    }
  }

  @doc """
  Get full taxonomy tree.
  """
  @spec taxonomy() :: map()
  def taxonomy, do: @taxonomy

  @doc """
  Classify a technique into the taxonomy.
  """
  @spec classify(technique :: Technique.t()) ::
          {:ok, path :: [atom()]} | {:error, :unclassifiable}
  def classify(technique) do
    # Implementation...
  end
end
```

---

## 5. DIL Integration Design

### 5.1 Manipulation Decision Envelope

```elixir
defmodule PrismaticManipulation.DIL.Envelope do
  @moduledoc """
  Decision Integrity Layer envelope for manipulation operations.

  Extends the standard DIL envelope with manipulation-specific:
  - Decision types
  - Evidence structures
  - Validation rules
  - Invariants
  """

  alias PrismaticBifurcation.DecisionEnvelope

  @manipulation_decision_types [
    :manipulation_detected,
    :manipulation_blocked,
    :manipulation_analyzed,
    :countermeasure_deployed,
    :alert_generated,
    :evidence_collected,
    :attribution_made,
    :no_manipulation
  ]

  @doc """
  Create a manipulation-specific decision envelope.
  """
  @spec new(keyword()) :: DecisionEnvelope.t()
  def new(opts) do
    decision_type = Keyword.fetch!(opts, :decision_type)

    unless decision_type in @manipulation_decision_types do
      raise ArgumentError, "Invalid manipulation decision type: #{decision_type}"
    end

    DecisionEnvelope.new(
      decision_type: decision_type,
      confidence: Keyword.fetch!(opts, :confidence),
      uncertainty: Keyword.fetch!(opts, :uncertainty),
      source: Keyword.fetch!(opts, :source),
      payload: Keyword.get(opts, :payload),
      evidence: build_evidence(opts),
      metadata: Map.merge(
        Keyword.get(opts, :metadata, %{}),
        %{subsystem: :manipulation}
      )
    )
  end

  defp build_evidence(opts) do
    %{
      technique_matches: Keyword.get(opts, :technique_matches, []),
      pattern_matches: Keyword.get(opts, :pattern_matches, []),
      confidence_breakdown: Keyword.get(opts, :confidence_breakdown, %{}),
      detection_chain: Keyword.get(opts, :detection_chain, []),
      timestamp: DateTime.utc_now()
    }
  end
end
```

### 5.2 Bidirectional Flows

```elixir
defmodule PrismaticManipulation.DIL.Flows do
  @moduledoc """
  Bidirectional flows between manipulation system and DIL.

  Flows:
  1. Detection -> DIL: Report manipulation findings
  2. DIL -> Detection: Request analysis of decisions
  3. Analysis -> DIL: Provide manipulation assessment
  4. DIL -> Response: Trigger countermeasures
  """

  @doc """
  Flow: Detection -> DIL
  Reports manipulation detection results to DIL.
  """
  @spec report_detection(detection_result :: map()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def report_detection(detection_result) do
    envelope = PrismaticManipulation.DIL.Envelope.new(
      decision_type: :manipulation_detected,
      confidence: detection_result.confidence,
      uncertainty: detection_result.uncertainty,
      source: "PrismaticManipulation.Detection.Engine",
      payload: detection_result,
      technique_matches: detection_result.matches
    )

    # Validate and seal
    with {:ok, validated} <- DecisionEnvelope.validate(envelope, level: :l2),
         {:ok, sealed} <- DecisionEnvelope.seal(validated) do
      # Publish to DIL infrastructure
      publish_to_dil(sealed)
    end
  end

  @doc """
  Flow: DIL -> Detection
  Requests manipulation analysis of a decision.
  """
  @spec analyze_decision(decision :: DecisionEnvelope.t()) ::
          {:ok, analysis :: map()} | {:error, term()}
  def analyze_decision(decision) do
    content = extract_analyzable_content(decision)

    with {:ok, detection_result} <- detect_manipulation(content),
         {:ok, analysis} <- analyze_patterns(detection_result) do
      {:ok, %{
        decision_id: decision.id,
        manipulation_detected: detection_result.detected?,
        analysis: analysis,
        recommendations: generate_recommendations(analysis)
      }}
    end
  end
end
```

### 5.3 Manipulation-Specific Invariants

```elixir
defmodule PrismaticManipulation.DIL.Invariants do
  @moduledoc """
  DIL invariants specific to manipulation operations.

  Additional invariants beyond standard DIL I1-I14:
  - M1: Variant Authorization - Operation authorized for variant
  - M2: Safety Gate Passed - All safety checks completed
  - M3: Evidence Chain - Complete evidence lineage
  - M4: Countermeasure Validity - Countermeasures are appropriate
  - M5: No Weaponization - Operation cannot enable harm
  """

  @invariants [
    {:m1, :variant_authorization, "Operation authorized for variant"},
    {:m2, :safety_gate_passed, "All safety gates passed"},
    {:m3, :evidence_chain_complete, "Complete evidence lineage"},
    {:m4, :countermeasure_validity, "Countermeasures are appropriate"},
    {:m5, :no_weaponization, "Operation cannot enable harm"}
  ]

  @doc """
  Validate manipulation-specific invariants.
  """
  @spec validate(envelope :: DecisionEnvelope.t(), context :: map()) ::
          {:ok, validated :: DecisionEnvelope.t()} | {:error, violations :: [map()]}
  def validate(envelope, context) do
    violations =
      @invariants
      |> Enum.map(fn {id, check, desc} ->
        case apply(__MODULE__, :"check_#{check}", [envelope, context]) do
          :ok -> nil
          {:error, reason} -> %{invariant: id, description: desc, reason: reason}
        end
      end)
      |> Enum.reject(&is_nil/1)

    case violations do
      [] -> {:ok, envelope}
      v -> {:error, v}
    end
  end

  defp check_variant_authorization(envelope, context) do
    variant = context[:variant] || :white
    operation = envelope.decision_type

    if authorized_for_variant?(operation, variant, context) do
      :ok
    else
      {:error, :variant_not_authorized}
    end
  end

  defp check_safety_gate_passed(envelope, context) do
    if context[:safety_gate_passed] do
      :ok
    else
      {:error, :safety_gate_not_passed}
    end
  end

  defp check_evidence_chain_complete(envelope, _context) do
    evidence = envelope.evidence

    if complete_evidence_chain?(evidence) do
      :ok
    else
      {:error, :incomplete_evidence_chain}
    end
  end

  defp check_countermeasure_validity(envelope, context) do
    countermeasures = get_in(envelope.payload, [:countermeasures]) || []

    if Enum.all?(countermeasures, &valid_countermeasure?(&1, context)) do
      :ok
    else
      {:error, :invalid_countermeasure}
    end
  end

  defp check_no_weaponization(envelope, context) do
    operation = extract_operation(envelope)

    case Prismatic.Safety.WeaponizationPrevention.analyze_operation(operation) do
      :safe -> :ok
      {:blocked, reason} -> {:error, {:weaponization_risk, reason}}
      {:flagged, warnings} -> {:error, {:weaponization_warnings, warnings}}
    end
  end
end
```

---

## 6. Storage Layer Integration

### 6.1 Storage Adapter

```elixir
defmodule PrismaticManipulation.Storage.Adapter do
  @moduledoc """
  Storage adapter for manipulation data.

  Implements storage traits for:
  - Technique definitions
  - Detection results
  - Incidents
  - Evidence
  - Audit logs
  """

  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Observable
    ]

  defstruct [:config, :backend]

  @doc """
  Create a new manipulation storage adapter.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    backend = Keyword.get(opts, :backend, :ets)

    %__MODULE__{
      config: opts,
      backend: resolve_backend(backend)
    }
  end

  # Storable implementation
  @impl PrismaticStorageCore.Traits.Storable
  def get(adapter, key, opts \\ []) do
    adapter.backend.get(key, opts)
  end

  @impl PrismaticStorageCore.Traits.Storable
  def put(adapter, key, value, opts \\ []) do
    # Validate before storage
    with :ok <- validate_for_storage(key, value) do
      adapter.backend.put(key, value, opts)
    end
  end

  @impl PrismaticStorageCore.Traits.Storable
  def delete(adapter, key, opts \\ []) do
    adapter.backend.delete(key, opts)
  end

  # Identifiable implementation
  @impl PrismaticStorageCore.Traits.Identifiable
  def validate_key(key) when is_binary(key), do: :ok
  def validate_key(_), do: {:error, :invalid_key}

  @impl PrismaticStorageCore.Traits.Identifiable
  def normalize_key(key) when is_binary(key), do: String.downcase(key)
  def normalize_key(key) when is_atom(key), do: Atom.to_string(key)

  # Queryable implementation
  @impl PrismaticStorageCore.Traits.Queryable
  def query(adapter, query, opts \\ []) do
    adapter.backend.query(query, opts)
  end

  @impl PrismaticStorageCore.Traits.Queryable
  def count(adapter, query, opts \\ []) do
    adapter.backend.count(query, opts)
  end
end
```

### 6.2 Database Schemas

```elixir
defmodule PrismaticManipulation.Storage.Schemas.DetectionSchema do
  @moduledoc """
  Schema for manipulation detection records.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "manipulation_detections" do
    field :content_hash, :string
    field :detection_type, Ecto.Enum, values: [:realtime, :batch, :forensic]
    field :variant, Ecto.Enum, values: [:white, :gray, :black]

    # Detection results
    field :detected, :boolean
    field :confidence, :float
    field :uncertainty, :float
    field :severity, Ecto.Enum, values: [:low, :medium, :high, :critical]

    # Technique matches
    field :technique_matches, {:array, :map}
    field :pattern_matches, {:array, :map}

    # DIL integration
    field :decision_envelope_id, :string
    field :dil_validated, :boolean, default: false

    # Audit
    field :analyzed_by, :string
    field :authorized_by, :string

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(detection, attrs) do
    detection
    |> cast(attrs, [
      :content_hash, :detection_type, :variant, :detected, :confidence,
      :uncertainty, :severity, :technique_matches, :pattern_matches,
      :decision_envelope_id, :dil_validated, :analyzed_by, :authorized_by
    ])
    |> validate_required([:content_hash, :detection_type, :variant, :detected])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:uncertainty, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_epistemic_cap()
  end

  defp validate_epistemic_cap(changeset) do
    confidence = get_field(changeset, :confidence) || 0.0
    uncertainty = get_field(changeset, :uncertainty) || 0.0

    if confidence + uncertainty > 1.0 do
      add_error(changeset, :confidence, "confidence + uncertainty must be <= 1.0")
    else
      changeset
    end
  end
end
```

### 6.3 Graph Storage (KuzuDB)

```elixir
defmodule PrismaticManipulation.Storage.Graph.ManipulationGraph do
  @moduledoc """
  Graph storage for manipulation relationships using KuzuDB.

  Models:
  - Techniques and their relationships
  - Detection networks
  - Attribution graphs
  - Evidence chains
  """

  alias PrismaticStorageKuzudb.Client

  @node_types [
    :technique,
    :pattern,
    :detection,
    :incident,
    :evidence,
    :actor,
    :target,
    :countermeasure
  ]

  @edge_types [
    :uses_technique,
    :detected_by,
    :part_of_incident,
    :supports_evidence,
    :attributed_to,
    :targets,
    :countered_by,
    :similar_to,
    :derives_from
  ]

  @doc """
  Create the manipulation graph schema.
  """
  @spec create_schema(client :: Client.t()) :: :ok | {:error, term()}
  def create_schema(client) do
    with :ok <- create_node_tables(client),
         :ok <- create_edge_tables(client),
         :ok <- create_indexes(client) do
      :ok
    end
  end

  @doc """
  Store a detection with its relationships.
  """
  @spec store_detection(client :: Client.t(), detection :: map()) ::
          {:ok, id :: String.t()} | {:error, term()}
  def store_detection(client, detection) do
    # Create detection node
    with {:ok, detection_id} <- create_detection_node(client, detection),
         # Link to techniques
         :ok <- link_to_techniques(client, detection_id, detection.technique_matches),
         # Link to patterns
         :ok <- link_to_patterns(client, detection_id, detection.pattern_matches),
         # Link to evidence
         :ok <- link_to_evidence(client, detection_id, detection.evidence) do
      {:ok, detection_id}
    end
  end

  @doc """
  Query attribution graph for an incident.
  """
  @spec query_attribution(client :: Client.t(), incident_id :: String.t()) ::
          {:ok, attribution :: map()} | {:error, term()}
  def query_attribution(client, incident_id) do
    query = """
    MATCH (i:incident {id: $incident_id})-[:attributed_to]->(a:actor)
    OPTIONAL MATCH (i)-[:uses_technique]->(t:technique)
    OPTIONAL MATCH (i)-[:supports_evidence]->(e:evidence)
    RETURN a, COLLECT(DISTINCT t) AS techniques, COLLECT(DISTINCT e) AS evidence
    """

    Client.execute(client, query, %{incident_id: incident_id})
  end
end
```

---

## 7. Agent Integration Architecture

### 7.1 Manipulation Agent Registry

```elixir
defmodule PrismaticManipulation.Agents do
  @moduledoc """
  Agent integration for manipulation detection and analysis.

  Defines specialized agents for:
  - Detection coordination
  - Analysis orchestration
  - Response automation
  - Research workflows
  """

  @agent_registry %{
    # Detection agents
    manipulation_detector: %{
      id: "manipulation_detector",
      type: :detection,
      capabilities: [:detect, :classify, :alert],
      variant: :white,
      description: "Real-time manipulation detection agent"
    },

    pattern_analyzer: %{
      id: "pattern_analyzer",
      type: :analysis,
      capabilities: [:analyze_patterns, :correlate, :report],
      variant: :white,
      description: "Pattern analysis and correlation agent"
    },

    # Research agents (GRAY variant)
    technique_researcher: %{
      id: "technique_researcher",
      type: :research,
      capabilities: [:model, :simulate, :document],
      variant: :gray,
      authorization_required: [:research, :irb_approval],
      description: "Technique research and modeling agent"
    },

    countermeasure_developer: %{
      id: "countermeasure_developer",
      type: :development,
      capabilities: [:develop, :test, :deploy_countermeasure],
      variant: :gray,
      authorization_required: [:research],
      description: "Countermeasure development agent"
    },

    # Forensic agents (BLACK variant)
    threat_hunter: %{
      id: "threat_hunter",
      type: :forensics,
      capabilities: [:hunt, :investigate, :attribute],
      variant: :black,
      authorization_required: [:security, :incident_context],
      description: "Active threat hunting agent"
    },

    evidence_collector: %{
      id: "evidence_collector",
      type: :forensics,
      capabilities: [:collect, :preserve, :chain_custody],
      variant: :black,
      authorization_required: [:security, :legal],
      description: "Forensic evidence collection agent"
    }
  }

  @doc """
  Register manipulation agents with the platform agent system.
  """
  @spec register_agents() :: {:ok, count :: non_neg_integer()} | {:error, term()}
  def register_agents do
    @agent_registry
    |> Enum.map(fn {_id, spec} ->
      PrismaticAgents.start_agent(spec)
    end)
    |> Enum.count(fn
      {:ok, _} -> true
      _ -> false
    end)
    |> then(&{:ok, &1})
  end

  @doc """
  Get agent for specific operation.
  """
  @spec agent_for_operation(operation :: atom(), variant :: atom()) ::
          {:ok, agent_spec :: map()} | {:error, :no_suitable_agent}
  def agent_for_operation(operation, variant) do
    @agent_registry
    |> Enum.find(fn {_id, spec} ->
      operation in spec.capabilities and spec.variant == variant
    end)
    |> case do
      {_id, spec} -> {:ok, spec}
      nil -> {:error, :no_suitable_agent}
    end
  end
end
```

### 7.2 Agent Workflows

```elixir
defmodule PrismaticManipulation.Agents.Workflows do
  @moduledoc """
  Multi-agent workflows for manipulation operations.
  """

  alias PrismaticAgents.Coordination.TaskRouter

  @doc """
  Execute a complete detection workflow.
  """
  @spec detection_workflow(content :: term(), opts :: keyword()) ::
          {:ok, result :: map()} | {:error, term()}
  def detection_workflow(content, opts \\ []) do
    # Phase 1: Initial detection
    detection_task = %{
      type: :manipulation_detection,
      requirements: [:detect, :classify],
      priority: :high,
      data: %{content: content, opts: opts}
    }

    with {:ok, detection} <- TaskRouter.route_and_execute(detection_task),
         # Phase 2: Pattern analysis (if manipulation detected)
         {:ok, analysis} <- maybe_analyze_patterns(detection),
         # Phase 3: Alert generation (if needed)
         :ok <- maybe_generate_alert(detection, analysis) do
      {:ok, %{
        detection: detection,
        analysis: analysis,
        timestamp: DateTime.utc_now()
      }}
    end
  end

  @doc """
  Execute a forensic investigation workflow.
  """
  @spec forensic_workflow(incident :: map(), authorization :: map()) ::
          {:ok, investigation :: map()} | {:error, term()}
  def forensic_workflow(incident, authorization) do
    # Verify authorization
    with :ok <- verify_forensic_authorization(authorization),
         # Phase 1: Evidence collection
         {:ok, evidence} <- collect_evidence(incident, authorization),
         # Phase 2: Timeline reconstruction
         {:ok, timeline} <- reconstruct_timeline(incident, evidence),
         # Phase 3: Attribution analysis
         {:ok, attribution} <- analyze_attribution(incident, evidence, timeline),
         # Phase 4: Report generation
         {:ok, report} <- generate_forensic_report(incident, evidence, timeline, attribution) do
      {:ok, report}
    end
  end
end
```

---

## 8. Web Layer and Dashboards

### 8.1 LiveView Components

```elixir
defmodule PrismaticWeb.Live.ManipulationDashboard do
  @moduledoc """
  LiveView dashboard for manipulation monitoring.
  """

  use PrismaticWeb, :live_view

  alias PrismaticManipulation.Detection.Engine
  alias PrismaticManipulation.Storage.Adapter

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "manipulation:detections")

      # Schedule periodic refresh
      :timer.send_interval(5000, self(), :refresh_stats)
    end

    {:ok, assign(socket,
      current_user: session["current_user"],
      variant: :white,
      recent_detections: [],
      stats: load_stats(),
      filters: default_filters()
    )}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    {:noreply, assign(socket, stats: load_stats())}
  end

  @impl true
  def handle_info({:new_detection, detection}, socket) do
    updated = [detection | socket.assigns.recent_detections] |> Enum.take(50)
    {:noreply, assign(socket, recent_detections: updated)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="manipulation-dashboard">
      <.header>
        Manipulation Detection Dashboard
        <:subtitle>Variant: <%= @variant %></:subtitle>
      </.header>

      <!-- Stats Grid -->
      <div class="grid grid-cols-4 gap-4 mb-8">
        <.stat_card title="Total Detections" value={@stats.total} />
        <.stat_card title="High Severity" value={@stats.high_severity} color="red" />
        <.stat_card title="Detection Rate" value={"#{@stats.rate}/min"} />
        <.stat_card title="Avg Confidence" value={"#{Float.round(@stats.avg_confidence * 100, 1)}%"} />
      </div>

      <!-- Detection Feed -->
      <.live_component
        module={PrismaticWeb.Live.ManipulationDetectionFeed}
        id="detection-feed"
        detections={@recent_detections}
        variant={@variant}
      />

      <!-- Technique Distribution -->
      <.live_component
        module={PrismaticWeb.Live.TechniqueDistribution}
        id="technique-dist"
        stats={@stats.technique_distribution}
      />
    </div>
    """
  end
end
```

### 8.2 API Endpoints

```elixir
defmodule PrismaticWeb.ManipulationController do
  @moduledoc """
  REST API for manipulation operations.
  """

  use PrismaticWeb, :controller

  alias PrismaticManipulation
  alias PrismaticManipulation.Safety.Gate

  @doc """
  POST /api/manipulation/detect
  Analyze content for manipulation patterns.
  """
  def detect(conn, %{"content" => content} = params) do
    variant = get_variant(conn)
    context = build_context(conn, params)

    with {:ok, authorization} <- Gate.authorize(:detect, context),
         {:ok, result} <- PrismaticManipulation.detect(content, variant: variant) do
      json(conn, %{
        success: true,
        detected: result.detected,
        confidence: result.confidence,
        techniques: result.technique_matches,
        authorization_id: authorization.id
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{success: false, error: format_error(reason)})
    end
  end

  @doc """
  GET /api/manipulation/techniques
  List available techniques (filtered by variant).
  """
  def list_techniques(conn, params) do
    variant = get_variant(conn)
    category = params["category"]

    techniques = PrismaticManipulation.list_techniques(
      variant: variant,
      category: category
    )

    json(conn, %{
      techniques: techniques,
      count: length(techniques),
      variant: variant
    })
  end

  @doc """
  POST /api/manipulation/analyze
  Deep analysis of content (requires authorization).
  """
  def analyze(conn, %{"content" => content} = params) do
    variant = get_variant(conn)
    context = build_context(conn, params)

    with {:ok, authorization} <- Gate.authorize(:analyze, context, variant: variant),
         {:ok, analysis} <- PrismaticManipulation.analyze(content,
           variant: variant,
           depth: params["depth"] || :standard
         ) do
      json(conn, %{
        success: true,
        analysis: analysis,
        authorization_id: authorization.id
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:forbidden)
        |> json(%{success: false, error: format_error(reason)})
    end
  end
end
```

---

## 9. Composability Design

### 9.1 Modular Component Architecture

```elixir
defmodule PrismaticManipulation.Composability do
  @moduledoc """
  Composable module design for safe combination of manipulation components.

  Design Principles:
  1. Components are variant-scoped (cannot exceed variant boundaries)
  2. Composition produces lower-privilege result (intersection)
  3. Safety gates are additive (all must pass)
  4. Audit trails are cumulative
  """

  @doc """
  Compose multiple detectors into a pipeline.
  """
  @spec compose_detectors([detector :: module()], opts :: keyword()) ::
          {:ok, composed :: module()} | {:error, term()}
  def compose_detectors(detectors, opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)

    # Verify all detectors are compatible with variant
    with :ok <- verify_variant_compatibility(detectors, variant) do
      {:ok, build_composed_detector(detectors, variant)}
    end
  end

  @doc """
  Compose analysis modules.
  """
  @spec compose_analyzers([analyzer :: module()], opts :: keyword()) ::
          {:ok, composed :: module()} | {:error, term()}
  def compose_analyzers(analyzers, opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)

    with :ok <- verify_variant_compatibility(analyzers, variant) do
      {:ok, build_composed_analyzer(analyzers, variant)}
    end
  end

  @doc """
  Create a safe pipeline from components.
  """
  @spec build_pipeline(components :: [module()], opts :: keyword()) ::
          {:ok, pipeline :: Pipeline.t()} | {:error, term()}
  def build_pipeline(components, opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)

    with :ok <- verify_pipeline_safety(components, variant),
         :ok <- verify_data_flow(components),
         {:ok, pipeline} <- construct_pipeline(components, opts) do
      {:ok, pipeline}
    end
  end
end
```

### 9.2 Safe Composition Rules

```elixir
defmodule PrismaticManipulation.Composability.Rules do
  @moduledoc """
  Rules for safe component composition.
  """

  @composition_rules %{
    # Variant intersection (most restrictive wins)
    variant_composition: %{
      white: %{white: :white, gray: :white, black: :white},
      gray: %{white: :white, gray: :gray, black: :gray},
      black: %{white: :white, gray: :gray, black: :black}
    },

    # Capability composition
    capability_rules: [
      # Detection capabilities
      {:detect, :detect, :detect},
      {:detect, :analyze, :detect_analyze},
      {:detect, :respond, :detect_respond},

      # Analysis capabilities (require authorization)
      {:analyze, :model, :analyze_model},
      {:analyze, :simulate, :forbidden},  # Cannot combine

      # Response capabilities
      {:respond, :countermeasure, :respond_counter},
      {:respond, :alert, :respond_alert}
    ],

    # Safety inheritance (additive)
    safety_composition: :additive,

    # Audit composition (cumulative)
    audit_composition: :cumulative
  }

  @doc """
  Compute the resulting variant when composing components.
  """
  @spec compose_variants(variant_a :: atom(), variant_b :: atom()) :: atom()
  def compose_variants(a, b) do
    get_in(@composition_rules, [:variant_composition, a, b])
  end

  @doc """
  Check if capability composition is allowed.
  """
  @spec allowed_composition?(cap_a :: atom(), cap_b :: atom()) :: boolean()
  def allowed_composition?(a, b) do
    @composition_rules.capability_rules
    |> Enum.any?(fn
      {^a, ^b, result} -> result != :forbidden
      {^b, ^a, result} -> result != :forbidden
      _ -> false
    end)
  end
end
```

---

## 10. Performance Architecture

### 10.1 Real-Time Detection Requirements

```elixir
defmodule PrismaticManipulation.Performance do
  @moduledoc """
  Performance specifications for manipulation detection.
  """

  @performance_targets %{
    detection: %{
      # Latency targets
      p50_latency_ms: 50,
      p95_latency_ms: 200,
      p99_latency_ms: 500,

      # Throughput targets
      min_throughput_per_second: 1000,
      target_throughput_per_second: 5000,

      # Accuracy targets
      min_precision: 0.85,
      min_recall: 0.80,
      max_false_positive_rate: 0.05
    },

    analysis: %{
      # Latency targets (more lenient for deep analysis)
      p50_latency_ms: 500,
      p95_latency_ms: 2000,
      p99_latency_ms: 5000,

      # Throughput targets
      min_throughput_per_second: 100,
      target_throughput_per_second: 500
    },

    forensics: %{
      # No hard latency requirements
      # Focus on completeness and accuracy
      min_evidence_coverage: 0.95,
      min_attribution_confidence: 0.80
    }
  }

  @doc """
  Get performance targets for operation type.
  """
  @spec targets(operation_type :: atom()) :: map()
  def targets(operation_type), do: Map.get(@performance_targets, operation_type)
end
```

### 10.2 Caching Architecture

```elixir
defmodule PrismaticManipulation.Cache do
  @moduledoc """
  Caching layer for manipulation detection.

  Caches:
  - Technique signatures (long TTL)
  - Pattern matches (content-based)
  - Detection results (short TTL)
  - ML model predictions (session-based)
  """

  @cache_config %{
    technique_signatures: %{
      ttl_seconds: 3600,  # 1 hour
      max_entries: 10_000,
      strategy: :lru
    },

    pattern_matches: %{
      ttl_seconds: 300,  # 5 minutes
      max_entries: 100_000,
      strategy: :lfu,
      key_function: &content_hash/1
    },

    detection_results: %{
      ttl_seconds: 60,  # 1 minute
      max_entries: 50_000,
      strategy: :lru,
      key_function: &detection_key/1
    },

    model_predictions: %{
      ttl_seconds: 900,  # 15 minutes
      max_entries: 25_000,
      strategy: :lru
    }
  }

  @doc """
  Initialize caching layer.
  """
  @spec init() :: :ok
  def init do
    for {cache_name, config} <- @cache_config do
      :ets.new(cache_name, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])
    end

    :ok
  end

  @doc """
  Get cached value or compute and cache.
  """
  @spec fetch(cache :: atom(), key :: term(), compute :: (-> term())) ::
          {:ok, value :: term()} | {:error, term()}
  def fetch(cache, key, compute) do
    case :ets.lookup(cache, key) do
      [{^key, value, expiry}] when expiry > System.monotonic_time(:second) ->
        {:ok, value}

      _ ->
        case compute.() do
          {:ok, value} ->
            ttl = @cache_config[cache].ttl_seconds
            expiry = System.monotonic_time(:second) + ttl
            :ets.insert(cache, {key, value, expiry})
            {:ok, value}

          error ->
            error
        end
    end
  end
end
```

### 10.3 Parallel Processing

```elixir
defmodule PrismaticManipulation.ParallelDetection do
  @moduledoc """
  Parallel detection for high-throughput scenarios.
  """

  @doc """
  Process multiple content items in parallel.
  """
  @spec detect_batch(items :: [term()], opts :: keyword()) ::
          {:ok, results :: [map()]} | {:error, term()}
  def detect_batch(items, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online() * 2)
    timeout = Keyword.get(opts, :timeout, 5_000)

    items
    |> Task.async_stream(
      fn item -> detect_single(item, opts) end,
      max_concurrency: max_concurrency,
      timeout: timeout,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, :timeout} -> {:error, :timeout}
      {:exit, reason} -> {:error, reason}
    end)
    |> then(&{:ok, &1})
  end

  @doc """
  Stream-based detection for large datasets.
  """
  @spec detect_stream(stream :: Enumerable.t(), opts :: keyword()) :: Enumerable.t()
  def detect_stream(stream, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, 100)

    stream
    |> Stream.chunk_every(chunk_size)
    |> Stream.flat_map(fn chunk ->
      case detect_batch(chunk, opts) do
        {:ok, results} -> results
        {:error, _} -> []
      end
    end)
  end
end
```

---

## 11. Safety and Safeguards

### 11.1 Multi-Layer Safety Architecture

```
                    ┌─────────────────────────────────────────────┐
                    │           LAYER 1: AUTHORIZATION            │
                    │   Variant verification, role checks, auth   │
                    └─────────────────────┬───────────────────────┘
                                          │
                    ┌─────────────────────┴───────────────────────┐
                    │        LAYER 2: WEAPONIZATION CHECK         │
                    │   Operation analysis, pattern detection     │
                    └─────────────────────┬───────────────────────┘
                                          │
                    ┌─────────────────────┴───────────────────────┐
                    │           LAYER 3: TRINITY GATE             │
                    │   Structural, logical, formal verification  │
                    └─────────────────────┬───────────────────────┘
                                          │
                    ┌─────────────────────┴───────────────────────┐
                    │           LAYER 4: RATE LIMITING            │
                    │   Request throttling, abuse prevention      │
                    └─────────────────────┬───────────────────────┘
                                          │
                    ┌─────────────────────┴───────────────────────┐
                    │            LAYER 5: AUDIT TRAIL             │
                    │   Complete logging, provenance tracking     │
                    └─────────────────────┬───────────────────────┘
                                          │
                    ┌─────────────────────┴───────────────────────┐
                    │          LAYER 6: CIRCUIT BREAKER           │
                    │   Automatic shutdown on anomaly detection   │
                    └─────────────────────────────────────────────┘
```

### 11.2 Safety Gate Implementation

```elixir
defmodule PrismaticManipulation.Safety.MultiLayerGate do
  @moduledoc """
  Multi-layer safety gate implementation.
  """

  alias PrismaticSafety.{
    TrinityGate,
    WeaponizationPrevention,
    ImmutableCore
  }

  @layers [
    :authorization,
    :weaponization_check,
    :trinity_gate,
    :rate_limiting,
    :audit_trail,
    :circuit_breaker
  ]

  @doc """
  Process operation through all safety layers.
  """
  @spec process(operation :: map(), context :: map()) ::
          {:ok, authorized :: map()} | {:error, layer :: atom(), reason :: term()}
  def process(operation, context) do
    Enum.reduce_while(@layers, {:ok, context}, fn layer, {:ok, ctx} ->
      case apply_layer(layer, operation, ctx) do
        {:ok, updated_ctx} -> {:cont, {:ok, updated_ctx}}
        {:error, reason} -> {:halt, {:error, layer, reason}}
      end
    end)
    |> case do
      {:ok, final_ctx} -> {:ok, build_authorization(operation, final_ctx)}
      error -> error
    end
  end

  defp apply_layer(:authorization, operation, context) do
    variant = context[:variant] || :white
    user = context[:user]

    if authorized?(operation, variant, user) do
      {:ok, Map.put(context, :authorization_passed, true)}
    else
      {:error, :unauthorized}
    end
  end

  defp apply_layer(:weaponization_check, operation, context) do
    case WeaponizationPrevention.analyze_operation(operation) do
      :safe -> {:ok, Map.put(context, :weaponization_check_passed, true)}
      {:blocked, reason} -> {:error, {:weaponization_blocked, reason}}
      {:flagged, warnings} ->
        # Allow with warnings for research variant
        if context[:variant] == :gray and has_irb_approval?(context) do
          {:ok, Map.put(context, :weaponization_warnings, warnings)}
        else
          {:error, {:weaponization_flagged, warnings}}
        end
    end
  end

  defp apply_layer(:trinity_gate, operation, context) do
    envelope = build_envelope(operation, context)

    case TrinityGate.validate(envelope) do
      {:ok, _} -> {:ok, Map.put(context, :trinity_gate_passed, true)}
      {:error, violations} -> {:error, {:trinity_gate_failed, violations}}
    end
  end

  defp apply_layer(:rate_limiting, operation, context) do
    key = rate_limit_key(operation, context)

    case check_rate_limit(key, operation) do
      :ok -> {:ok, context}
      {:error, :rate_exceeded} -> {:error, :rate_limit_exceeded}
    end
  end

  defp apply_layer(:audit_trail, operation, context) do
    audit_entry = build_audit_entry(operation, context)
    :ok = log_audit(audit_entry)
    {:ok, Map.put(context, :audit_id, audit_entry.id)}
  end

  defp apply_layer(:circuit_breaker, operation, context) do
    if circuit_open?(operation.type) do
      {:error, :circuit_open}
    else
      {:ok, context}
    end
  end
end
```

### 11.3 Immutable Principles

```elixir
defmodule PrismaticManipulation.Safety.ImmutablePrinciples do
  @moduledoc """
  Immutable safety principles that cannot be bypassed.

  These principles are enforced at compile-time where possible
  and runtime where necessary.
  """

  @principles %{
    no_creation: %{
      description: "System cannot create manipulation content",
      enforcement: :compile_time,
      bypass: :impossible
    },

    no_deployment: %{
      description: "System cannot deploy manipulation against real targets",
      enforcement: :runtime,
      bypass: :impossible
    },

    no_amplification: %{
      description: "System cannot amplify manipulation effects",
      enforcement: :runtime,
      bypass: :impossible
    },

    audit_mandatory: %{
      description: "All operations must be audited",
      enforcement: :compile_time,
      bypass: :impossible
    },

    variant_boundaries: %{
      description: "Operations cannot exceed variant authorization",
      enforcement: :runtime,
      bypass: :impossible
    },

    evidence_integrity: %{
      description: "Evidence chain must maintain integrity",
      enforcement: :runtime,
      bypass: :impossible
    }
  }

  @doc """
  Verify operation against immutable principles.
  """
  @spec verify(operation :: map()) :: :ok | {:error, violated_principle :: atom()}
  def verify(operation) do
    @principles
    |> Enum.find(fn {principle, _spec} ->
      violates_principle?(operation, principle)
    end)
    |> case do
      nil -> :ok
      {principle, _} -> {:error, principle}
    end
  end

  defp violates_principle?(operation, :no_creation) do
    operation[:type] in [:create_manipulation, :generate_content, :synthesize]
  end

  defp violates_principle?(operation, :no_deployment) do
    operation[:type] in [:deploy, :execute_against, :target] and
      not operation[:sandbox_mode]
  end

  defp violates_principle?(operation, :no_amplification) do
    operation[:type] in [:amplify, :spread, :propagate]
  end

  defp violates_principle?(_operation, _principle), do: false
end
```

---

## 12. Implementation Roadmap

### Phase 1: Foundation (Weeks 1-2)

```
Week 1:
- [ ] Create application skeleton
- [ ] Define core data structures (Technique, Pattern, Indicator)
- [ ] Implement taxonomy module
- [ ] Set up storage schemas
- [ ] Create basic safety gate

Week 2:
- [ ] Implement WHITE variant basics
- [ ] Create pattern detection engine
- [ ] Integrate with DIL (basic envelope)
- [ ] Set up telemetry
- [ ] Write foundation tests
```

### Phase 2: Detection Engine (Weeks 3-4)

```
Week 3:
- [ ] Implement rule-based detection
- [ ] Add heuristic detection
- [ ] Create hybrid detection engine
- [ ] Implement caching layer
- [ ] Performance optimization

Week 4:
- [ ] Real-time detection streaming
- [ ] Batch processing support
- [ ] Alert generation system
- [ ] Integration tests
- [ ] Performance benchmarks
```

### Phase 3: Technique Library (Weeks 5-6)

```
Week 5:
- [ ] Cognitive manipulation techniques
- [ ] Emotional manipulation techniques
- [ ] Social manipulation techniques

Week 6:
- [ ] Informational manipulation techniques
- [ ] Technical manipulation techniques
- [ ] Countermeasure library
```

### Phase 4: Advanced Features (Weeks 7-8)

```
Week 7:
- [ ] GRAY variant (sandbox)
- [ ] Research workflows
- [ ] Technique modeling

Week 8:
- [ ] BLACK variant (forensics)
- [ ] Evidence collection
- [ ] Attribution system
```

### Phase 5: Integration (Weeks 9-10)

```
Week 9:
- [ ] Full DIL integration
- [ ] Agent integration
- [ ] Web dashboards

Week 10:
- [ ] Graph storage (KuzuDB)
- [ ] Complete API
- [ ] Documentation
```

### Phase 6: Hardening (Weeks 11-12)

```
Week 11:
- [ ] Security audit
- [ ] Performance tuning
- [ ] Stress testing

Week 12:
- [ ] Final documentation
- [ ] Training materials
- [ ] Production readiness
```

---

## 13. API Reference

### 13.1 Main Module API

```elixir
defmodule PrismaticManipulation do
  @moduledoc """
  Main API for the Prismatic Manipulation system.
  """

  @doc """
  Detect manipulation in content.

  ## Options
  - `:variant` - Variant to use (:white, :gray, :black)
  - `:categories` - Categories to check (default: all)
  - `:min_confidence` - Minimum confidence threshold
  - `:include_evidence` - Include detection evidence

  ## Examples

      {:ok, result} = PrismaticManipulation.detect(content)
      {:ok, result} = PrismaticManipulation.detect(content, variant: :white)
  """
  @spec detect(content :: term(), opts :: keyword()) ::
          {:ok, result :: map()} | {:error, term()}
  def detect(content, opts \\ [])

  @doc """
  Analyze content for manipulation patterns (requires authorization).
  """
  @spec analyze(content :: term(), opts :: keyword()) ::
          {:ok, analysis :: map()} | {:error, term()}
  def analyze(content, opts \\ [])

  @doc """
  Protect content from manipulation techniques.
  """
  @spec protect(content :: term(), opts :: keyword()) ::
          {:ok, protected :: term()} | {:error, term()}
  def protect(content, opts \\ [])

  @doc """
  Generate alert for detected manipulation.
  """
  @spec alert(detection :: map(), opts :: keyword()) ::
          {:ok, alert :: map()} | {:error, term()}
  def alert(detection, opts \\ [])

  @doc """
  List available techniques.
  """
  @spec list_techniques(opts :: keyword()) :: [Technique.t()]
  def list_techniques(opts \\ [])

  @doc """
  Get technique by ID.
  """
  @spec get_technique(id :: String.t()) ::
          {:ok, Technique.t()} | {:error, :not_found}
  def get_technique(id)

  @doc """
  Get countermeasures for a technique.
  """
  @spec countermeasures(technique_id :: String.t()) :: [Countermeasure.t()]
  def countermeasures(technique_id)
end
```

### 13.2 Detection API

```elixir
defmodule PrismaticManipulation.Detection do
  @doc """
  Start detection engine.
  """
  @spec start_engine(opts :: keyword()) :: {:ok, pid()} | {:error, term()}
  def start_engine(opts \\ [])

  @doc """
  Stop detection engine.
  """
  @spec stop_engine(engine :: pid()) :: :ok
  def stop_engine(engine)

  @doc """
  Process content through detection engine.
  """
  @spec process(engine :: pid(), content :: term(), opts :: keyword()) ::
          {:ok, result :: map()} | {:error, term()}
  def process(engine, content, opts \\ [])

  @doc """
  Stream detection for continuous content.
  """
  @spec stream(engine :: pid(), stream :: Enumerable.t(), opts :: keyword()) ::
          Enumerable.t()
  def stream(engine, stream, opts \\ [])
end
```

### 13.3 Forensics API (BLACK variant)

```elixir
defmodule PrismaticManipulation.Forensics do
  @doc """
  Collect evidence for an incident (requires authorization).
  """
  @spec collect_evidence(incident :: map(), authorization :: map()) ::
          {:ok, evidence :: map()} | {:error, term()}
  def collect_evidence(incident, authorization)

  @doc """
  Build timeline for an incident.
  """
  @spec build_timeline(incident :: map(), evidence :: map()) ::
          {:ok, timeline :: [map()]} | {:error, term()}
  def build_timeline(incident, evidence)

  @doc """
  Analyze attribution for an incident.
  """
  @spec analyze_attribution(incident :: map(), opts :: keyword()) ::
          {:ok, attribution :: map()} | {:error, term()}
  def analyze_attribution(incident, opts \\ [])

  @doc """
  Generate forensic report.
  """
  @spec generate_report(incident :: map(), opts :: keyword()) ::
          {:ok, report :: map()} | {:error, term()}
  def generate_report(incident, opts \\ [])
end
```

---

## Appendices

### A. Manipulation Technique Reference

See `priv/patterns/*.json` for complete technique definitions.

### B. DIL Decision Types

| Type | Description | Variant |
|------|-------------|---------|
| `manipulation_detected` | Manipulation found | All |
| `manipulation_blocked` | Manipulation prevented | All |
| `manipulation_analyzed` | Deep analysis complete | Gray, Black |
| `countermeasure_deployed` | Defense activated | All |
| `alert_generated` | Alert sent | All |
| `evidence_collected` | Evidence gathered | Black |
| `attribution_made` | Source identified | Black |
| `no_manipulation` | Content clean | All |

### C. Safety Gate Error Codes

| Code | Layer | Description |
|------|-------|-------------|
| `AUTH_001` | Authorization | Invalid credentials |
| `AUTH_002` | Authorization | Variant not authorized |
| `WEAP_001` | Weaponization | Blocked operation |
| `WEAP_002` | Weaponization | Flagged for review |
| `TRIN_001` | Trinity Gate | Structural violation |
| `TRIN_002` | Trinity Gate | Logical violation |
| `RATE_001` | Rate Limiting | Rate exceeded |
| `CIRC_001` | Circuit Breaker | Circuit open |

---

**Document Status**: DRAFT
**Review Required**: Security Team, Ethics Board
**Next Update**: After Phase 1 completion

*Generated by Claude Opus 4.5 for Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
