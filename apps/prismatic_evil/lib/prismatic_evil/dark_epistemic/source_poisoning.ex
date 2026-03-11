defmodule PrismaticEvil.DarkEpistemic.SourcePoisoning do
  @moduledoc """
  Source Poisoning Detection Module

  Detects and analyzes corruption of information sources and supply chain attacks on knowledge.
  Identifies patterns where trusted sources are compromised, fabricated, or impersonated.

  ## Detection Focus

  This module performs DEFENSIVE detection and analysis:
  - Identifies compromised or fabricated sources
  - Calculates credibility indicators
  - Performs cross-reference verification suggestions
  - Computes trust scores for information sources

  ## Poisoning Vector Detection

  ### 1. Credential Fabrication
  Detection of fake or unverifiable credentials presented as authoritative.
  - **Markers**: Vague institutional claims, unverifiable titles
  - **Detection**: Credential pattern analysis, verification gap identification

  ### 2. Authority Impersonation
  Detection of false claims of expertise or institutional affiliation.
  - **Markers**: Expert-sounding language without substance, borrowed authority
  - **Detection**: Authority claim analysis, expertise verification patterns

  ### 3. Source Hijacking
  Detection of legitimate source names used to push false information.
  - **Markers**: Misattribution, context manipulation, quote distortion
  - **Detection**: Attribution verification patterns, source consistency analysis

  ### 4. Astroturfing Detection
  Detection of fake grassroots movements or manufactured public opinion.
  - **Markers**: Coordinated messaging, templated responses, artificial enthusiasm
  - **Detection**: Pattern similarity analysis, coordination timing

  ### 5. Sockpuppetry Detection
  Detection of fake identities used to amplify messages or create false consensus.
  - **Markers**: Account behavior patterns, content similarity, timing coordination
  - **Detection**: Identity clustering, behavioral analysis

  ## Research Applications

  - Source verification system development
  - Trust chain analysis methodology
  - Information provenance tracking systems
  - Supply chain integrity assessment
  """

  # Note: Config available for data-driven pattern loading
  # alias PrismaticEvil.Config

  @poisoning_types [
    :credential_fabrication,
    :authority_impersonation,
    :source_hijacking,
    :astroturfing,
    :sockpuppetry
  ]

  @type poisoning_pattern :: %{
          type: poisoning_type(),
          subtype: atom(),
          confidence: float(),
          severity: severity_level(),
          evidence: [evidence_item()],
          mechanism: String.t(),
          detection_basis: String.t(),
          affected_sources: [String.t()],
          trust_impact: trust_impact_analysis()
        }

  @type poisoning_type ::
          :credential_fabrication
          | :authority_impersonation
          | :source_hijacking
          | :astroturfing
          | :sockpuppetry

  @type severity_level :: :low | :medium | :high | :critical

  @type evidence_item :: %{
          indicator: String.t(),
          weight: float(),
          location: term()
        }

  @type trust_impact_analysis :: %{
          affected_trust_chains: [atom()],
          contamination_vector: [float()],
          credibility_deviation: float()
        }

  # Linguistic markers for credential fabrication detection
  @credential_fabrication_markers [
    "expert in",
    "specialist in",
    "years of experience",
    "certified",
    "licensed",
    "trained in",
    "qualified"
  ]

  # Markers for vague authority claims
  @vague_authority_markers [
    "experts say",
    "scientists agree",
    "research shows",
    "studies prove",
    "according to experts",
    "leading researchers",
    "top scientists",
    "renowned experts"
  ]

  # Markers for potential astroturfing
  @astroturfing_markers [
    "everyone is talking about",
    "people everywhere are",
    "the movement is growing",
    "thousands have joined",
    "grassroots support",
    "ordinary people",
    "real Americans",
    "real people like us"
  ]

  # Markers for manufactured endorsements
  @manufactured_endorsement_markers [
    "I was skeptical at first",
    "I never believed until",
    "this changed my life",
    "you won't believe",
    "amazing results",
    "life-changing"
  ]

  @doc """
  Analyzes content for source poisoning patterns.

  ## Parameters
  - `content` - Preprocessed content map with tokens and metadata
  - `depth` - Analysis depth (:surface, :standard, :deep)

  ## Returns
  List of detected source poisoning patterns with evidence and severity.
  """
  @spec analyze(content :: map(), depth :: atom()) :: {:ok, [poisoning_pattern()]}
  def analyze(content, depth \\ :standard) do
    patterns =
      @poisoning_types
      |> Enum.flat_map(&detect_poisoning_type(&1, content, depth))
      |> deduplicate_patterns()
      |> calculate_composite_severity()

    {:ok, patterns}
  end

  @doc """
  Quick scan for source poisoning indicators without full analysis.
  """
  @spec quick_indicators(content :: map()) :: [map()]
  def quick_indicators(content) do
    text = extract_text(content)

    indicators =
      [
        scan_credential_markers(text),
        scan_authority_markers(text),
        scan_astroturfing_markers(text),
        scan_endorsement_markers(text)
      ]
      |> List.flatten()
      |> Enum.map(fn {marker, type} ->
        %{
          type: :source_poisoning,
          subtype: type,
          indicator: marker,
          confidence: 0.4,
          severity: :low,
          domain: :dark_epistemic
        }
      end)

    indicators
  end

  @doc """
  Analyzes a specific source for credibility indicators.

  Performs deep analysis including:
  - Credential verification patterns
  - Authority claim analysis
  - Cross-reference recommendations
  - Trust score calculation
  """
  @spec analyze_source(source :: map(), context :: map()) :: {:ok, map()}
  def analyze_source(source, context \\ %{}) do
    text = source[:content] || source[:text] || ""
    claimed_credentials = source[:credentials] || []

    analysis = %{
      source: source,
      credential_analysis: analyze_credentials(text, claimed_credentials),
      authority_analysis: analyze_authority_claims(text),
      verification_gaps: identify_verification_gaps(source, context),
      trust_score: calculate_trust_score(source, context),
      recommended_verification: suggest_verification_steps(source),
      poisoning_indicators: detect_poisoning_indicators(text),
      countermeasures: generate_countermeasures(text)
    }

    {:ok, analysis}
  end

  @doc """
  Assesses trust chain integrity for a set of sources.

  Analyzes how source credibility impacts downstream information.
  """
  @spec assess_trust_chain(sources :: [map()], opts :: keyword()) :: {:ok, map()}
  def assess_trust_chain(sources, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)

    assessments =
      Enum.map(sources, fn source ->
        {:ok, analysis} = analyze_source(source)
        analysis
      end)

    chain_analysis = %{
      source_count: length(sources),
      assessments: assessments,
      overall_trust: calculate_chain_trust(assessments),
      weak_links: identify_weak_links(assessments),
      contamination_risk: assess_contamination_risk(assessments),
      chain_integrity: calculate_chain_integrity(assessments, depth),
      recommendations: generate_chain_recommendations(assessments)
    }

    {:ok, chain_analysis}
  end

  # Detection Functions

  defp detect_poisoning_type(:credential_fabrication, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for vague credential claims
    patterns =
      if has_vague_credentials?(text) do
        [
          %{
            type: :credential_fabrication,
            subtype: :vague_credentials,
            confidence: calculate_confidence(:vague_credentials, depth),
            severity: :medium,
            evidence: extract_credential_evidence(text),
            mechanism:
              "Claims credentials without verifiable specifics, exploiting authority bias",
            detection_basis:
              "Credential claims lack institutional affiliation, dates, or verification paths",
            affected_sources: extract_claimed_sources(text),
            trust_impact: %{
              affected_trust_chains: [:source_credibility, :expertise_assessment],
              contamination_vector: [0.3, 0.4, 0.3],
              credibility_deviation: 0.35
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for unverifiable expertise claims
    patterns =
      if has_unverifiable_expertise?(text) do
        [
          %{
            type: :credential_fabrication,
            subtype: :unverifiable_expertise,
            confidence: calculate_confidence(:unverifiable_expertise, depth),
            severity: :high,
            evidence: extract_expertise_evidence(text),
            mechanism: "Claims specialized knowledge without demonstrable evidence or credentials",
            detection_basis:
              "Expertise claims cannot be verified through standard credential channels",
            affected_sources: [],
            trust_impact: %{
              affected_trust_chains: [:expertise_trust, :information_quality],
              contamination_vector: [0.4, 0.5, 0.3],
              credibility_deviation: 0.45
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_poisoning_type(:authority_impersonation, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for vague authority appeals
    patterns =
      if has_vague_authority_appeal?(text) do
        [
          %{
            type: :authority_impersonation,
            subtype: :vague_authority_appeal,
            confidence: calculate_confidence(:vague_authority_appeal, depth),
            severity: :high,
            evidence: extract_authority_evidence(text),
            mechanism: "References unnamed experts or studies to borrow credibility",
            detection_basis:
              "Authority appeals lack specific names, institutions, or verifiable citations",
            affected_sources: [],
            trust_impact: %{
              affected_trust_chains: [:authority_trust, :source_evaluation],
              contamination_vector: [0.4, 0.4, 0.3],
              credibility_deviation: 0.4
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for institutional impersonation patterns
    patterns =
      if has_institutional_impersonation?(text) do
        [
          %{
            type: :authority_impersonation,
            subtype: :institutional_impersonation,
            confidence: calculate_confidence(:institutional_impersonation, depth),
            severity: :critical,
            evidence: extract_institutional_evidence(text),
            mechanism:
              "Claims institutional affiliation or endorsement that cannot be verified",
            detection_basis:
              "Institutional claims don't match known organizational communication patterns",
            affected_sources: [],
            trust_impact: %{
              affected_trust_chains: [:institutional_trust, :organizational_credibility],
              contamination_vector: [0.5, 0.4, 0.4],
              credibility_deviation: 0.5
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_poisoning_type(:source_hijacking, content, depth) do
    text = extract_text(content)

    if has_source_hijacking_indicators?(text) do
      [
        %{
          type: :source_hijacking,
          subtype: :misattribution,
          confidence: calculate_confidence(:misattribution, depth),
          severity: :high,
          evidence: extract_hijacking_evidence(text),
          mechanism: "Uses legitimate source names to lend credibility to unverified claims",
          detection_basis: "Attribution patterns inconsistent with cited source's known positions",
          affected_sources: extract_hijacked_sources(text),
          trust_impact: %{
            affected_trust_chains: [:source_integrity, :citation_trust],
            contamination_vector: [0.4, 0.45, 0.3],
            credibility_deviation: 0.42
          }
        }
      ]
    else
      []
    end
  end

  defp detect_poisoning_type(:astroturfing, content, depth) do
    text = extract_text(content)

    patterns = []

    # Check for manufactured grassroots indicators
    patterns =
      if has_astroturfing_indicators?(text) do
        [
          %{
            type: :astroturfing,
            subtype: :manufactured_grassroots,
            confidence: calculate_confidence(:manufactured_grassroots, depth),
            severity: :high,
            evidence: extract_astroturfing_evidence(text),
            mechanism:
              "Creates appearance of organic public support through coordinated messaging",
            detection_basis:
              "Language patterns suggest manufactured rather than organic grassroots activity",
            affected_sources: [],
            trust_impact: %{
              affected_trust_chains: [:social_proof, :public_opinion],
              contamination_vector: [0.45, 0.4, 0.3],
              credibility_deviation: 0.43
            }
          }
          | patterns
        ]
      else
        patterns
      end

    # Check for manufactured testimonials
    patterns =
      if has_manufactured_endorsements?(text) do
        [
          %{
            type: :astroturfing,
            subtype: :manufactured_endorsements,
            confidence: calculate_confidence(:manufactured_endorsements, depth),
            severity: :medium,
            evidence: extract_endorsement_evidence(text),
            mechanism: "Uses templated or exaggerated personal testimonials for social proof",
            detection_basis: "Testimonial patterns match known manufactured endorsement templates",
            affected_sources: [],
            trust_impact: %{
              affected_trust_chains: [:testimonial_trust, :social_validation],
              contamination_vector: [0.35, 0.4, 0.25],
              credibility_deviation: 0.35
            }
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_poisoning_type(:sockpuppetry, content, depth) do
    text = extract_text(content)
    metadata = Map.get(content, :metadata, %{})

    if has_sockpuppetry_indicators?(text, metadata) do
      [
        %{
          type: :sockpuppetry,
          subtype: :coordinated_amplification,
          confidence: calculate_confidence(:coordinated_amplification, depth),
          severity: :high,
          evidence: extract_sockpuppetry_evidence(text, metadata),
          mechanism:
            "Multiple fake identities amplify messages to create illusion of widespread support",
          detection_basis: "Content and timing patterns suggest coordinated inauthentic behavior",
          affected_sources: [],
          trust_impact: %{
            affected_trust_chains: [:identity_trust, :consensus_evaluation],
            contamination_vector: [0.4, 0.45, 0.35],
            credibility_deviation: 0.4
          }
        }
      ]
    else
      []
    end
  end

  # Helper Functions

  defp extract_text(%{raw: text}) when is_binary(text), do: text
  defp extract_text(%{text: text}) when is_binary(text), do: text
  defp extract_text(%{content: text}) when is_binary(text), do: text
  defp extract_text(%{tokens: tokens}) when is_list(tokens), do: Enum.join(tokens, " ")
  defp extract_text(text) when is_binary(text), do: text
  defp extract_text(_), do: ""

  defp has_vague_credentials?(text) do
    downcased = String.downcase(text)

    # Must have credential claims BUT lack specific verifiable details
    has_claims = Enum.any?(@credential_fabrication_markers, &String.contains?(downcased, &1))

    lacks_specifics =
      not (text =~ ~r/\b(University|Institute|College|PhD|MD|JD|CPA|PE)\b/i) and
        not (text =~ ~r/\b(since|from|graduated|earned)\s+\d{4}\b/i)

    has_claims and lacks_specifics
  end

  defp has_unverifiable_expertise?(text) do
    downcased = String.downcase(text)

    expertise_claims = ["expert", "specialist", "authority on", "leading", "renowned", "pioneer"]

    has_expertise_claim = Enum.any?(expertise_claims, &String.contains?(downcased, &1))
    lacks_credentials = not (text =~ ~r/\b(published|peer-reviewed|journal|doi|isbn)\b/i)

    has_expertise_claim and lacks_credentials
  end

  defp has_vague_authority_appeal?(text) do
    downcased = String.downcase(text)

    Enum.any?(@vague_authority_markers, &String.contains?(downcased, &1)) and
      not (text =~ ~r/\b(Dr\.|Prof\.|[A-Z][a-z]+ University|Journal of)\b/)
  end

  defp has_institutional_impersonation?(text) do
    # Check for institutional claims without proper context
    has_institutional_ref =
      text =~ ~r/\b(government|official|agency|department|ministry|bureau)\b/i

    lacks_verification = not (text =~ ~r/\b(\.gov|official statement|press release|dated)\b/i)

    has_institutional_ref and lacks_verification
  end

  defp has_source_hijacking_indicators?(text) do
    # Check for citation patterns that suggest misattribution
    has_citation = text =~ ~r/\b(according to|said|stated|reported|claimed)\b/i

    has_vague_source = text =~ ~r/\b(a spokesperson|sources|officials|insiders|observers)\b/i

    has_citation and has_vague_source
  end

  defp has_astroturfing_indicators?(text) do
    downcased = String.downcase(text)
    Enum.any?(@astroturfing_markers, &String.contains?(downcased, &1))
  end

  defp has_manufactured_endorsements?(text) do
    downcased = String.downcase(text)
    Enum.any?(@manufactured_endorsement_markers, &String.contains?(downcased, &1))
  end

  defp has_sockpuppetry_indicators?(_text, metadata) do
    # Check metadata for coordination indicators
    # In real implementation, would analyze timing, account age, posting patterns
    Map.get(metadata, :suspected_coordination, false) or
      Map.get(metadata, :new_account, false)
  end

  # Marker scanning functions

  defp scan_credential_markers(text) do
    downcased = String.downcase(text)

    @credential_fabrication_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :credential_fabrication})
  end

  defp scan_authority_markers(text) do
    downcased = String.downcase(text)

    @vague_authority_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :authority_impersonation})
  end

  defp scan_astroturfing_markers(text) do
    downcased = String.downcase(text)

    @astroturfing_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :astroturfing})
  end

  defp scan_endorsement_markers(text) do
    downcased = String.downcase(text)

    @manufactured_endorsement_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&{&1, :manufactured_endorsement})
  end

  # Confidence calculation

  defp calculate_confidence(pattern_type, depth) do
    base =
      case depth do
        :deep -> 0.85
        :standard -> 0.7
        :surface -> 0.5
      end

    pattern_modifier =
      case pattern_type do
        :vague_credentials -> 0.8
        :unverifiable_expertise -> 0.85
        :vague_authority_appeal -> 0.9
        :institutional_impersonation -> 0.95
        :misattribution -> 0.8
        :manufactured_grassroots -> 0.75
        :manufactured_endorsements -> 0.7
        :coordinated_amplification -> 0.8
        _ -> 0.7
      end

    base * pattern_modifier
  end

  # Evidence extraction functions

  defp extract_credential_evidence(text) do
    downcased = String.downcase(text)

    @credential_fabrication_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.6, location: :text})
  end

  defp extract_expertise_evidence(_text) do
    [%{indicator: "Unverifiable expertise claim", weight: 0.7, location: :text}]
  end

  defp extract_authority_evidence(text) do
    downcased = String.downcase(text)

    @vague_authority_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.7, location: :text})
  end

  defp extract_institutional_evidence(_text) do
    [%{indicator: "Unverifiable institutional claim", weight: 0.8, location: :text}]
  end

  defp extract_hijacking_evidence(_text) do
    [%{indicator: "Source misattribution pattern", weight: 0.7, location: :text}]
  end

  defp extract_astroturfing_evidence(text) do
    downcased = String.downcase(text)

    @astroturfing_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.65, location: :text})
  end

  defp extract_endorsement_evidence(text) do
    downcased = String.downcase(text)

    @manufactured_endorsement_markers
    |> Enum.filter(&String.contains?(downcased, &1))
    |> Enum.map(&%{indicator: &1, weight: 0.6, location: :text})
  end

  defp extract_sockpuppetry_evidence(_text, _metadata) do
    [%{indicator: "Coordinated behavior pattern", weight: 0.7, location: :metadata}]
  end

  defp extract_claimed_sources(_text), do: []
  defp extract_hijacked_sources(_text), do: []

  defp deduplicate_patterns(patterns) do
    patterns
    |> Enum.uniq_by(&{&1.type, &1.subtype})
  end

  defp calculate_composite_severity(patterns) do
    if length(patterns) >= 3 do
      Enum.map(patterns, fn p ->
        new_severity = boost_severity(p.severity)
        Map.put(p, :severity, new_severity)
      end)
    else
      patterns
    end
  end

  defp boost_severity(:low), do: :medium
  defp boost_severity(:medium), do: :high
  defp boost_severity(other), do: other

  # Source analysis functions

  defp analyze_credentials(text, claimed_credentials) do
    %{
      claimed: claimed_credentials,
      verifiable: filter_verifiable_credentials(claimed_credentials),
      vague_claims: count_vague_credential_claims(text),
      specificity_score: calculate_credential_specificity(text, claimed_credentials)
    }
  end

  defp filter_verifiable_credentials(credentials) do
    Enum.filter(credentials, fn cred ->
      is_map(cred) and
        (Map.has_key?(cred, :institution) or Map.has_key?(cred, :verification_url))
    end)
  end

  defp count_vague_credential_claims(text) do
    downcased = String.downcase(text)
    Enum.count(@credential_fabrication_markers, &String.contains?(downcased, &1))
  end

  defp calculate_credential_specificity(text, credentials) do
    base = if length(credentials) > 0, do: 0.3, else: 0.0
    has_dates = if text =~ ~r/\b\d{4}\b/, do: 0.2, else: 0.0
    has_institutions = if text =~ ~r/\b(University|Institute|College)\b/i, do: 0.3, else: 0.0
    has_degrees = if text =~ ~r/\b(PhD|MD|JD|MBA|MS|MA|BS|BA)\b/, do: 0.2, else: 0.0

    base + has_dates + has_institutions + has_degrees
  end

  defp analyze_authority_claims(text) do
    downcased = String.downcase(text)

    %{
      vague_appeals: Enum.count(@vague_authority_markers, &String.contains?(downcased, &1)),
      specific_citations: count_specific_citations(text),
      authority_score: calculate_authority_score(text)
    }
  end

  defp count_specific_citations(text) do
    # Count patterns like "Dr. Smith", "Prof. Jones", or journal citations
    specific_patterns = [
      ~r/\bDr\.\s+[A-Z][a-z]+/,
      ~r/\bProf\.\s+[A-Z][a-z]+/,
      ~r/\bJournal of\b/i,
      ~r/\bdoi:\s*\S+/i,
      ~r/\(\d{4}\)/
    ]

    Enum.sum(Enum.map(specific_patterns, fn pattern ->
      Regex.scan(pattern, text) |> length()
    end))
  end

  defp calculate_authority_score(text) do
    specific = count_specific_citations(text) * 0.2
    vague = count_vague_authority_claims(text) * -0.15

    max(0.0, min(1.0, 0.5 + specific + vague))
  end

  defp count_vague_authority_claims(text) do
    downcased = String.downcase(text)
    Enum.count(@vague_authority_markers, &String.contains?(downcased, &1))
  end

  defp identify_verification_gaps(source, _context) do
    gaps = []

    gaps =
      if not Map.has_key?(source, :date) do
        ["Missing publication date" | gaps]
      else
        gaps
      end

    gaps =
      if not Map.has_key?(source, :author) do
        ["Missing author attribution" | gaps]
      else
        gaps
      end

    gaps =
      if not Map.has_key?(source, :url) and not Map.has_key?(source, :doi) do
        ["Missing source URL or DOI" | gaps]
      else
        gaps
      end

    Enum.reverse(gaps)
  end

  defp calculate_trust_score(source, _context) do
    # Base score starts at 0.5
    score = 0.5

    # Positive indicators
    score = if Map.has_key?(source, :verified), do: score + 0.2, else: score
    score = if Map.has_key?(source, :doi), do: score + 0.15, else: score
    score = if Map.has_key?(source, :peer_reviewed), do: score + 0.1, else: score

    # Negative indicators from quick analysis
    text = extract_text(source)
    vague_claims = count_vague_authority_claims(text)
    score = score - vague_claims * 0.1

    max(0.0, min(1.0, score))
  end

  defp suggest_verification_steps(source) do
    steps = []
    text = extract_text(source)

    steps =
      if has_vague_authority_appeal?(text) do
        ["Identify and verify the specific experts or studies mentioned" | steps]
      else
        steps
      end

    steps =
      if not Map.has_key?(source, :verified) do
        ["Cross-reference with multiple independent sources" | steps]
      else
        steps
      end

    steps =
      if text =~ ~r/\b(study|research|data)\b/i do
        ["Locate and review the original research or data" | steps]
      else
        steps
      end

    if Enum.empty?(steps) do
      ["Verify source credentials through independent channels"]
    else
      Enum.reverse(steps)
    end
  end

  defp detect_poisoning_indicators(text) do
    downcased = String.downcase(text)

    indicators =
      @vague_authority_markers
      |> Enum.filter(&String.contains?(downcased, &1))
      |> Enum.map(&{:vague_authority, &1})

    indicators ++
      (@astroturfing_markers
       |> Enum.filter(&String.contains?(downcased, &1))
       |> Enum.map(&{:astroturfing, &1}))
  end

  defp generate_countermeasures(text) do
    measures = []

    measures =
      if has_vague_authority_appeal?(text) do
        ["Verify authority claims through independent sources" | measures]
      else
        measures
      end

    measures =
      if has_astroturfing_indicators?(text) do
        ["Check for evidence of organic grassroots activity" | measures]
      else
        measures
      end

    measures =
      if has_manufactured_endorsements?(text) do
        ["Seek unbiased third-party reviews" | measures]
      else
        measures
      end

    if Enum.empty?(measures) do
      ["Apply standard source verification protocols"]
    else
      Enum.reverse(measures)
    end
  end

  # Trust chain analysis functions

  defp calculate_chain_trust(assessments) do
    if Enum.empty?(assessments) do
      0.0
    else
      scores = Enum.map(assessments, & &1.trust_score)
      Enum.sum(scores) / length(scores)
    end
  end

  defp identify_weak_links(assessments) do
    assessments
    |> Enum.filter(&(&1.trust_score < 0.4))
    |> Enum.map(& &1.source)
  end

  defp assess_contamination_risk(assessments) do
    weak_count = length(identify_weak_links(assessments))
    total = length(assessments)

    if total == 0 do
      0.0
    else
      weak_count / total
    end
  end

  defp calculate_chain_integrity(assessments, _depth) do
    if Enum.empty?(assessments) do
      1.0
    else
      trust = calculate_chain_trust(assessments)
      contamination = assess_contamination_risk(assessments)

      trust * (1 - contamination)
    end
  end

  defp generate_chain_recommendations(assessments) do
    weak_links = identify_weak_links(assessments)

    recommendations = []

    recommendations =
      if length(weak_links) > 0 do
        ["Strengthen verification for #{length(weak_links)} weak source(s)" | recommendations]
      else
        recommendations
      end

    recommendations =
      if assess_contamination_risk(assessments) > 0.3 do
        ["Reduce reliance on unverified sources" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Trust chain integrity is acceptable"]
    else
      Enum.reverse(recommendations)
    end
  end
end
