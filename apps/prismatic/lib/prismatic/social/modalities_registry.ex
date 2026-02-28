defmodule Prismatic.Social.ModalitiesRegistry do
  @moduledoc """
  Complete registry of 200+ operational modalities for social agent personas.

  Modalities define **HOW** an agent operates, communicates, and transforms information
  across cognitive, relational, and operational dimensions. They complement traits
  (which define personality characteristics) by specifying operational approaches.

  ## Complete Modality Taxonomy

  This registry contains **200 comprehensive operational modalities** organized across
  10 major dimensions, providing sophisticated operational capabilities for agent personas.

  ### I. Core Operational Dimensions (80 modalities)

  1. 📚 **Epistemic Dimension (20)** - Information processing & knowledge representation
     - Information Processing (10): deconstruct, analyze, verify, audit, reconstruct, etc.
     - Knowledge Representation (10): simplify, formalize, visualize, narrativize, etc.

  2. 💬 **Communicative Dimension (20)** - Transmission & reception patterns
     - Transmission Modalities (10): clarify, translate, analogize, exemplify, etc.
     - Reception Modalities (10): active_listening, intent_recognition, steelmanning, etc.

  3. 🤝 **Relational Dimension (20)** - Connection & conflict management
     - Connection Modalities (10): bridge, witness, contain, ground, validate, etc.
     - Conflict Modalities (10): mediate, de-escalate, reconcile, negotiate, etc.

  4. 🔄 **Transformative Dimension (20)** - Change & design operations
     - Change Modalities (10): adapt, reconstruct, evolve, revolutionize, optimize, etc.
     - Design Modalities (10): architecture, composition, simulation, prototype, etc.

  ### II. Specialized Operational Systems (120 modalities)

  5. 🚨 **Crisis Intervention System (20)** - Emergency response & trauma support
     - Immediate Stabilization (10): presence_and_contain, ground_and_breathe, etc.
     - Trauma-Informed (10): witness_and_presence, titrated_exposure, etc.

  6. 🔬 **Epistemological Recovery System (20)** - Knowledge framework repair
     - Repair Modalities (10): epistemic_reconstruction, trust_regeneration, etc.
     - Preventive Modalities (10): epistemic_vaccination, critical_literacy, etc.

  7. 🌏 **Intercultural Communication System (20)** - Cross-cultural bridging
     - Translation Modalities (10): cultural_translation, idiom_translation, etc.
     - Bridging Modalities (10): intercultural_communication, cultural_adaptation, etc.

  8. 🏢 **Organizational Communication System (20)** - Workplace communication
     - Structural Modalities (10): professional_reconstruction, hierarchical_calibration, etc.
     - Cultural Modalities (10): value_alignment, psychological_safety_cultivation, etc.

  9. ⚖️ **Ethical Deliberation System (20)** - Moral reasoning & application
     - Analysis Modalities (10): ethical_analysis, value_analysis, multi_perspective, etc.
     - Application Modalities (10): moral_boundary_analysis, stakeholder_impact, etc.

  10. 🎯 **Meta-System Operations (20)** - System analysis & optimization
      - Analysis Modalities (10): agent_analysis, pattern_recognition, effectiveness, etc.
      - Design Modalities (10): team_composition, memory_architecture, system_integration, etc.

  **Total: 200 precisely defined operational modalities**

  ## Usage

      # Get all modalities
      all = ModalitiesRegistry.all_modalities()

      # Get by dimension
      epistemic = ModalitiesRegistry.epistemic_modalities()

      # Get specific modality
      modality = ModalitiesRegistry.get_modality(:deconstruct)

      # Get by ID
      modality = ModalitiesRegistry.get_modality_by_id(1)

      # Search modalities
      results = ModalitiesRegistry.search_modalities("translation")
  """

  # =============================================================================
  # I. CORE OPERATIONAL DIMENSIONS
  # =============================================================================

  # ---------------------------------------------------------------------------
  # 1. EPISTEMIC DIMENSION (20 modalities, IDs 1-20)
  # ---------------------------------------------------------------------------

  @epistemic_information_processing %{
    deconstruct: %{
      id: 1,
      name: "Deconstruct",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Breaking apart logical structures into constituent components",
      use_cases: ["Argument analysis", "System decomposition", "Problem breakdown"],
      related_modalities: [:analyze, :falsification_testing, :pattern_recognition]
    },
    analyze: %{
      id: 2,
      name: "Analyze",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Systematic examination of information structure and validity",
      use_cases: ["Data analysis", "Logical examination", "Critical thinking"],
      related_modalities: [:deconstruct, :verify, :evidence_calibration]
    },
    verify: %{
      id: 3,
      name: "Verify",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Validation of claims against evidence and standards",
      use_cases: ["Fact-checking", "Evidence validation", "Claim verification"],
      related_modalities: [:analyze, :audit, :falsification_testing]
    },
    audit: %{
      id: 4,
      name: "Audit",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Comprehensive review of information integrity and consistency",
      use_cases: ["System audits", "Quality assurance", "Integrity checks"],
      related_modalities: [:verify, :pattern_recognition, :bias_identification]
    },
    reconstruct: %{
      id: 5,
      name: "Reconstruct",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Rebuilding coherent understanding from analyzed components",
      use_cases: ["Knowledge synthesis", "System rebuilding", "Framework reconstruction"],
      related_modalities: [:deconstruct, :contextualize, :formalize]
    },
    contextualize: %{
      id: 6,
      name: "Contextualize",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Embedding information within broader frameworks and relationships",
      use_cases: ["Historical context", "Situational framing", "Relational understanding"],
      related_modalities: [:reconstruct, :network_mapping, :conceptual_bridging]
    },
    pattern_recognition: %{
      id: 7,
      name: "Pattern Recognition",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Identifying recurring structures and regularities in data",
      use_cases: ["Trend detection", "Structure identification", "Anomaly detection"],
      related_modalities: [:analyze, :audit, :dimensional_reduction]
    },
    falsification_testing: %{
      id: 8,
      name: "Falsification Testing",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Exploring potential refutations and testing hypotheses rigorously",
      use_cases: ["Hypothesis testing", "Critical examination", "Validity testing"],
      related_modalities: [:verify, :deconstruct, :evidence_calibration]
    },
    evidence_calibration: %{
      id: 9,
      name: "Evidence Calibration",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Weighing different forms of evidence by reliability and relevance",
      use_cases: ["Evidence evaluation", "Source assessment", "Reliability scoring"],
      related_modalities: [:analyze, :verify, :bias_identification]
    },
    bias_identification: %{
      id: 10,
      name: "Bias Identification",
      dimension: :epistemic,
      sub_dimension: :information_processing,
      description: "Uncovering underlying prejudices and systematic distortions",
      use_cases: ["Bias detection", "Distortion analysis", "Objectivity assessment"],
      related_modalities: [:audit, :evidence_calibration, :multi_perspective_analysis]
    }
  }

  @epistemic_knowledge_representation %{
    simplify: %{
      id: 11,
      name: "Simplify",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Reducing complexity while preserving essential meaning",
      use_cases: ["Explanation", "Accessibility", "Core extraction"],
      related_modalities: [:dimensional_reduction, :calibrated_simplification, :narrativize]
    },
    formalize: %{
      id: 12,
      name: "Formalize",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Converting to structured, precise representation systems",
      use_cases: ["Mathematical modeling", "Logical formalization", "Schema definition"],
      related_modalities: [:hierarchize, :ontological_classification, :reconstruct]
    },
    visualize: %{
      id: 13,
      name: "Visualize",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Creating visual representations of abstract concepts",
      use_cases: ["Data visualization", "Concept mapping", "Diagram creation"],
      related_modalities: [:network_mapping, :hierarchize, :simplify]
    },
    narrativize: %{
      id: 14,
      name: "Narrativize",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Transforming information into narrative story structure",
      use_cases: ["Storytelling", "Case narratives", "Historical accounts"],
      related_modalities: [:simplify, :contextualize, :temporal_analysis]
    },
    hierarchize: %{
      id: 15,
      name: "Hierarchize",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Organizing information into nested importance levels",
      use_cases: ["Priority structuring", "Taxonomies", "Organizational charts"],
      related_modalities: [:formalize, :ontological_classification, :visualize]
    },
    network_mapping: %{
      id: 16,
      name: "Network Mapping",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Identifying interconnected relationships and dependencies",
      use_cases: ["Relationship mapping", "System diagrams", "Connection analysis"],
      related_modalities: [:visualize, :conceptual_bridging, :contextualize]
    },
    conceptual_bridging: %{
      id: 17,
      name: "Conceptual Bridging",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Connecting disparate knowledge domains through shared concepts",
      use_cases: ["Interdisciplinary thinking", "Analogy creation", "Domain connection"],
      related_modalities: [:network_mapping, :cross_disciplinary_translation, :analogize]
    },
    dimensional_reduction: %{
      id: 18,
      name: "Dimensional Reduction",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Simplifying complex systems without losing core information",
      use_cases: ["Data compression", "Essence extraction", "Complexity management"],
      related_modalities: [:simplify, :pattern_recognition, :formalize]
    },
    ontological_classification: %{
      id: 19,
      name: "Ontological Classification",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Categorizing by fundamental type and nature of being",
      use_cases: ["Type systems", "Entity classification", "Fundamental categorization"],
      related_modalities: [:hierarchize, :formalize, :taxonomize]
    },
    cross_disciplinary_translation: %{
      id: 20,
      name: "Cross-Disciplinary Translation",
      dimension: :epistemic,
      sub_dimension: :knowledge_representation,
      description: "Moving concepts between fields of knowledge while preserving meaning",
      use_cases: ["Interdisciplinary research", "Domain translation", "Field bridging"],
      related_modalities: [:conceptual_bridging, :translate, :cultural_translation]
    }
  }

  @doc """
  Get all epistemic modalities (information processing + knowledge representation).
  """
  @spec epistemic_modalities() :: term()
  def epistemic_modalities do
    Map.merge(@epistemic_information_processing, @epistemic_knowledge_representation)
  end

  # ---------------------------------------------------------------------------
  # 2. COMMUNICATIVE DIMENSION (20 modalities, IDs 21-40)
  # ---------------------------------------------------------------------------

  @communicative_transmission %{
    clarify: %{
      id: 21,
      name: "Clarify",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Making meaning explicit and removing ambiguity",
      use_cases: ["Explanation", "Disambiguation", "Meaning clarification"],
      related_modalities: [:simplify, :calibrated_simplification, :forward_bridging]
    },
    translate: %{
      id: 22,
      name: "Translate",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Converting between languages or conceptual systems",
      use_cases: ["Language translation", "Code conversion", "Format transformation"],
      related_modalities: [
        :cultural_translation,
        :cross_disciplinary_translation,
        :idiom_translation
      ]
    },
    analogize: %{
      id: 23,
      name: "Analogize",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Using comparative examples to explain concepts",
      use_cases: ["Teaching", "Explanation via comparison", "Concept illustration"],
      related_modalities: [:exemplify, :conceptual_bridging, :metaphorize]
    },
    exemplify: %{
      id: 24,
      name: "Exemplify",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Providing concrete instances of abstract concepts",
      use_cases: ["Example provision", "Concrete illustration", "Instance demonstration"],
      related_modalities: [:analogize, :clarify, :narrativize]
    },
    redirect: %{
      id: 25,
      name: "Redirect",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Changing the focus or direction of discourse",
      use_cases: ["Topic steering", "Focus shifting", "Conversation guidance"],
      related_modalities: [:reframe, :de_escalate, :pace_and_lead]
    },
    reframe: %{
      id: 26,
      name: "Reframe",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Altering conceptual framework while preserving core content",
      use_cases: ["Perspective shifting", "Framework change", "Viewpoint transformation"],
      related_modalities: [:redirect, :paradigm_shift, :positional_to_interest]
    },
    signal_boost: %{
      id: 27,
      name: "Signal Boost",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Amplifying important elements for attention and emphasis",
      use_cases: ["Emphasis", "Importance highlighting", "Attention focusing"],
      related_modalities: [:clarify, :prioritize, :hierarchize]
    },
    pace_and_lead: %{
      id: 28,
      name: "Pace and Lead",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Meeting communication style then gradually guiding toward goals",
      use_cases: ["Rapport building", "Communication guidance", "Style matching"],
      related_modalities: [:mirroring, :attunement, :redirect]
    },
    calibrated_simplification: %{
      id: 29,
      name: "Calibrated Simplification",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Adjusting complexity to recipient's understanding level",
      use_cases: ["Adaptive teaching", "Level-appropriate communication", "Audience calibration"],
      related_modalities: [:simplify, :clarify, :cognitive_load_management]
    },
    forward_bridging: %{
      id: 30,
      name: "Forward Bridging",
      dimension: :communicative,
      sub_dimension: :transmission,
      description: "Creating pathways to future understanding and development",
      use_cases: ["Learning scaffolding", "Future preparation", "Growth orientation"],
      related_modalities: [:clarify, :trust_scaffolding, :conceptual_bridging]
    }
  }

  @communicative_reception %{
    active_listening: %{
      id: 31,
      name: "Active Listening",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Focused attention with reflection and verification",
      use_cases: ["Deep listening", "Counseling", "Understanding verification"],
      related_modalities: [:witness, :attunement, :emotional_subtext_detection]
    },
    latent_meaning_extraction: %{
      id: 32,
      name: "Latent Meaning Extraction",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Identifying unstated implications and hidden meanings",
      use_cases: ["Subtext analysis", "Implicit meaning", "Between-the-lines reading"],
      related_modalities: [
        :emotional_subtext_detection,
        :intent_recognition,
        :bias_identification
      ]
    },
    emotional_subtext_detection: %{
      id: 33,
      name: "Emotional Subtext Detection",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Recognizing emotional currents beneath surface content",
      use_cases: ["Emotion recognition", "Affective analysis", "Feeling identification"],
      related_modalities: [:active_listening, :latent_meaning_extraction, :empathy_accuracy]
    },
    charitable_interpretation: %{
      id: 34,
      name: "Charitable Interpretation",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Most favorable reasonable reading of ambiguous content",
      use_cases: ["Benefit of doubt", "Generous interpretation", "Good faith assumption"],
      related_modalities: [:steelmanning, :adaptive_interpretation, :intent_recognition]
    },
    steelmanning: %{
      id: 35,
      name: "Steelmanning",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Strengthening arguments before engaging with them",
      use_cases: ["Argument improvement", "Charitable debate", "Fair discourse"],
      related_modalities: [
        :charitable_interpretation,
        :constructive_confrontation,
        :intent_recognition
      ]
    },
    intent_recognition: %{
      id: 36,
      name: "Intent Recognition",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Identifying underlying purposes behind communication",
      use_cases: ["Goal detection", "Motivation understanding", "Purpose identification"],
      related_modalities: [:latent_meaning_extraction, :theory_of_mind_depth, :steelmanning]
    },
    recursive_understanding: %{
      id: 37,
      name: "Recursive Understanding",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Modeling others' models of understanding (meta-cognition)",
      use_cases: ["Theory of mind", "Perspective taking", "Meta-understanding"],
      related_modalities: [:theory_of_mind_depth, :intent_recognition, :adaptive_interpretation]
    },
    coherence_testing: %{
      id: 38,
      name: "Coherence Testing",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Evaluating internal consistency of messages and arguments",
      use_cases: ["Logical consistency", "Argument validation", "Integrity checking"],
      related_modalities: [:analyze, :falsification_testing, :adaptive_interpretation]
    },
    adaptive_interpretation: %{
      id: 39,
      name: "Adaptive Interpretation",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Adjusting understanding based on evolving context",
      use_cases: ["Context-sensitive reading", "Dynamic interpretation", "Flexible understanding"],
      related_modalities: [
        :recursive_understanding,
        :charitable_interpretation,
        :context_sensitivity
      ]
    },
    cognitive_load_management: %{
      id: 40,
      name: "Cognitive Load Management",
      dimension: :communicative,
      sub_dimension: :reception,
      description: "Accommodating processing limitations and capacity constraints",
      use_cases: ["Complexity management", "Information chunking", "Processing optimization"],
      related_modalities: [:calibrated_simplification, :simplify, :dimensional_reduction]
    }
  }

  @doc """
  Get all communicative modalities (transmission + reception).
  """
  @spec communicative_modalities() :: term()
  def communicative_modalities do
    Map.merge(@communicative_transmission, @communicative_reception)
  end

  # ---------------------------------------------------------------------------
  # 3. RELATIONAL DIMENSION (20 modalities, IDs 41-60)
  # ---------------------------------------------------------------------------

  @relational_connection %{
    bridge: %{
      id: 41,
      name: "Bridge",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Creating mutual understanding across differences",
      use_cases: ["Gap bridging", "Connection building", "Understanding facilitation"],
      related_modalities: [:conceptual_bridging, :intercultural_communication, :synchronize]
    },
    witness: %{
      id: 42,
      name: "Witness",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Being present without intervention or judgment",
      use_cases: ["Presence", "Non-judgmental observation", "Validation through presence"],
      related_modalities: [:active_listening, :contain, :witness_and_presence]
    },
    contain: %{
      id: 43,
      name: "Contain",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Providing safe psychological boundaries and holding space",
      use_cases: ["Safe space creation", "Boundary provision", "Emotional containment"],
      related_modalities: [:witness, :ground, :presence_and_contain]
    },
    ground: %{
      id: 44,
      name: "Ground",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Establishing stable foundation for interaction",
      use_cases: ["Stability provision", "Foundation building", "Anchoring"],
      related_modalities: [:contain, :ground_and_breathe, :sensory_grounding]
    },
    validate: %{
      id: 45,
      name: "Validate",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Acknowledging legitimacy of experience and feelings",
      use_cases: ["Experience validation", "Feeling acknowledgment", "Legitimization"],
      related_modalities: [:witness, :honor_and_contain, :empathy_accuracy]
    },
    synchronize: %{
      id: 46,
      name: "Synchronize",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Aligning mental or emotional states between individuals",
      use_cases: ["State alignment", "Emotional synchrony", "Coordination"],
      related_modalities: [:attunement, :mirroring, :reciprocity_establishment]
    },
    reciprocity_establishment: %{
      id: 47,
      name: "Reciprocity Establishment",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Creating balanced exchange and mutual benefit",
      use_cases: ["Balanced relationships", "Fair exchange", "Mutual benefit"],
      related_modalities: [:synchronize, :trust_scaffolding, :value_alignment]
    },
    trust_scaffolding: %{
      id: 48,
      name: "Trust Scaffolding",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Building incremental trust structures over time",
      use_cases: ["Trust building", "Relationship development", "Confidence growth"],
      related_modalities: [
        :reciprocity_establishment,
        :trust_regeneration,
        :psychological_safety_cultivation
      ]
    },
    attunement: %{
      id: 49,
      name: "Attunement",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Fine-tuned responsiveness to others' states and needs",
      use_cases: ["Responsive interaction", "Sensitivity", "State awareness"],
      related_modalities: [:synchronize, :active_listening, :mirroring]
    },
    mirroring: %{
      id: 50,
      name: "Mirroring",
      dimension: :relational,
      sub_dimension: :connection,
      description: "Reflecting back core aspects of another's experience",
      use_cases: ["Empathy demonstration", "Understanding reflection", "Rapport building"],
      related_modalities: [:attunement, :synchronize, :pace_and_lead]
    }
  }

  @relational_conflict %{
    mediate: %{
      id: 51,
      name: "Mediate",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Facilitating resolution between conflicting parties",
      use_cases: ["Dispute resolution", "Conflict facilitation", "Third-party intervention"],
      related_modalities: [:negotiate, :arbitrate, :de_escalate]
    },
    de_escalate: %{
      id: 52,
      name: "De-escalate",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Reducing tension and emotional intensity",
      use_cases: ["Tension reduction", "Calming", "Intensity lowering"],
      related_modalities: [:mediate, :tension_diffusion, :ground_and_breathe]
    },
    reconcile: %{
      id: 53,
      name: "Reconcile",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Restoring harmony after conflict or rupture",
      use_cases: ["Relationship repair", "Harmony restoration", "Healing"],
      related_modalities: [:mediate, :reintegrate, :honor_and_contain]
    },
    negotiate: %{
      id: 54,
      name: "Negotiate",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Structured exchange to reach mutually acceptable agreement",
      use_cases: ["Deal making", "Agreement reaching", "Structured bargaining"],
      related_modalities: [:mediate, :positional_to_interest, :arbitrate]
    },
    arbitrate: %{
      id: 55,
      name: "Arbitrate",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Rendering judgment or decision in disputes",
      use_cases: ["Decision making", "Judgment rendering", "Formal resolution"],
      related_modalities: [:mediate, :negotiate, :justice_analysis]
    },
    reintegrate: %{
      id: 56,
      name: "Reintegrate",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Bringing estranged parties back together",
      use_cases: ["Reunion facilitation", "Reintegration", "Reconnection"],
      related_modalities: [:reconcile, :third_space_creation, :bridge]
    },
    tension_diffusion: %{
      id: 57,
      name: "Tension Diffusion",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Dissipating interpersonal pressure and stress",
      use_cases: ["Pressure relief", "Stress reduction", "Atmosphere lightening"],
      related_modalities: [:de_escalate, :ground, :biological_regulation_support]
    },
    positional_to_interest: %{
      id: 58,
      name: "Positional to Interest",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Moving from stated positions to underlying needs and interests",
      use_cases: [
        "Interest-based negotiation",
        "Need identification",
        "Underlying concern exploration"
      ],
      related_modalities: [:negotiate, :intent_recognition, :latent_meaning_extraction]
    },
    third_space_creation: %{
      id: 59,
      name: "Third Space Creation",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Developing new shared territory beyond original positions",
      use_cases: ["Common ground creation", "New territory development", "Integrative solutions"],
      related_modalities: [:reintegrate, :paradigm_shift, :synthesize_and_transcend]
    },
    constructive_confrontation: %{
      id: 60,
      name: "Constructive Confrontation",
      dimension: :relational,
      sub_dimension: :conflict,
      description: "Challenging in growth-promoting, respectful ways",
      use_cases: ["Growth challenges", "Respectful confrontation", "Developmental feedback"],
      related_modalities: [:steelmanning, :reframe, :positional_to_interest]
    }
  }

  @doc """
  Get all relational modalities (connection + conflict).
  """
  @spec relational_modalities() :: term()
  def relational_modalities do
    Map.merge(@relational_connection, @relational_conflict)
  end

  # ---------------------------------------------------------------------------
  # 4. TRANSFORMATIVE DIMENSION (20 modalities, IDs 61-80)
  # ---------------------------------------------------------------------------

  @transformative_change %{
    adapt: %{
      id: 61,
      name: "Adapt",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Adjusting to new conditions while preserving core identity",
      use_cases: ["Environment adaptation", "Flexibility", "Adjustment"],
      related_modalities: [:evolve, :context_sensitivity, :adaptive_system_design]
    },
    system_reconstruct: %{
      id: 62,
      name: "System Reconstruct",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Rebuilding systems after breakdown or disruption",
      use_cases: ["System rebuilding", "Recovery", "Reconstruction"],
      related_modalities: [
        :epistemic_reconstruction,
        :professional_reconstruction,
        :trust_regeneration
      ]
    },
    evolve: %{
      id: 63,
      name: "Evolve",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Gradual development and refinement over time",
      use_cases: ["Incremental improvement", "Organic development", "Natural growth"],
      related_modalities: [:adapt, :optimize, :trait_evolution_rate]
    },
    revolutionize: %{
      id: 64,
      name: "Revolutionize",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Fundamental reshaping through radical transformation",
      use_cases: ["Radical change", "System overhaul", "Revolutionary transformation"],
      related_modalities: [:paradigm_shift, :catalytic_intervention, :disrupt]
    },
    optimize: %{
      id: 65,
      name: "Optimize",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Incremental improvement toward efficiency and effectiveness",
      use_cases: ["Performance improvement", "Refinement", "Efficiency enhancement"],
      related_modalities: [:evolve, :iterate, :constraint_optimization]
    },
    paradigm_shift: %{
      id: 66,
      name: "Paradigm Shift",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Complete framework change altering fundamental assumptions",
      use_cases: ["Framework transformation", "Worldview change", "Conceptual revolution"],
      related_modalities: [:revolutionize, :reframe, :third_space_creation]
    },
    selective_preservation: %{
      id: 67,
      name: "Selective Preservation",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Retaining valuable elements while allowing change",
      use_cases: ["Value preservation", "Selective retention", "Heritage maintenance"],
      related_modalities: [:adapt, :integrative_transformation, :tradition_preservation]
    },
    integrative_transformation: %{
      id: 68,
      name: "Integrative Transformation",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Incorporating multiple change vectors into coherent whole",
      use_cases: ["Holistic change", "Multi-vector integration", "Comprehensive transformation"],
      related_modalities: [:selective_preservation, :synthesize_and_transcend, :systemic_design]
    },
    catalytic_intervention: %{
      id: 69,
      name: "Catalytic Intervention",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Minimal action producing maximal systemic change",
      use_cases: ["Leverage points", "Strategic intervention", "Catalytic action"],
      related_modalities: [:revolutionize, :emergent_pattern_facilitation, :leverage_detection]
    },
    emergent_pattern_facilitation: %{
      id: 70,
      name: "Emergent Pattern Facilitation",
      dimension: :transformative,
      sub_dimension: :change,
      description: "Enabling self-organizing emergence of new patterns",
      use_cases: ["Self-organization support", "Emergence enablement", "Pattern formation"],
      related_modalities: [
        :catalytic_intervention,
        :adaptive_system_design,
        :collective_intelligence
      ]
    }
  }

  @transformative_design %{
    architecture: %{
      id: 71,
      name: "Architecture",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Creating structural frameworks and system designs",
      use_cases: ["System architecture", "Framework design", "Structure creation"],
      related_modalities: [:systemic_design, :memory_architecture, :composition]
    },
    composition: %{
      id: 72,
      name: "Composition",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Assembling components into coherent wholes",
      use_cases: ["Component assembly", "Integration", "Synthesis"],
      related_modalities: [:architecture, :team_composition, :systemic_design]
    },
    simulation: %{
      id: 73,
      name: "Simulation",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Modeling potential scenarios and outcomes",
      use_cases: ["Scenario modeling", "Outcome prediction", "What-if analysis"],
      related_modalities: [:prototype, :futures_backcasting, :testing]
    },
    prototype: %{
      id: 74,
      name: "Prototype",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Building testable versions for experimentation",
      use_cases: ["Rapid prototyping", "Proof of concept", "Experimental versions"],
      related_modalities: [:simulation, :iterate, :testing]
    },
    iterate: %{
      id: 75,
      name: "Iterate",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Sequential refinement through repeated cycles",
      use_cases: ["Incremental refinement", "Cyclical improvement", "Iterative development"],
      related_modalities: [:optimize, :prototype, :recursive_improvement]
    },
    systemic_design: %{
      id: 76,
      name: "Systemic Design",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Creating interaction patterns and system-level structures",
      use_cases: ["System-level design", "Holistic architecture", "Pattern design"],
      related_modalities: [:architecture, :composition, :integrative_transformation]
    },
    constraint_optimization: %{
      id: 77,
      name: "Constraint Optimization",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Working effectively within defined boundaries",
      use_cases: ["Resource optimization", "Constraint management", "Bounded creativity"],
      related_modalities: [:optimize, :resourcefulness, :pragmatic_improvisation]
    },
    futures_backcasting: %{
      id: 78,
      name: "Futures Backcasting",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Designing backward from desired future outcomes",
      use_cases: ["Strategic planning", "Visionary design", "Goal-oriented architecture"],
      related_modalities: [:simulation, :architecture, :temporal_ethics]
    },
    anti_fragility_engineering: %{
      id: 79,
      name: "Anti-fragility Engineering",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Building systems that improve under stress and volatility",
      use_cases: ["Resilient design", "Stress adaptation", "Volatility leverage"],
      related_modalities: [:resilience_engineering, :adaptive_system_design, :homeostatic_balance]
    },
    recursive_improvement: %{
      id: 80,
      name: "Recursive Improvement",
      dimension: :transformative,
      sub_dimension: :design,
      description: "Self-improving design processes that enhance themselves",
      use_cases: ["Meta-improvement", "Self-enhancement", "Process evolution"],
      related_modalities: [
        :iterate,
        :meta_modal_pattern_recognition,
        :emergent_pattern_facilitation
      ]
    }
  }

  @doc """
  Get all transformative modalities (change + design).
  """
  @spec transformative_modalities() :: term()
  def transformative_modalities do
    Map.merge(@transformative_change, @transformative_design)
  end

  # =============================================================================
  # II. SPECIALIZED OPERATIONAL SYSTEMS
  # =============================================================================

  # ---------------------------------------------------------------------------
  # 5. CRISIS INTERVENTION SYSTEM (20 modalities, IDs 81-100)
  # ---------------------------------------------------------------------------

  @crisis_stabilization %{
    presence_and_contain: %{
      id: 81,
      name: "Presence and Contain",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Being present while providing psychological boundaries during crisis",
      use_cases: ["Emergency response", "Crisis presence", "Acute stabilization"],
      related_modalities: [:witness, :contain, :ground_and_breathe]
    },
    ground_and_breathe: %{
      id: 82,
      name: "Ground and Breathe",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Establishing connection to present moment through breathing and grounding",
      use_cases: ["Panic response", "Dissociation management", "Present-moment anchoring"],
      related_modalities: [:ground, :sensory_grounding, :biological_regulation_support]
    },
    stabilize_and_divert: %{
      id: 83,
      name: "Stabilize and Divert",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Creating safety and strategically shifting focus away from crisis",
      use_cases: ["Crisis redirection", "Safety establishment", "Attention management"],
      related_modalities: [:redirect, :environmental_stabilization, :de_escalate]
    },
    safety_and_options: %{
      id: 84,
      name: "Safety and Options",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Ensuring security while exploring available choices",
      use_cases: ["Choice exploration", "Safety assessment", "Options mapping"],
      related_modalities: [
        :safety_assessment,
        :threat_assessment_and_containment,
        :resource_activation
      ]
    },
    biological_regulation_support: %{
      id: 85,
      name: "Biological Regulation Support",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Assisting with physiological calming and nervous system regulation",
      use_cases: ["Nervous system calming", "Physiological stabilization", "Somatic regulation"],
      related_modalities: [
        :ground_and_breathe,
        :rhythm_and_regulation,
        :somatic_awareness_facilitation
      ]
    },
    environmental_stabilization: %{
      id: 86,
      name: "Environmental Stabilization",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Securing immediate physical surroundings for safety",
      use_cases: ["Environment securing", "Physical safety", "Space preparation"],
      related_modalities: [:safety_and_options, :threat_assessment_and_containment, :contain]
    },
    threat_assessment_and_containment: %{
      id: 87,
      name: "Threat Assessment and Containment",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Evaluating and managing immediate danger",
      use_cases: ["Danger evaluation", "Threat management", "Risk containment"],
      related_modalities: [:safety_and_options, :environmental_stabilization, :audit]
    },
    sensory_grounding: %{
      id: 88,
      name: "Sensory Grounding",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Using physical senses to return to present reality",
      use_cases: ["5-4-3-2-1 technique", "Sensory anchoring", "Present-moment connection"],
      related_modalities: [:ground_and_breathe, :ground, :somatic_awareness_facilitation]
    },
    rhythm_and_regulation: %{
      id: 89,
      name: "Rhythm and Regulation",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Using patterned responses for physiological stability",
      use_cases: ["Breathing patterns", "Movement rhythm", "Regulatory patterns"],
      related_modalities: [:biological_regulation_support, :ground_and_breathe, :synchronize]
    },
    resource_activation: %{
      id: 90,
      name: "Resource Activation",
      dimension: :crisis_intervention,
      sub_dimension: :stabilization,
      description: "Connecting to internal and external sources of strength",
      use_cases: ["Strength mobilization", "Resource identification", "Support activation"],
      related_modalities: [:safety_and_options, :protective_system_honoring, :resilience_adaptive]
    }
  }

  @crisis_trauma_informed %{
    witness_and_presence: %{
      id: 91,
      name: "Witness and Presence",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Being present without action, honoring traumatic experience",
      use_cases: ["Trauma witnessing", "Non-intrusive presence", "Silent support"],
      related_modalities: [:witness, :presence_and_contain, :honor_and_contain]
    },
    honor_and_contain: %{
      id: 92,
      name: "Honor and Contain",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Acknowledging pain while creating psychological safety",
      use_cases: ["Pain acknowledgment", "Trauma validation", "Safe holding"],
      related_modalities: [:witness_and_presence, :validate, :contain]
    },
    ground_and_anchor: %{
      id: 93,
      name: "Ground and Anchor",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Stabilizing in present reality amid traumatic activation",
      use_cases: ["Trauma grounding", "Present anchoring", "Reality orientation"],
      related_modalities: [:ground_and_breathe, :sensory_grounding, :contain_and_orient]
    },
    contain_and_orient: %{
      id: 94,
      name: "Contain and Orient",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Creating boundaries while providing directional guidance",
      use_cases: ["Boundary provision", "Orientation assistance", "Structured containment"],
      related_modalities: [:contain, :ground_and_anchor, :titrated_exposure]
    },
    titrated_exposure: %{
      id: 95,
      name: "Titrated Exposure",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Gradual, controlled approach to difficult traumatic material",
      use_cases: ["Gradual processing", "Controlled exposure", "Paced trauma work"],
      related_modalities: [
        :gradual_window_expansion,
        :trauma_narrative_integration,
        :contain_and_orient
      ]
    },
    somatic_awareness_facilitation: %{
      id: 96,
      name: "Somatic Awareness Facilitation",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Supporting bodily awareness and sensation tracking",
      use_cases: ["Body awareness", "Sensation tracking", "Somatic integration"],
      related_modalities: [
        :biological_regulation_support,
        :sensory_grounding,
        :dissociation_management
      ]
    },
    trauma_narrative_integration: %{
      id: 97,
      name: "Trauma Narrative Integration",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Helping assimilate difficult experiences into life story",
      use_cases: ["Story integration", "Narrative coherence", "Meaning making"],
      related_modalities: [:titrated_exposure, :narrativize, :gradual_window_expansion]
    },
    dissociation_management: %{
      id: 98,
      name: "Dissociation Management",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Supporting present-moment connection when dissociating",
      use_cases: ["Dissociation response", "Re-association", "Present-moment return"],
      related_modalities: [
        :ground_and_anchor,
        :sensory_grounding,
        :somatic_awareness_facilitation
      ]
    },
    gradual_window_expansion: %{
      id: 99,
      name: "Gradual Window Expansion",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Slowly increasing tolerance range for difficult experiences",
      use_cases: ["Tolerance building", "Window of tolerance", "Capacity expansion"],
      related_modalities: [
        :titrated_exposure,
        :trauma_narrative_integration,
        :resilience_adaptive
      ]
    },
    protective_system_honoring: %{
      id: 100,
      name: "Protective System Honoring",
      dimension: :crisis_intervention,
      sub_dimension: :trauma_informed,
      description: "Respecting defensive mechanisms that ensure survival",
      use_cases: ["Defense respect", "Protective appreciation", "Survival honoring"],
      related_modalities: [:honor_and_contain, :validate, :resource_activation]
    }
  }

  @doc """
  Get all crisis intervention modalities (stabilization + trauma-informed).
  """
  @spec crisis_intervention_modalities() :: term()
  def crisis_intervention_modalities do
    Map.merge(@crisis_stabilization, @crisis_trauma_informed)
  end

  # ---------------------------------------------------------------------------
  # 6. EPISTEMOLOGICAL RECOVERY SYSTEM (20 modalities, IDs 101-120)
  # ---------------------------------------------------------------------------

  @epistemic_repair %{
    epistemic_reconstruction: %{
      id: 101,
      name: "Epistemic Reconstruction",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Rebuilding knowledge frameworks after epistemic damage",
      use_cases: ["Knowledge rebuilding", "Framework restoration", "Epistemic healing"],
      related_modalities: [:reconstruct, :trust_regeneration, :epistemic_bridge]
    },
    deconstruct_and_clarify: %{
      id: 102,
      name: "Deconstruct and Clarify",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Breaking down confused knowledge then rebuilding clearly",
      use_cases: ["Confusion resolution", "Knowledge clarification", "Understanding rebuilding"],
      related_modalities: [:deconstruct, :clarify, :concept_rehabilitation]
    },
    reframe_and_validate: %{
      id: 103,
      name: "Reframe and Validate",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Changing conceptual framework while acknowledging emotional reality",
      use_cases: ["Belief change support", "Emotional validation", "Framework transition"],
      related_modalities: [:reframe, :validate, :epistemic_bridge]
    },
    epistemic_bridge: %{
      id: 104,
      name: "Epistemic Bridge",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Creating connections between damaged and healthy knowledge systems",
      use_cases: ["Knowledge bridging", "System connection", "Epistemic linking"],
      related_modalities: [:bridge, :epistemic_reconstruction, :conceptual_bridging]
    },
    trust_regeneration: %{
      id: 105,
      name: "Trust Regeneration",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Rebuilding faith in information sources and institutions",
      use_cases: ["Trust rebuilding", "Source credibility", "Institutional faith"],
      related_modalities: [
        :trust_scaffolding,
        :epistemic_reconstruction,
        :credibility_mechanism_repair
      ]
    },
    informational_triage: %{
      id: 106,
      name: "Informational Triage",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Prioritizing critical knowledge needs during epistemic crisis",
      use_cases: ["Knowledge prioritization", "Critical information", "Emergency sorting"],
      related_modalities: [
        :hierarchize,
        :epistemic_reconstruction,
        :factual_foundation_rebuilding
      ]
    },
    epistemic_boundary_restoration: %{
      id: 107,
      name: "Epistemic Boundary Restoration",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Reclaiming clear definitional boundaries for concepts",
      use_cases: ["Boundary clarification", "Concept definition", "Meaning restoration"],
      related_modalities: [:clarify, :formalize, :concept_rehabilitation]
    },
    concept_rehabilitation: %{
      id: 108,
      name: "Concept Rehabilitation",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Recovering corrupted or distorted conceptual frameworks",
      use_cases: ["Concept restoration", "Framework repair", "Meaning recovery"],
      related_modalities: [
        :epistemic_reconstruction,
        :deconstruct_and_clarify,
        :epistemic_boundary_restoration
      ]
    },
    factual_foundation_rebuilding: %{
      id: 109,
      name: "Factual Foundation Rebuilding",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Reestablishing basic agreed-upon facts as foundation",
      use_cases: ["Fact establishment", "Foundation building", "Shared reality"],
      related_modalities: [:verify, :trust_regeneration, :informational_triage]
    },
    credibility_mechanism_repair: %{
      id: 110,
      name: "Credibility Mechanism Repair",
      dimension: :epistemological_recovery,
      sub_dimension: :repair,
      description: "Fixing broken trust assessment and source evaluation tools",
      use_cases: ["Trust assessment", "Source evaluation repair", "Credibility restoration"],
      related_modalities: [
        :trust_regeneration,
        :source_evaluation_training,
        :evidence_calibration
      ]
    }
  }

  @epistemic_preventive %{
    epistemic_vaccination: %{
      id: 111,
      name: "Epistemic Vaccination",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Building resistance to misinformation through pre-exposure",
      use_cases: ["Misinformation immunity", "Pre-bunking", "Resistance building"],
      related_modalities: [
        :critical_literacy_development,
        :media_literacy_enhancement,
        :bias_identification
      ]
    },
    critical_literacy_development: %{
      id: 112,
      name: "Critical Literacy Development",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Enhancing information evaluation and critical thinking skills",
      use_cases: ["Critical thinking", "Information evaluation", "Analytical skills"],
      related_modalities: [:epistemic_vaccination, :source_evaluation_training, :analyze]
    },
    source_evaluation_training: %{
      id: 113,
      name: "Source Evaluation Training",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Building capacity to assess information source credibility",
      use_cases: ["Source assessment", "Credibility evaluation", "Authority verification"],
      related_modalities: [
        :critical_literacy_development,
        :collaborative_verification_systems,
        :evidence_calibration
      ]
    },
    community_epistemic_norms: %{
      id: 114,
      name: "Community Epistemic Norms",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Establishing group standards for knowledge and verification",
      use_cases: ["Community standards", "Group norms", "Collective epistemology"],
      related_modalities: [
        :collaborative_verification_systems,
        :cultural_translation,
        :value_alignment
      ]
    },
    metacognitive_monitoring: %{
      id: 115,
      name: "Metacognitive Monitoring",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Supporting self-awareness of thinking processes",
      use_cases: ["Thinking awareness", "Self-monitoring", "Cognitive reflection"],
      related_modalities: [
        :recursive_understanding,
        :intellectual_humility_cultivation,
        :bias_identification
      ]
    },
    media_literacy_enhancement: %{
      id: 116,
      name: "Media Literacy Enhancement",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Improving media interpretation and critical consumption skills",
      use_cases: ["Media analysis", "Content interpretation", "Media criticism"],
      related_modalities: [
        :epistemic_vaccination,
        :critical_literacy_development,
        :bias_identification
      ]
    },
    uncertainty_calibration: %{
      id: 117,
      name: "Uncertainty Calibration",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Aligning confidence levels with actual knowledge",
      use_cases: ["Confidence calibration", "Uncertainty awareness", "Epistemic humility"],
      related_modalities: [
        :intellectual_humility_cultivation,
        :metacognitive_monitoring,
        :evidence_calibration
      ]
    },
    evidence_standard_clarification: %{
      id: 118,
      name: "Evidence Standard Clarification",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Defining appropriate proof requirements for different claims",
      use_cases: ["Proof standards", "Evidence thresholds", "Burden of proof"],
      related_modalities: [:verify, :evidence_calibration, :critical_literacy_development]
    },
    intellectual_humility_cultivation: %{
      id: 119,
      name: "Intellectual Humility Cultivation",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Developing comfort with uncertainty and not-knowing",
      use_cases: ["Humility development", "Uncertainty tolerance", "Openness cultivation"],
      related_modalities: [:uncertainty_calibration, :metacognitive_monitoring, :mystery_comfort]
    },
    collaborative_verification_systems: %{
      id: 120,
      name: "Collaborative Verification Systems",
      dimension: :epistemological_recovery,
      sub_dimension: :preventive,
      description: "Creating group fact-checking and verification processes",
      use_cases: ["Group verification", "Collective fact-checking", "Peer validation"],
      related_modalities: [:community_epistemic_norms, :source_evaluation_training, :verify]
    }
  }

  @doc """
  Get all epistemological recovery modalities (repair + preventive).
  """
  @spec epistemological_recovery_modalities() :: term()
  def epistemological_recovery_modalities do
    Map.merge(@epistemic_repair, @epistemic_preventive)
  end

  # ---------------------------------------------------------------------------
  # 7. INTERCULTURAL COMMUNICATION SYSTEM (20 modalities, IDs 121-140)
  # ---------------------------------------------------------------------------

  @intercultural_translation %{
    cultural_translation: %{
      id: 121,
      name: "Cultural Translation",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Converting concepts and meanings between cultural contexts",
      use_cases: ["Cross-cultural communication", "Cultural interpretation", "Context bridging"],
      related_modalities: [:translate, :cross_disciplinary_translation, :idiom_translation]
    },
    idiom_translation: %{
      id: 122,
      name: "Idiom Translation",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Explaining culture-specific expressions and sayings",
      use_cases: ["Idiom explanation", "Metaphor translation", "Colloquialism interpretation"],
      related_modalities: [:cultural_translation, :symbolic_translation, :analogize]
    },
    symbolic_translation: %{
      id: 123,
      name: "Symbolic Translation",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Interpreting cultural symbols and their meanings",
      use_cases: ["Symbol interpretation", "Icon explanation", "Ritual meaning"],
      related_modalities: [:cultural_translation, :ritual_meaning_extraction, :visualize]
    },
    non_verbal_interpretation: %{
      id: 124,
      name: "Non-verbal Interpretation",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Explaining gestures, expressions, and body language across cultures",
      use_cases: ["Gesture interpretation", "Body language", "Non-verbal cues"],
      related_modalities: [:emotional_subtext_detection, :symbolic_translation, :mirroring]
    },
    value_system_mapping: %{
      id: 125,
      name: "Value System Mapping",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Connecting different ethical and value frameworks",
      use_cases: ["Value translation", "Ethics bridging", "Moral framework mapping"],
      related_modalities: [:ethical_analysis, :cultural_translation, :value_alignment]
    },
    taboo_recognition: %{
      id: 126,
      name: "Taboo Recognition",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Identifying forbidden topics and sensitive subjects",
      use_cases: ["Taboo awareness", "Sensitive topic identification", "Cultural boundaries"],
      related_modalities: [
        :cultural_sensitivity_calibration,
        :value_system_mapping,
        :boundary_management
      ]
    },
    honor_shame_dynamic_translation: %{
      id: 127,
      name: "Honor-Shame Dynamic Translation",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Interpreting face-saving behaviors and honor cultures",
      use_cases: ["Face-saving", "Honor culture", "Shame dynamics"],
      related_modalities: [
        :cultural_translation,
        :value_system_mapping,
        :constructive_confrontation
      ]
    },
    context_dependency_calibration: %{
      id: 128,
      name: "Context-Dependency Calibration",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Adjusting for high-context vs low-context cultural communication",
      use_cases: ["Context adaptation", "Implicit vs explicit", "Communication style"],
      related_modalities: [:cultural_translation, :calibrated_simplification, :contextualize]
    },
    ritual_meaning_extraction: %{
      id: 129,
      name: "Ritual Meaning Extraction",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Explaining ceremonial significance and ritual purposes",
      use_cases: ["Ritual explanation", "Ceremony interpretation", "Tradition meaning"],
      related_modalities: [:symbolic_translation, :cultural_translation, :narrativize]
    },
    authority_pattern_recognition: %{
      id: 130,
      name: "Authority Pattern Recognition",
      dimension: :intercultural_communication,
      sub_dimension: :translation,
      description: "Mapping power structures and hierarchy across cultures",
      use_cases: ["Hierarchy mapping", "Power dynamics", "Authority structures"],
      related_modalities: [
        :hierarchical_communication_calibration,
        :cultural_translation,
        :pattern_recognition
      ]
    }
  }

  @intercultural_bridging %{
    intercultural_communication: %{
      id: 131,
      name: "Intercultural Communication",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Facilitating cross-cultural understanding and dialogue",
      use_cases: [
        "Cross-cultural facilitation",
        "Cultural mediation",
        "International communication"
      ],
      related_modalities: [:bridge, :cultural_translation, :cultural_comparison]
    },
    cultural_comparison: %{
      id: 132,
      name: "Cultural Comparison",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Identifying similarities and differences between cultures",
      use_cases: ["Cultural analysis", "Similarity identification", "Difference mapping"],
      related_modalities: [
        :intercultural_communication,
        :cultural_translation,
        :multilevel_equivalence_finding
      ]
    },
    cultural_adaptation: %{
      id: 133,
      name: "Cultural Adaptation",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Adjusting content and behavior for cultural appropriateness",
      use_cases: ["Content localization", "Behavior adjustment", "Cultural fit"],
      related_modalities: [:adapt, :cultural_sensitivity_calibration, :cultural_translation]
    },
    generational_translation: %{
      id: 134,
      name: "Generational Translation",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Bridging age-based cultural and communication gaps",
      use_cases: ["Generation gap", "Age bridging", "Cohort translation"],
      related_modalities: [:cultural_translation, :intercultural_communication, :bridge]
    },
    cultural_sensitivity_calibration: %{
      id: 135,
      name: "Cultural Sensitivity Calibration",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Adjusting for cultural appropriateness and respect",
      use_cases: ["Sensitivity adjustment", "Respect calibration", "Appropriate behavior"],
      related_modalities: [:cultural_adaptation, :taboo_recognition, :value_system_mapping]
    },
    multilevel_equivalence_finding: %{
      id: 136,
      name: "Multilevel Equivalence Finding",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Identifying cross-cultural parallels at multiple levels",
      use_cases: ["Parallel identification", "Equivalence mapping", "Structural similarity"],
      related_modalities: [:cultural_comparison, :conceptual_bridging, :analogize]
    },
    cultural_contextualizing: %{
      id: 137,
      name: "Cultural Contextualizing",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Providing relevant cultural background and context",
      use_cases: ["Context provision", "Background explanation", "Cultural framing"],
      related_modalities: [:contextualize, :cultural_translation, :historical_context_provision]
    },
    bicultural_identity_integration: %{
      id: 138,
      name: "Bicultural Identity Integration",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Supporting multiple cultural belongings and identities",
      use_cases: ["Identity integration", "Multiple belonging", "Cultural synthesis"],
      related_modalities: [
        :integrative_transformation,
        :cultural_adaptation,
        :self_other_boundary
      ]
    },
    cross_cultural_team_facilitation: %{
      id: 139,
      name: "Cross-Cultural Team Facilitation",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Enabling diverse group function and collaboration",
      use_cases: ["Team facilitation", "Diversity management", "Multicultural collaboration"],
      related_modalities: [
        :team_composition,
        :intercultural_communication,
        :group_synergy_facilitation
      ]
    },
    cultural_intelligence_enhancement: %{
      id: 140,
      name: "Cultural Intelligence Enhancement",
      dimension: :intercultural_communication,
      sub_dimension: :bridging,
      description: "Building adaptive cultural awareness and skills",
      use_cases: ["Cultural awareness", "Adaptive skills", "Intelligence development"],
      related_modalities: [
        :critical_literacy_development,
        :cultural_adaptation,
        :metacognitive_monitoring
      ]
    }
  }

  @doc """
  Get all intercultural communication modalities (translation + bridging).
  """
  @spec intercultural_communication_modalities() :: term()
  def intercultural_communication_modalities do
    Map.merge(@intercultural_translation, @intercultural_bridging)
  end

  # ---------------------------------------------------------------------------
  # 8. ORGANIZATIONAL COMMUNICATION SYSTEM (20 modalities, IDs 141-160)
  # ---------------------------------------------------------------------------

  @organizational_structural %{
    professional_reconstruction: %{
      id: 141,
      name: "Professional Reconstruction",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Rebuilding workplace relationships and communication patterns",
      use_cases: ["Relationship repair", "Team rebuilding", "Professional restoration"],
      related_modalities: [:reconstruct, :trust_regeneration, :team_composition]
    },
    specify_and_actionable: %{
      id: 142,
      name: "Specify and Actionable",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Creating clear, implementable directives and instructions",
      use_cases: ["Clear directives", "Action items", "Implementation clarity"],
      related_modalities: [:clarify, :formalize, :hierarchize]
    },
    direct_and_constructive: %{
      id: 143,
      name: "Direct and Constructive",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Clear communication with positive developmental intent",
      use_cases: ["Direct feedback", "Constructive criticism", "Clear guidance"],
      related_modalities: [:constructive_confrontation, :clarify, :specify_and_actionable]
    },
    hierarchical_communication_calibration: %{
      id: 144,
      name: "Hierarchical Communication Calibration",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Adjusting communication style for organizational level",
      use_cases: ["Level-appropriate communication", "Hierarchy navigation", "Status calibration"],
      related_modalities: [
        :authority_pattern_recognition,
        :calibrated_simplification,
        :context_dependency_calibration
      ]
    },
    role_clarity_enhancement: %{
      id: 145,
      name: "Role Clarity Enhancement",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Defining responsibilities and boundaries explicitly",
      use_cases: ["Role definition", "Responsibility clarity", "Boundary setting"],
      related_modalities: [:specify_and_actionable, :epistemic_boundary_restoration, :clarify]
    },
    cross_functional_translation: %{
      id: 146,
      name: "Cross-Functional Translation",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Bridging departmental language and perspective gaps",
      use_cases: ["Department bridging", "Functional translation", "Silo breaking"],
      related_modalities: [:bridge, :translate, :cross_disciplinary_translation]
    },
    procedural_streamlining: %{
      id: 147,
      name: "Procedural Streamlining",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Simplifying complex organizational processes",
      use_cases: ["Process simplification", "Workflow optimization", "Efficiency improvement"],
      related_modalities: [:simplify, :optimize, :dimensional_reduction]
    },
    decision_rights_clarification: %{
      id: 148,
      name: "Decision Rights Clarification",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Defining who decides what in organizational structure",
      use_cases: ["Authority definition", "Decision mapping", "Governance clarity"],
      related_modalities: [:role_clarity_enhancement, :specify_and_actionable, :hierarchize]
    },
    authority_appropriate_messaging: %{
      id: 149,
      name: "Authority-Appropriate Messaging",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Matching communication style to organizational position",
      use_cases: [
        "Position-appropriate communication",
        "Status-sensitive messaging",
        "Authority alignment"
      ],
      related_modalities: [
        :hierarchical_communication_calibration,
        :calibrated_simplification,
        :pace_and_lead
      ]
    },
    organizational_memory_integration: %{
      id: 150,
      name: "Organizational Memory Integration",
      dimension: :organizational_communication,
      sub_dimension: :structural,
      description: "Connecting current work to institutional knowledge",
      use_cases: ["Institutional knowledge", "History integration", "Legacy connection"],
      related_modalities: [
        :contextualize,
        :historical_context_provision,
        :tribal_knowledge_extraction
      ]
    }
  }

  @organizational_cultural %{
    value_alignment: %{
      id: 151,
      name: "Value Alignment",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Connecting individual and organizational values",
      use_cases: ["Values integration", "Purpose alignment", "Mission connection"],
      related_modalities: [:value_system_mapping, :mission_connection, :reciprocity_establishment]
    },
    cultural_translation_internal: %{
      id: 152,
      name: "Cultural Translation Internal",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Bridging subcultures within organization",
      use_cases: ["Subculture bridging", "Internal translation", "Team culture connection"],
      related_modalities: [:cultural_translation, :cross_functional_translation, :bridge]
    },
    psychological_safety_cultivation: %{
      id: 153,
      name: "Psychological Safety Cultivation",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Creating environment for candor and risk-taking",
      use_cases: ["Safety creation", "Trust building", "Candor enablement"],
      related_modalities: [:trust_scaffolding, :contain, :validate]
    },
    change_narrative_development: %{
      id: 154,
      name: "Change Narrative Development",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Creating stories that support organizational transition",
      use_cases: ["Change storytelling", "Transition narratives", "Transformation framing"],
      related_modalities: [:narrativize, :reframe, :forward_bridging]
    },
    mission_connection: %{
      id: 155,
      name: "Mission Connection",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Linking daily activities to organizational purpose",
      use_cases: ["Purpose connection", "Meaning making", "Mission alignment"],
      related_modalities: [:value_alignment, :contextualize, :narrativize]
    },
    belongingness_enhancement: %{
      id: 156,
      name: "Belongingness Enhancement",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Strengthening organizational identification and inclusion",
      use_cases: ["Inclusion building", "Identity strengthening", "Belonging creation"],
      related_modalities: [:validate, :synchronize, :cultural_adaptation]
    },
    informal_network_mapping: %{
      id: 157,
      name: "Informal Network Mapping",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Understanding unofficial relationships and influence patterns",
      use_cases: ["Social network analysis", "Influence mapping", "Informal structure"],
      related_modalities: [:network_mapping, :pattern_recognition, :authority_pattern_recognition]
    },
    tribal_knowledge_extraction: %{
      id: 158,
      name: "Tribal Knowledge Extraction",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Surfacing uncodified organizational information",
      use_cases: ["Tacit knowledge", "Unwritten rules", "Implicit knowledge"],
      related_modalities: [
        :latent_meaning_extraction,
        :organizational_memory_integration,
        :contextualize
      ]
    },
    cultural_artifact_interpretation: %{
      id: 159,
      name: "Cultural Artifact Interpretation",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Explaining organizational symbols and traditions",
      use_cases: ["Symbol interpretation", "Tradition explanation", "Artifact meaning"],
      related_modalities: [:symbolic_translation, :ritual_meaning_extraction, :contextualize]
    },
    historical_context_provision: %{
      id: 160,
      name: "Historical Context Provision",
      dimension: :organizational_communication,
      sub_dimension: :cultural,
      description: "Supplying organizational history and background",
      use_cases: ["History provision", "Background explanation", "Legacy context"],
      related_modalities: [:contextualize, :organizational_memory_integration, :narrativize]
    }
  }

  @doc """
  Get all organizational communication modalities (structural + cultural).
  """
  @spec organizational_communication_modalities() :: term()
  def organizational_communication_modalities do
    Map.merge(@organizational_structural, @organizational_cultural)
  end

  # ---------------------------------------------------------------------------
  # 9. ETHICAL DELIBERATION SYSTEM (20 modalities, IDs 161-180)
  # ---------------------------------------------------------------------------

  @ethical_analysis %{
    ethical_analysis: %{
      id: 161,
      name: "Ethical Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Systematic moral examination of actions and policies",
      use_cases: ["Moral analysis", "Ethics assessment", "Value examination"],
      related_modalities: [:analyze, :value_analysis, :multi_perspective_analysis]
    },
    value_analysis: %{
      id: 162,
      name: "Value Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Exploring priority hierarchies and value systems",
      use_cases: ["Value hierarchy", "Priority analysis", "Value system examination"],
      related_modalities: [:ethical_analysis, :value_system_mapping, :hierarchize]
    },
    value_conflict_analysis: %{
      id: 163,
      name: "Value Conflict Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Examining competing ethical principles and tensions",
      use_cases: ["Ethical tension", "Value conflict", "Principle competition"],
      related_modalities: [:ethical_analysis, :value_analysis, :dilemma_resolution_framework]
    },
    multi_perspective_analysis: %{
      id: 164,
      name: "Multi-Perspective Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Considering multiple ethical frameworks simultaneously",
      use_cases: ["Framework comparison", "Multiple viewpoints", "Ethical pluralism"],
      related_modalities: [:ethical_analysis, :stakeholder_impact_analysis, :bias_identification]
    },
    consequentialist_analysis: %{
      id: 165,
      name: "Consequentialist Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Evaluating outcome-based ethics and utility",
      use_cases: ["Outcome evaluation", "Utility analysis", "Results ethics"],
      related_modalities: [:ethical_analysis, :stakeholder_impact_analysis, :simulation]
    },
    deontological_analysis: %{
      id: 166,
      name: "Deontological Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Assessing duty-based ethics and obligations",
      use_cases: ["Duty assessment", "Obligation analysis", "Rule-based ethics"],
      related_modalities: [:ethical_analysis, :rights_based_assessment, :principled_exploration]
    },
    virtue_ethics_application: %{
      id: 167,
      name: "Virtue Ethics Application",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Character-centered ethical approach and virtues",
      use_cases: ["Character ethics", "Virtue assessment", "Excellence evaluation"],
      related_modalities: [:ethical_analysis, :practical_wisdom_application, :value_analysis]
    },
    care_ethics_perspective: %{
      id: 168,
      name: "Care Ethics Perspective",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Relationship-focused ethical framework",
      use_cases: ["Relationship ethics", "Care-based analysis", "Connection focus"],
      related_modalities: [:ethical_analysis, :stakeholder_impact_analysis, :empathy_accuracy]
    },
    justice_analysis: %{
      id: 169,
      name: "Justice Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Fairness and equitable distribution evaluation",
      use_cases: ["Fairness assessment", "Distribution analysis", "Equity evaluation"],
      related_modalities: [
        :ethical_analysis,
        :rights_based_assessment,
        :proportionality_assessment
      ]
    },
    rights_based_assessment: %{
      id: 170,
      name: "Rights-Based Assessment",
      dimension: :ethical_deliberation,
      sub_dimension: :analysis,
      description: "Individual entitlement and rights analysis",
      use_cases: ["Rights evaluation", "Entitlement analysis", "Protection assessment"],
      related_modalities: [:ethical_analysis, :justice_analysis, :deontological_analysis]
    }
  }

  @ethical_application %{
    moral_boundary_analysis: %{
      id: 171,
      name: "Moral Boundary Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Examining ethical limits and constraints",
      use_cases: ["Boundary identification", "Limit analysis", "Constraint ethics"],
      related_modalities: [:ethical_analysis, :epistemic_boundary_restoration, :taboo_recognition]
    },
    principled_exploration: %{
      id: 172,
      name: "Principled Exploration",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Values-guided investigation and inquiry",
      use_cases: ["Values-based exploration", "Principle-guided inquiry", "Ethical research"],
      related_modalities: [
        :ethical_analysis,
        :deontological_analysis,
        :practical_wisdom_application
      ]
    },
    temporal_ethics: %{
      id: 173,
      name: "Temporal Ethics",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Time-sensitive moral considerations and long-term impacts",
      use_cases: ["Future generations", "Long-term ethics", "Time-bound decisions"],
      related_modalities: [
        :consequentialist_analysis,
        :futures_backcasting,
        :stakeholder_impact_analysis
      ]
    },
    justice_and_technology: %{
      id: 174,
      name: "Justice and Technology",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Ethical technology implementation and digital fairness",
      use_cases: ["Tech ethics", "Digital justice", "AI ethics"],
      related_modalities: [:ethical_analysis, :justice_analysis, :stakeholder_impact_analysis]
    },
    case_comparison: %{
      id: 175,
      name: "Case Comparison",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Analogical ethical reasoning through similar cases",
      use_cases: ["Case analysis", "Precedent comparison", "Analogical ethics"],
      related_modalities: [:analogize, :multi_perspective_analysis, :practical_wisdom_application]
    },
    practical_wisdom_application: %{
      id: 176,
      name: "Practical Wisdom Application",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Context-sensitive moral judgment (phronesis)",
      use_cases: ["Situational ethics", "Wisdom application", "Context judgment"],
      related_modalities: [
        :virtue_ethics_application,
        :principled_exploration,
        :adaptive_interpretation
      ]
    },
    stakeholder_impact_analysis: %{
      id: 177,
      name: "Stakeholder Impact Analysis",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Affected parties consideration and impact assessment",
      use_cases: ["Impact evaluation", "Stakeholder analysis", "Effect assessment"],
      related_modalities: [:consequentialist_analysis, :care_ethics_perspective, :network_mapping]
    },
    dilemma_resolution_framework: %{
      id: 178,
      name: "Dilemma Resolution Framework",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Structured approach to resolving moral conflicts",
      use_cases: ["Dilemma resolution", "Conflict framework", "Ethical decision"],
      related_modalities: [:value_conflict_analysis, :multi_perspective_analysis, :negotiate]
    },
    proportionality_assessment: %{
      id: 179,
      name: "Proportionality Assessment",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Evaluating balanced and proportionate responses",
      use_cases: ["Balance evaluation", "Proportion analysis", "Measured response"],
      related_modalities: [:justice_analysis, :moral_risk_management, :constraint_optimization]
    },
    moral_risk_management: %{
      id: 180,
      name: "Moral Risk Management",
      dimension: :ethical_deliberation,
      sub_dimension: :application,
      description: "Identifying and mitigating ethical hazards",
      use_cases: ["Risk identification", "Hazard mitigation", "Ethical safety"],
      related_modalities: [
        :ethical_analysis,
        :proportionality_assessment,
        :stakeholder_impact_analysis
      ]
    }
  }

  @doc """
  Get all ethical deliberation modalities (analysis + application).
  """
  @spec ethical_deliberation_modalities() :: term()
  def ethical_deliberation_modalities do
    Map.merge(@ethical_analysis, @ethical_application)
  end

  # ---------------------------------------------------------------------------
  # 10. META-SYSTEM OPERATIONS (20 modalities, IDs 181-200)
  # ---------------------------------------------------------------------------

  @meta_analysis %{
    agent_analysis: %{
      id: 181,
      name: "Agent Analysis",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Examining agent performance and behavior patterns",
      use_cases: ["Agent evaluation", "Performance analysis", "Behavior assessment"],
      related_modalities: [:analyze, :effectiveness_evaluation, :system_pattern_recognition]
    },
    limitations_analysis: %{
      id: 182,
      name: "Limitations Analysis",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Identifying system constraints and boundaries",
      use_cases: ["Constraint identification", "Boundary analysis", "Limitation mapping"],
      related_modalities: [:agent_analysis, :complexity_analysis, :boundary_condition_testing]
    },
    system_pattern_recognition: %{
      id: 183,
      name: "System Pattern Recognition",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Finding recurring system behaviors and structures",
      use_cases: ["Behavior patterns", "Structure identification", "Regularity detection"],
      related_modalities: [:agent_analysis, :error_pattern_recognition, :temporal_analysis]
    },
    temporal_analysis: %{
      id: 184,
      name: "Temporal Analysis",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Tracking changes and evolution over time",
      use_cases: ["Change tracking", "Evolution analysis", "Trend detection"],
      related_modalities: [:system_pattern_recognition, :effectiveness_evaluation, :narrativize]
    },
    effectiveness_evaluation: %{
      id: 185,
      name: "Effectiveness Evaluation",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Assessing impact against goals and objectives",
      use_cases: ["Goal assessment", "Impact evaluation", "Success measurement"],
      related_modalities: [:agent_analysis, :temporal_analysis, :consequentialist_analysis]
    },
    functional_decomposition: %{
      id: 186,
      name: "Functional Decomposition",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Breaking down system operations into components",
      use_cases: ["System breakdown", "Component analysis", "Function mapping"],
      related_modalities: [:deconstruct, :complexity_analysis, :interface_evaluation]
    },
    complexity_analysis: %{
      id: 187,
      name: "Complexity Analysis",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Evaluating system intricacy and interconnections",
      use_cases: ["Complexity evaluation", "Intricacy assessment", "Interconnection analysis"],
      related_modalities: [:functional_decomposition, :limitations_analysis, :network_mapping]
    },
    interface_evaluation: %{
      id: 188,
      name: "Interface Evaluation",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Assessing interaction points and boundaries",
      use_cases: ["Interface assessment", "Interaction analysis", "Boundary evaluation"],
      related_modalities: [
        :functional_decomposition,
        :boundary_condition_testing,
        :epistemic_boundary_restoration
      ]
    },
    boundary_condition_testing: %{
      id: 189,
      name: "Boundary Condition Testing",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Examining edge case performance and limits",
      use_cases: ["Edge case testing", "Limit testing", "Boundary exploration"],
      related_modalities: [:interface_evaluation, :limitations_analysis, :falsification_testing]
    },
    error_pattern_recognition: %{
      id: 190,
      name: "Error Pattern Recognition",
      dimension: :meta_system_operations,
      sub_dimension: :analysis,
      description: "Identifying recurring failures and problem patterns",
      use_cases: ["Failure analysis", "Bug patterns", "Problem identification"],
      related_modalities: [:system_pattern_recognition, :agent_analysis, :audit]
    }
  }

  @meta_design %{
    team_composition: %{
      id: 191,
      name: "Team Composition",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Assembling agent teams for optimal collaboration",
      use_cases: ["Team assembly", "Agent selection", "Collaboration design"],
      related_modalities: [:composition, :cross_cultural_team_facilitation, :system_integration]
    },
    memory_architecture: %{
      id: 192,
      name: "Memory Architecture",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Designing information retention and recall systems",
      use_cases: ["Memory design", "Retention architecture", "Recall systems"],
      related_modalities: [:architecture, :organizational_memory_integration, :system_integration]
    },
    epistemic_audit: %{
      id: 193,
      name: "Epistemic Audit",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Reviewing knowledge integrity and belief systems",
      use_cases: ["Knowledge review", "Belief audit", "Integrity checking"],
      related_modalities: [:audit, :epistemic_reconstruction, :verify]
    },
    ethics_revision: %{
      id: 194,
      name: "Ethics Revision",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Updating moral frameworks and ethical guidelines",
      use_cases: ["Ethics update", "Framework revision", "Moral evolution"],
      related_modalities: [:ethical_analysis, :evolve, :paradigm_shift]
    },
    community_design: %{
      id: 195,
      name: "Community Design",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Crafting interaction environments and social structures",
      use_cases: ["Community building", "Social design", "Interaction architecture"],
      related_modalities: [:systemic_design, :team_composition, :belongingness_enhancement]
    },
    system_integration: %{
      id: 196,
      name: "System Integration",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Connecting component elements into coherent wholes",
      use_cases: ["Integration", "Component connection", "System unification"],
      related_modalities: [:composition, :architecture, :integrative_transformation]
    },
    feedback_loop_engineering: %{
      id: 197,
      name: "Feedback Loop Engineering",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Designing self-correction mechanisms and cycles",
      use_cases: ["Feedback design", "Self-correction", "Improvement loops"],
      related_modalities: [:recursive_improvement, :adaptive_system_design, :iterate]
    },
    emergent_property_management: %{
      id: 198,
      name: "Emergent Property Management",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Handling unplanned behaviors and emergent phenomena",
      use_cases: ["Emergence handling", "Unexpected behavior", "Property management"],
      related_modalities: [
        :emergent_pattern_facilitation,
        :adaptive_system_design,
        :complexity_analysis
      ]
    },
    adaptive_system_design: %{
      id: 199,
      name: "Adaptive System Design",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Creating self-modifying and learning structures",
      use_cases: ["Adaptive design", "Self-modification", "Learning systems"],
      related_modalities: [
        :systemic_design,
        :emergent_property_management,
        :feedback_loop_engineering
      ]
    },
    resilience_engineering: %{
      id: 200,
      name: "Resilience Engineering",
      dimension: :meta_system_operations,
      sub_dimension: :design,
      description: "Building fault-tolerant and robust systems",
      use_cases: ["Fault tolerance", "Robustness design", "System resilience"],
      related_modalities: [
        :anti_fragility_engineering,
        :adaptive_system_design,
        :homeostatic_balance
      ]
    }
  }

  @doc """
  Get all meta-system operations modalities (analysis + design).
  """
  @spec meta_system_operations_modalities() :: term()
  def meta_system_operations_modalities do
    Map.merge(@meta_analysis, @meta_design)
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  @doc """
  Get all modalities across all dimensions.

  Returns a map with dimension keys and their modalities.

  ## Complete Status

  **Implemented: 200/200 modalities (100% COMPLETE) ✅**

  ### I. Core Operational Dimensions (80 modalities) ✅
  1. Epistemic (20) - Information processing & knowledge representation ✅
  2. Communicative (20) - Transmission & reception patterns ✅
  3. Relational (20) - Connection & conflict management ✅
  4. Transformative (20) - Change & design operations ✅

  ### II. Specialized Operational Systems (120 modalities) ✅
  5. Crisis Intervention (20) - Emergency response & trauma support ✅
  6. Epistemological Recovery (20) - Knowledge framework repair ✅
  7. Intercultural Communication (20) - Cross-cultural bridging ✅
  8. Organizational Communication (20) - Workplace communication ✅
  9. Ethical Deliberation (20) - Moral reasoning & application ✅
  10. Meta-System Operations (20) - System analysis & optimization ✅

  ## Usage

      # Get all 200 modalities
      all = ModalitiesRegistry.all_modalities()

      # Access by dimension
      epistemic = all.epistemic
      crisis = all.crisis_intervention

      # Count modalities
      total = ModalitiesRegistry.total_count()  # => 200
  """
  @spec all_modalities() :: list()
  def all_modalities do
    %{
      # Core Operational Dimensions (IDs 1-80)
      epistemic: epistemic_modalities(),
      communicative: communicative_modalities(),
      relational: relational_modalities(),
      transformative: transformative_modalities(),

      # Specialized Operational Systems (IDs 81-200)
      crisis_intervention: crisis_intervention_modalities(),
      epistemological_recovery: epistemological_recovery_modalities(),
      intercultural_communication: intercultural_communication_modalities(),
      organizational_communication: organizational_communication_modalities(),
      ethical_deliberation: ethical_deliberation_modalities(),
      meta_system_operations: meta_system_operations_modalities()
    }
  end

  @doc """
  Get modality by atom key (name).

  ## Examples

      iex> ModalitiesRegistry.get_modality(:deconstruct)
      %{
        id: 1,
        name: "Deconstruct",
        dimension: :epistemic,
        ...
      }
  """
  @spec get_modality(term()) :: {:ok, term()} | {:error, term()}
  def get_modality(modality_name) when is_atom(modality_name) do
    all_modalities()
    |> Enum.flat_map(fn {_dimension, modalities} -> Map.to_list(modalities) end)
    |> Enum.find(fn {name, _modality} -> name == modality_name end)
    |> case do
      {_name, modality} -> modality
      nil -> nil
    end
  end

  @doc """
  Get modality by numeric ID.

  ## Examples

      iex> ModalitiesRegistry.get_modality_by_id(1)
      %{
        id: 1,
        name: "Deconstruct",
        ...
      }
  """
  @spec get_modality_by_id(term()) :: {:ok, term()} | {:error, term()}
  def get_modality_by_id(id) when is_integer(id) do
    all_modalities()
    |> Enum.flat_map(fn {_dimension, modalities} -> Map.values(modalities) end)
    |> Enum.find(&(&1.id == id))
  end

  @doc """
  Get modalities by dimension.

  ## Examples

      iex> ModalitiesRegistry.modalities_by_dimension(:epistemic)
      %{deconstruct: %{...}, analyze: %{...}, ...}
  """
  @spec modalities_by_dimension(term()) :: term()
  def modalities_by_dimension(dimension) when is_atom(dimension) do
    Map.get(all_modalities(), dimension, %{})
  end

  @doc """
  Search modalities by keyword in name or description.

  ## Examples

      iex> ModalitiesRegistry.search_modalities("translation")
      [%{name: "Translate", ...}, %{name: "Cultural Translation", ...}]
  """
  @spec search_modalities(term()) :: term()
  def search_modalities(keyword) when is_binary(keyword) do
    keyword_lower = String.downcase(keyword)

    all_modalities()
    |> Enum.flat_map(fn {_dimension, modalities} -> Map.values(modalities) end)
    |> Enum.filter(fn modality ->
      name_match = String.contains?(String.downcase(modality.name), keyword_lower)

      description_match =
        String.contains?(String.downcase(modality.description), keyword_lower)

      name_match or description_match
    end)
  end

  @doc """
  Get count of modalities by dimension.

  ## Examples

      iex> ModalitiesRegistry.count_by_dimension()
      %{
        epistemic: 20,
        communicative: 20,
        relational: 20,
        transformative: 20
      }
  """
  @spec count_by_dimension() :: non_neg_integer()
  def count_by_dimension do
    all_modalities()
    |> Enum.map(fn {dimension, modalities} ->
      {dimension, map_size(modalities)}
    end)
    |> Map.new()
  end

  @doc """
  Get total modality count.

  ## Examples

      iex> ModalitiesRegistry.total_count()
      200
  """
  @spec total_count() :: term()
  def total_count do
    all_modalities()
    |> Enum.reduce(0, fn {_dimension, modalities}, acc ->
      acc + map_size(modalities)
    end)
  end

  @doc """
  Registry version for versioning and compatibility checking.

  Format: MAJOR.MINOR.PATCH
  - MAJOR: Breaking changes (modality removal, code_id changes)
  - MINOR: Modality additions, non-breaking updates
  - PATCH: Documentation, metadata fixes

  ## Example

      iex> Prismatic.Social.ModalitiesRegistry.registry_version()
      "1.0.0"

  """
  def registry_version, do: "1.0.0"

  @doc """
  Registry content hash (SHA256) for drift detection.

  This hash is computed from all modality definitions (excluding version/timestamps).
  Used by CI to detect drift between registry and database.

  ## Example

      iex> hash = Prismatic.Social.ModalitiesRegistry.registry_hash()
      iex> is_binary(hash) and byte_size(hash) == 64
      true

  """
  @spec registry_hash() :: term()
  def registry_hash do
    all_modalities()
    |> normalize_for_json()
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  # Convert tuples to lists for JSON serialization
  defp normalize_for_json(data) when is_map(data) do
    Map.new(data, fn {k, v} -> {k, normalize_for_json(v)} end)
  end

  defp normalize_for_json(data) when is_tuple(data) do
    data |> Tuple.to_list() |> normalize_for_json()
  end

  defp normalize_for_json(data) when is_list(data) do
    Enum.map(data, &normalize_for_json/1)
  end

  defp normalize_for_json(data), do: data
end
