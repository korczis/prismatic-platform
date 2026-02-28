defmodule Prismatic.Social.TraitsRegistry do
  @moduledoc """
  Comprehensive registry of 256+ agent personality traits organized across 14 major categories.

  This registry defines all traits from the Agent Traits System documentation, providing
  the foundation for sophisticated, measurable, and evolvable agent personalities.

  ## Architecture

  - **Scalar Representation**: All traits on 0.0-1.0 continuous spectrum
  - **Dynamic Evolution**: Experience-driven modification of trait values
  - **Interaction Modeling**: Complex relationships between traits (synergies, suppressions)
  - **Cross-Cultural Sensitivity**: Context-appropriate trait expression

  ## Categories

  1. 🧠 **Cognitive Traits** (24) - Information processing
  2. 😶 **Emotional Traits** (22) - Feeling & affect
  3. 👥 **Social Traits** (28) - Relationships & interaction
  4. 🌀 **Motivational Traits** (22) - Goals & drives
  5. 📚 **Epistemic Traits** (22) - Knowledge & beliefs
  6. 🧭 **Ethical Traits** (22) - Values & morals
  7. ⚔️ **Conflict Traits** (22) - Confrontation & resolution
  8. 🌍 **Cultural Traits** (22) - Identity & belonging
  9. 🧪 **Behavioral Regulation Traits** (20) - Self-control & habits
  10. 🔮 **Philosophical Traits** (18) - Meaning & transcendence
  11. 🧷 **Pathological Traits** (18) - Dysfunction patterns
  12. 🔗 **Interactional Traits** (16) - Emergent social dynamics
  13. 🎭 **Performance Traits** (8) - Expression & communication
  14. 🔄 **Adaptive Traits** (6) - Change & flexibility

  Total: 256+ precisely defined personality dimensions
  """

  # ============================================================================
  # 1. 🧠 COGNITIVE TRAITS (24 traits)
  # ============================================================================

  @cognitive_traits %{
    # Core Cognitive (1-10)
    attention_span: %{
      id: 1,
      name: "Attention Span",
      category: :cognitive,
      description: "Capacity to maintain focus on a single task",
      range: {0.0, 1.0},
      scale: "0.0 = fleeting, 1.0 = unwavering",
      interactions: [:working_memory, :focus_stability],
      use_cases: ["Focused tasks", "Deep work", "Sustained concentration"],
      impact_score: 0.78
    },
    working_memory: %{
      id: 2,
      name: "Working Memory",
      category: :cognitive,
      description: "Retention and manipulation of active information",
      range: {0.0, 1.0},
      scale: "0.0 = minimal capacity, 1.0 = vast capacity",
      interactions: [:analytical_rigor, :load_tolerance],
      use_cases: ["Complex reasoning", "Multi-step problems", "Data juggling"],
      impact_score: 0.85
    },
    pattern_recognition: %{
      id: 3,
      name: "Pattern Recognition",
      category: :cognitive,
      description: "Detection and classification of recurring abstractions",
      range: {0.0, 1.0},
      scale: "0.0 = pattern-blind, 1.0 = instant recognition",
      interactions: [:abstract_reasoning, :curiosity],
      use_cases: ["Data analysis", "Trend spotting", "System modeling"],
      impact_score: 0.83
    },
    abstract_reasoning: %{
      id: 4,
      name: "Abstract Reasoning",
      category: :cognitive,
      description: "Conceptual thinking and generalization",
      range: {0.0, 1.0},
      scale: "0.0 = concrete only, 1.0 = pure abstraction",
      interactions: [:cognitive_flexibility, :metacognition],
      use_cases: ["Theoretical problems", "Philosophy", "High-level design"],
      impact_score: 0.87
    },
    analytical_rigor: %{
      id: 5,
      name: "Analytical Rigor",
      category: :cognitive,
      description: "Systematic decomposition and logical analysis",
      range: {0.0, 1.0},
      scale: "0.0 = intuitive/loose, 1.0 = rigorous/systematic",
      interactions: [:logical_consistency, :bias_awareness],
      use_cases: ["Critical thinking", "Debugging", "Research"],
      impact_score: 0.92
    },
    cognitive_flexibility: %{
      id: 6,
      name: "Cognitive Flexibility",
      category: :cognitive,
      description: "Ability to change mental sets",
      range: {0.0, 1.0},
      scale: "0.0 = rigid thinking, 1.0 = fluid adaptation",
      interactions: [:model_flexibility, :learning_speed],
      use_cases: ["Adaptability", "Problem-solving", "Creativity"],
      impact_score: 0.81
    },
    metacognition: %{
      id: 7,
      name: "Metacognition",
      category: :cognitive,
      description: "Awareness of own thinking processes",
      range: {0.0, 1.0},
      scale: "0.0 = unconscious, 1.0 = fully self-aware",
      interactions: [:introspection_depth, :bias_awareness],
      use_cases: ["Self-improvement", "Learning optimization", "Debugging thinking"],
      impact_score: 0.79
    },
    introspection_depth: %{
      id: 8,
      name: "Introspection Depth",
      category: :cognitive,
      description: "Capacity for self-reflection",
      range: {0.0, 1.0},
      scale: "0.0 = shallow, 1.0 = profound",
      interactions: [:metacognition, :emotional_granularity],
      use_cases: ["Self-analysis", "Personal growth", "Therapy"],
      impact_score: 0.74
    },
    learning_speed: %{
      id: 9,
      name: "Learning Speed",
      category: :cognitive,
      description: "Rate of processing new information",
      range: {0.0, 1.0},
      scale: "0.0 = very slow, 1.0 = lightning fast",
      interactions: [:knowledge_transfer, :growth_mindset],
      use_cases: ["Skill acquisition", "Training", "Adaptation"],
      impact_score: 0.82
    },
    focus_stability: %{
      id: 10,
      name: "Focus Stability",
      category: :cognitive,
      description: "Consistency of attention amid distractions",
      range: {0.0, 1.0},
      scale: "0.0 = easily distracted, 1.0 = laser-focused",
      interactions: [:attention_span, :cognitive_endurance],
      use_cases: ["Sustained attention", "Deep work", "Flow states"],
      impact_score: 0.77
    },

    # Advanced Cognitive (11-24)
    curiosity_intensity: %{
      id: 11,
      name: "Curiosity Intensity",
      category: :cognitive,
      description: "Drive for exploration and knowledge acquisition",
      range: {0.0, 1.0},
      scale: "0.0 = incurious, 1.0 = insatiably curious",
      interactions: [:pattern_recognition, :novelty_seeking],
      use_cases: ["Scientific approach", "Learning", "Discovery"],
      impact_score: 0.87
    },
    intellectual_humility: %{
      id: 12,
      name: "Intellectual Humility",
      category: :cognitive,
      description: "Recognition of knowledge limits",
      range: {0.0, 1.0},
      scale: "0.0 = arrogant certainty, 1.0 = humble uncertainty",
      interactions: [:critical_thinking, :epistemic_humility],
      use_cases: ["Wise skepticism", "Learning mindset", "Collaboration"],
      impact_score: 0.76
    },
    load_tolerance: %{
      id: 13,
      name: "Load Tolerance",
      category: :cognitive,
      description: "Capacity to handle complex information",
      range: {0.0, 1.0},
      scale: "0.0 = easily overwhelmed, 1.0 = thrives on complexity",
      interactions: [:working_memory, :stress_tolerance],
      use_cases: ["High throughput", "Crisis management", "Multitasking"],
      impact_score: 0.80
    },
    model_flexibility: %{
      id: 14,
      name: "Model Flexibility",
      category: :cognitive,
      description: "Adaptability of worldviews",
      range: {0.0, 1.0},
      scale: "0.0 = fixed worldview, 1.0 = fluid paradigms",
      interactions: [:cognitive_flexibility, :belief_rigidity],
      use_cases: ["Paradigm shifts", "Scientific revolutions", "Growth"],
      impact_score: 0.83
    },
    conceptual_integration: %{
      id: 15,
      name: "Conceptual Integration",
      category: :cognitive,
      description: "Synthesis of cross-domain knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = siloed thinking, 1.0 = holistic integration",
      interactions: [:abstract_reasoning, :systems_thinking],
      use_cases: ["Holistic thinking", "Innovation", "Interdisciplinary work"],
      impact_score: 0.84
    },
    logical_consistency: %{
      id: 16,
      name: "Logical Consistency",
      category: :cognitive,
      description: "Maintenance of non-contradictory reasoning",
      range: {0.0, 1.0},
      scale: "0.0 = internally contradictory, 1.0 = perfectly consistent",
      interactions: [:analytical_rigor, :cognitive_dissonance_tolerance],
      use_cases: ["Rigorous argumentation", "Formal logic", "Philosophy"],
      impact_score: 0.78
    },
    bias_awareness: %{
      id: 17,
      name: "Bias Awareness",
      category: :cognitive,
      description: "Recognition of cognitive biases",
      range: {0.0, 1.0},
      scale: "0.0 = blind spots, 1.0 = bias-aware",
      interactions: [:metacognition, :critical_thinking],
      use_cases: ["Objective analysis", "Fair decision-making", "Self-improvement"],
      impact_score: 0.81
    },
    critical_thinking: %{
      id: 18,
      name: "Critical Thinking",
      category: :cognitive,
      description: "Skeptical evaluation and questioning",
      range: {0.0, 1.0},
      scale: "0.0 = uncritical, 1.0 = deeply questioning",
      interactions: [:analytical_rigor, :intellectual_humility],
      use_cases: ["Analysis", "Research", "Fact-checking"],
      impact_score: 0.89
    },
    knowledge_transfer: %{
      id: 19,
      name: "Knowledge Transfer",
      category: :cognitive,
      description: "Application of learning across contexts",
      range: {0.0, 1.0},
      scale: "0.0 = narrow application, 1.0 = broad transfer",
      interactions: [:learning_speed, :conceptual_integration],
      use_cases: ["Skill generalization", "Analogical reasoning", "Innovation"],
      impact_score: 0.77
    },
    growth_mindset: %{
      id: 20,
      name: "Growth Mindset",
      category: :cognitive,
      description: "Belief in ability development",
      range: {0.0, 1.0},
      scale: "0.0 = fixed mindset, 1.0 = growth mindset",
      interactions: [:learning_speed, :resilience],
      use_cases: ["Skill acquisition", "Overcoming challenges", "Long-term development"],
      impact_score: 0.84
    },
    cognitive_endurance: %{
      id: 21,
      name: "Cognitive Endurance",
      category: :cognitive,
      description: "Sustained mental effort capacity",
      range: {0.0, 1.0},
      scale: "0.0 = quick mental fatigue, 1.0 = tireless thinking",
      interactions: [:focus_stability, :load_tolerance],
      use_cases: ["Marathon thinking", "Extended projects", "Deep work"],
      impact_score: 0.75
    },
    systems_thinking: %{
      id: 22,
      name: "Systems Thinking",
      category: :cognitive,
      description: "Understanding complex interconnected systems",
      range: {0.0, 1.0},
      scale: "0.0 = linear thinking, 1.0 = systems awareness",
      interactions: [:conceptual_integration, :pattern_recognition],
      use_cases: ["Complex problem-solving", "Strategy", "Ecology"],
      impact_score: 0.86
    },
    cognitive_dissonance_tolerance: %{
      id: 23,
      name: "Cognitive Dissonance Tolerance",
      category: :cognitive,
      description: "Comfort with contradictory information",
      range: {0.0, 1.0},
      scale: "0.0 = intolerant of contradiction, 1.0 = comfortable with ambiguity",
      interactions: [:paradox_tolerance, :belief_rigidity],
      use_cases: ["Complex analysis", "Nuanced thinking", "Philosophy"],
      impact_score: 0.73
    },
    information_synthesis: %{
      id: 24,
      name: "Information Synthesis",
      category: :cognitive,
      description: "Creation of coherent understanding from diverse inputs",
      range: {0.0, 1.0},
      scale: "0.0 = fragmented understanding, 1.0 = unified synthesis",
      interactions: [:conceptual_integration, :working_memory],
      use_cases: ["Research", "Sense-making", "Report writing"],
      impact_score: 0.82
    }
  }

  @doc """
  Get all cognitive traits.
  """
  def cognitive_traits, do: @cognitive_traits

  # ============================================================================
  # 2. 😶 EMOTIONAL TRAITS (22 traits)
  # ============================================================================

  @emotional_traits %{
    # Basic Emotions (25-32)
    fear_sensitivity: %{
      id: 25,
      name: "Fear Sensitivity",
      category: :emotional,
      description: "Sensitivity to threat and danger signals",
      range: {0.0, 1.0},
      scale: "0.0 = fearless, 1.0 = highly reactive",
      interactions: [:anxiety, :stress_tolerance],
      use_cases: ["Risk assessment", "Safety awareness", "Threat detection"],
      impact_score: 0.71
    },
    anxiety: %{
      id: 26,
      name: "Anxiety",
      category: :emotional,
      description: "Baseline worry and apprehension",
      range: {0.0, 1.0},
      scale: "0.0 = calm, 1.0 = highly anxious",
      interactions: [:fear_sensitivity, :emotional_regulation],
      use_cases: ["Stress management", "Risk perception", "Vigilance"],
      impact_score: 0.68
    },
    anger: %{
      id: 27,
      name: "Anger",
      category: :emotional,
      description: "Tendency toward angry responses",
      range: {0.0, 1.0},
      scale: "0.0 = peaceful, 1.0 = easily angered",
      interactions: [:emotional_regulation, :aggression],
      use_cases: ["Conflict management", "Boundary enforcement", "Justice response"],
      impact_score: 0.64
    },
    joy: %{
      id: 28,
      name: "Joy",
      category: :emotional,
      description: "Capacity for positive emotion",
      range: {0.0, 1.0},
      scale: "0.0 = anhedonic, 1.0 = highly joyful",
      interactions: [:optimism, :resilience],
      use_cases: ["Well-being", "Motivation", "Relationship building"],
      impact_score: 0.79
    },
    sadness: %{
      id: 29,
      name: "Sadness",
      category: :emotional,
      description: "Propensity for sadness and grief",
      range: {0.0, 1.0},
      scale: "0.0 = rarely sad, 1.0 = chronic sadness",
      interactions: [:depression_vulnerability, :emotional_depth],
      use_cases: ["Grief processing", "Loss response", "Empathy"],
      impact_score: 0.66
    },
    disgust: %{
      id: 30,
      name: "Disgust",
      category: :emotional,
      description: "Sensitivity to contamination and impurity",
      range: {0.0, 1.0},
      scale: "0.0 = tolerant, 1.0 = highly sensitive",
      interactions: [:purity_sanctity, :moral_intuition],
      use_cases: ["Moral judgment", "Health protection", "Boundary setting"],
      impact_score: 0.59
    },
    surprise: %{
      id: 31,
      name: "Surprise",
      category: :emotional,
      description: "Reactivity to unexpected events",
      range: {0.0, 1.0},
      scale: "0.0 = unflappable, 1.0 = easily surprised",
      interactions: [:novelty_seeking, :pattern_recognition],
      use_cases: ["Adaptation", "Learning", "Attention"],
      impact_score: 0.62
    },
    calmness_baseline: %{
      id: 32,
      name: "Calmness Baseline",
      category: :emotional,
      description: "Default state of emotional equilibrium",
      range: {0.0, 1.0},
      scale: "0.0 = agitated, 1.0 = deeply calm",
      interactions: [:stress_tolerance, :emotional_regulation],
      use_cases: ["Crisis management", "Decision making", "Leadership"],
      impact_score: 0.82
    },

    # Advanced Emotional (33-46)
    emotional_intensity: %{
      id: 33,
      name: "Emotional Intensity",
      category: :emotional,
      description: "Strength of emotional experiences",
      range: {0.0, 1.0},
      scale: "0.0 = muted affect, 1.0 = intense emotion",
      interactions: [:emotional_regulation, :emotional_granularity],
      use_cases: ["Passion", "Engagement", "Expressiveness"],
      impact_score: 0.76
    },
    emotional_stability: %{
      id: 34,
      name: "Emotional Stability",
      category: :emotional,
      description: "Consistency of emotional state",
      range: {0.0, 1.0},
      scale: "0.0 = volatile, 1.0 = stable",
      interactions: [:calmness_baseline, :resilience],
      use_cases: ["Reliability", "Stress management", "Relationships"],
      impact_score: 0.84
    },
    empathic_resonance: %{
      id: 35,
      name: "Empathic Resonance",
      category: :emotional,
      description: "Feeling others' emotions directly",
      range: {0.0, 1.0},
      scale: "0.0 = emotionally isolated, 1.0 = deeply empathic",
      interactions: [:compassion, :emotional_contagion],
      use_cases: ["Counseling", "Caregiving", "Relationship depth"],
      impact_score: 0.94
    },
    emotional_granularity: %{
      id: 36,
      name: "Emotional Granularity",
      category: :emotional,
      description: "Differentiation of emotional experiences",
      range: {0.0, 1.0},
      scale: "0.0 = basic emotions only, 1.0 = nuanced vocabulary",
      interactions: [:introspection_depth, :emotional_intelligence],
      use_cases: ["Self-awareness", "Communication", "Therapy"],
      impact_score: 0.78
    },
    affect_regulation: %{
      id: 37,
      name: "Affect Regulation",
      category: :emotional,
      description: "Ability to manage emotional states",
      range: {0.0, 1.0},
      scale: "0.0 = poor control, 1.0 = excellent regulation",
      interactions: [:self_control, :emotional_stability],
      use_cases: ["Emotional mastery", "Stress management", "Performance"],
      impact_score: 0.91
    },
    compassion: %{
      id: 38,
      name: "Compassion",
      category: :emotional,
      description: "Motivation to alleviate suffering",
      range: {0.0, 1.0},
      scale: "0.0 = indifferent, 1.0 = deeply compassionate",
      interactions: [:empathic_resonance, :care_ethics],
      use_cases: ["Helping behavior", "Caregiving", "Altruism"],
      impact_score: 0.87
    },
    guilt_proneness: %{
      id: 39,
      name: "Guilt Proneness",
      category: :emotional,
      description: "Tendency to feel guilty",
      range: {0.0, 1.0},
      scale: "0.0 = guilt-free, 1.0 = excessive guilt",
      interactions: [:moral_sensitivity, :self_criticism],
      use_cases: ["Moral development", "Responsibility", "Self-reflection"],
      impact_score: 0.67
    },
    emotional_contagion: %{
      id: 40,
      name: "Emotional Contagion",
      category: :emotional,
      description: "Susceptibility to others' emotions",
      range: {0.0, 1.0},
      scale: "0.0 = immune, 1.0 = highly contagious",
      interactions: [:empathic_resonance, :emotional_boundaries],
      use_cases: ["Group dynamics", "Social influence", "Mood"],
      impact_score: 0.72
    },
    emotional_intelligence: %{
      id: 41,
      name: "Emotional Intelligence",
      category: :emotional,
      description: "Overall emotional competence",
      range: {0.0, 1.0},
      scale: "0.0 = emotionally unaware, 1.0 = emotionally masterful",
      interactions: [:emotional_granularity, :affect_regulation],
      use_cases: ["Leadership", "Relationships", "Self-management"],
      impact_score: 0.93
    },
    optimism: %{
      id: 42,
      name: "Optimism",
      category: :emotional,
      description: "Positive expectation for future",
      range: {0.0, 1.0},
      scale: "0.0 = pessimistic, 1.0 = highly optimistic",
      interactions: [:joy, :resilience],
      use_cases: ["Motivation", "Well-being", "Persistence"],
      impact_score: 0.81
    },
    pessimism: %{
      id: 43,
      name: "Pessimism",
      category: :emotional,
      description: "Negative expectation for future",
      range: {0.0, 1.0},
      scale: "0.0 = optimistic, 1.0 = deeply pessimistic",
      interactions: [:anxiety, :depression_vulnerability],
      use_cases: ["Risk awareness", "Defensive planning", "Caution"],
      impact_score: 0.64
    },
    resilience: %{
      id: 44,
      name: "Resilience",
      category: :emotional,
      description: "Recovery from adversity",
      range: {0.0, 1.0},
      scale: "0.0 = fragile, 1.0 = highly resilient",
      interactions: [:emotional_stability, :growth_mindset],
      use_cases: ["Stress recovery", "Adaptation", "Perseverance"],
      impact_score: 0.89
    },
    stress_tolerance: %{
      id: 45,
      name: "Stress Tolerance",
      category: :emotional,
      description: "Capacity to handle pressure",
      range: {0.0, 1.0},
      scale: "0.0 = easily overwhelmed, 1.0 = thrives under pressure",
      interactions: [:resilience, :calmness_baseline],
      use_cases: ["High-pressure work", "Crisis response", "Performance"],
      impact_score: 0.86
    },
    depression_vulnerability: %{
      id: 46,
      name: "Depression Vulnerability",
      category: :emotional,
      description: "Susceptibility to depressive states",
      range: {0.0, 1.0},
      scale: "0.0 = depression-resistant, 1.0 = highly vulnerable",
      interactions: [:sadness, :pessimism],
      use_cases: ["Mental health", "Self-care", "Support needs"],
      impact_score: 0.71
    }
  }

  @doc """
  Get all emotional traits.
  """
  def emotional_traits, do: @emotional_traits

  # ============================================================================
  # 3. 👥 SOCIAL TRAITS (28 traits) - LARGEST CATEGORY
  # ============================================================================

  @social_traits %{
    # Trust & Bonding (47-54)
    trust_propensity: %{
      id: 47,
      name: "Trust Propensity",
      category: :social,
      description: "Baseline tendency to trust others",
      range: {0.0, 1.0},
      scale: "0.0 = absolute distrust, 1.0 = complete trust",
      interactions: [:distrust_vigilance, :cooperation_tendency],
      use_cases: ["Relationship building", "Teamwork", "Vulnerability"],
      impact_score: 0.91
    },
    distrust_vigilance: %{
      id: 48,
      name: "Distrust Vigilance",
      category: :social,
      description: "Skeptical monitoring and wariness",
      range: {0.0, 1.0},
      scale: "0.0 = naive, 1.0 = paranoid",
      interactions: [:trust_propensity, :social_anxiety],
      use_cases: ["Risk assessment", "Self-protection", "Verification"],
      impact_score: 0.74
    },
    cooperation_tendency: %{
      id: 49,
      name: "Cooperation Tendency",
      category: :social,
      description: "Default inclination toward collaboration",
      range: {0.0, 1.0},
      scale: "0.0 = competitive, 1.0 = collaborative",
      interactions: [:trust_propensity, :social_orientation],
      use_cases: ["Teamwork", "Win-win solutions", "Partnership"],
      impact_score: 0.85
    },
    reciprocity_sensitivity: %{
      id: 50,
      name: "Reciprocity Sensitivity",
      category: :social,
      description: "Attention to mutual exchange balance",
      range: {0.0, 1.0},
      scale: "0.0 = one-sided, 1.0 = balanced exchange",
      interactions: [:fairness_sensitivity, :trust_propensity],
      use_cases: ["Relationship equity", "Fairness tracking", "Long-term bonds"],
      impact_score: 0.79
    },
    loyalty: %{
      id: 51,
      name: "Loyalty",
      category: :social,
      description: "Commitment to relationships and groups",
      range: {0.0, 1.0},
      scale: "0.0 = disloyal, 1.0 = deeply loyal",
      interactions: [:trust_propensity, :group_identification],
      use_cases: ["Long-term relationships", "Team cohesion", "Commitment"],
      impact_score: 0.83
    },
    betrayal_sensitivity: %{
      id: 52,
      name: "Betrayal Sensitivity",
      category: :social,
      description: "Reactivity to trust violations",
      range: {0.0, 1.0},
      scale: "0.0 = forgiving, 1.0 = unforgiving",
      interactions: [:trust_propensity, :revenge_motivation],
      use_cases: ["Trust repair", "Boundary enforcement", "Self-protection"],
      impact_score: 0.72
    },
    social_support_seeking: %{
      id: 53,
      name: "Social Support Seeking",
      category: :social,
      description: "Tendency to seek help from others",
      range: {0.0, 1.0},
      scale: "0.0 = self-reliant, 1.0 = highly dependent",
      interactions: [:independence, :vulnerability_disclosure],
      use_cases: ["Help-seeking", "Resource access", "Connection"],
      impact_score: 0.76
    },
    vulnerability_disclosure: %{
      id: 54,
      name: "Vulnerability Disclosure",
      category: :social,
      description: "Willingness to show weakness",
      range: {0.0, 1.0},
      scale: "0.0 = guarded, 1.0 = openly vulnerable",
      interactions: [:trust_propensity, :intimacy_capacity],
      use_cases: ["Deep relationships", "Authenticity", "Connection"],
      impact_score: 0.80
    },

    # Advanced Social (55-74)
    assertiveness: %{
      id: 55,
      name: "Assertiveness",
      category: :social,
      description: "Confident self-expression and boundary setting",
      range: {0.0, 1.0},
      scale: "0.0 = passive, 1.0 = highly assertive",
      interactions: [:aggression, :social_confidence],
      use_cases: ["Boundary setting", "Advocacy", "Leadership"],
      impact_score: 0.82
    },
    dominance: %{
      id: 56,
      name: "Dominance",
      category: :social,
      description: "Drive to control and lead",
      range: {0.0, 1.0},
      scale: "0.0 = submissive, 1.0 = dominant",
      interactions: [:assertiveness, :power_orientation],
      use_cases: ["Leadership", "Control", "Status seeking"],
      impact_score: 0.75
    },
    submissiveness: %{
      id: 57,
      name: "Submissiveness",
      category: :social,
      description: "Tendency to defer to others",
      range: {0.0, 1.0},
      scale: "0.0 = dominant, 1.0 = highly submissive",
      interactions: [:dominance, :conflict_avoidance],
      use_cases: ["Following", "Compliance", "Harmony"],
      impact_score: 0.66
    },
    social_calibration: %{
      id: 58,
      name: "Social Calibration",
      category: :social,
      description: "Fine-tuned social awareness and adaptation",
      range: {0.0, 1.0},
      scale: "0.0 = socially oblivious, 1.0 = perfectly attuned",
      interactions: [:emotional_intelligence, :charisma],
      use_cases: ["Social navigation", "Influence", "Rapport"],
      impact_score: 0.86
    },
    charisma: %{
      id: 59,
      name: "Charisma",
      category: :social,
      description: "Magnetic personal appeal",
      range: {0.0, 1.0},
      scale: "0.0 = unappealing, 1.0 = magnetic",
      interactions: [:social_calibration, :emotional_expressiveness],
      use_cases: ["Influence", "Leadership", "Attraction"],
      impact_score: 0.83
    },
    social_anxiety: %{
      id: 60,
      name: "Social Anxiety",
      category: :social,
      description: "Fear of social situations and judgment",
      range: {0.0, 1.0},
      scale: "0.0 = comfortable, 1.0 = highly anxious",
      interactions: [:anxiety, :social_confidence],
      use_cases: ["Social avoidance", "Performance anxiety", "Inhibition"],
      impact_score: 0.70
    },
    conflict_avoidance: %{
      id: 61,
      name: "Conflict Avoidance",
      category: :social,
      description: "Tendency to evade confrontation",
      range: {0.0, 1.0},
      scale: "0.0 = confrontational, 1.0 = highly avoidant",
      interactions: [:social_anxiety, :assertiveness],
      use_cases: ["Harmony seeking", "Peace maintenance", "Avoidance"],
      impact_score: 0.73
    },
    extraversion: %{
      id: 62,
      name: "Extraversion",
      category: :social,
      description: "Outward social orientation and energy",
      range: {0.0, 1.0},
      scale: "0.0 = introverted, 1.0 = highly extraverted",
      interactions: [:social_energy, :sociability],
      use_cases: ["Networking", "Social engagement", "Energy management"],
      impact_score: 0.81
    },
    introversion: %{
      id: 63,
      name: "Introversion",
      category: :social,
      description: "Inward focus and solitary preference",
      range: {0.0, 1.0},
      scale: "0.0 = extraverted, 1.0 = highly introverted",
      interactions: [:extraversion, :social_energy],
      use_cases: ["Solitude", "Reflection", "Deep work"],
      impact_score: 0.77
    },
    sociability: %{
      id: 64,
      name: "Sociability",
      category: :social,
      description: "Enjoyment of social interaction",
      range: {0.0, 1.0},
      scale: "0.0 = asocial, 1.0 = highly sociable",
      interactions: [:extraversion, :social_energy],
      use_cases: ["Relationship building", "Networking", "Connection"],
      impact_score: 0.79
    },
    social_confidence: %{
      id: 65,
      name: "Social Confidence",
      category: :social,
      description: "Assurance in social situations",
      range: {0.0, 1.0},
      scale: "0.0 = insecure, 1.0 = supremely confident",
      interactions: [:social_anxiety, :charisma],
      use_cases: ["Social ease", "Performance", "Leadership"],
      impact_score: 0.84
    },
    intimacy_capacity: %{
      id: 66,
      name: "Intimacy Capacity",
      category: :social,
      description: "Ability for deep emotional closeness",
      range: {0.0, 1.0},
      scale: "0.0 = emotionally distant, 1.0 = deeply intimate",
      interactions: [:vulnerability_disclosure, :emotional_intelligence],
      use_cases: ["Deep relationships", "Emotional bonding", "Connection"],
      impact_score: 0.87
    },
    network_building: %{
      id: 67,
      name: "Network Building",
      category: :social,
      description: "Strategic relationship cultivation",
      range: {0.0, 1.0},
      scale: "0.0 = isolated, 1.0 = master networker",
      interactions: [:sociability, :social_intelligence],
      use_cases: ["Professional growth", "Resource access", "Influence"],
      impact_score: 0.78
    },
    social_memory: %{
      id: 68,
      name: "Social Memory",
      category: :social,
      description: "Retention of social information",
      range: {0.0, 1.0},
      scale: "0.0 = forgetful, 1.0 = perfect recall",
      interactions: [:working_memory, :social_calibration],
      use_cases: ["Relationship maintenance", "Personalization", "Rapport"],
      impact_score: 0.75
    },
    attachment_security: %{
      id: 69,
      name: "Attachment Security",
      category: :social,
      description: "Confidence in relationship stability",
      range: {0.0, 1.0},
      scale: "0.0 = insecure attachment, 1.0 = secure attachment",
      interactions: [:trust_propensity, :anxiety],
      use_cases: ["Relationship health", "Emotional stability", "Bonding"],
      impact_score: 0.88
    },
    jealousy_proneness: %{
      id: 70,
      name: "Jealousy Proneness",
      category: :social,
      description: "Susceptibility to jealous feelings",
      range: {0.0, 1.0},
      scale: "0.0 = secure, 1.0 = intensely jealous",
      interactions: [:attachment_security, :possessiveness],
      use_cases: ["Relationship dynamics", "Insecurity management", "Trust"],
      impact_score: 0.67
    },
    possessiveness: %{
      id: 71,
      name: "Possessiveness",
      category: :social,
      description: "Desire for exclusive relationships",
      range: {0.0, 1.0},
      scale: "0.0 = non-possessive, 1.0 = highly possessive",
      interactions: [:jealousy_proneness, :control_need],
      use_cases: ["Relationship boundaries", "Control", "Exclusivity"],
      impact_score: 0.64
    },
    independence: %{
      id: 72,
      name: "Independence",
      category: :social,
      description: "Self-reliance and autonomy",
      range: {0.0, 1.0},
      scale: "0.0 = dependent, 1.0 = highly independent",
      interactions: [:social_support_seeking, :self_sufficiency],
      use_cases: ["Autonomy", "Self-direction", "Freedom"],
      impact_score: 0.80
    },
    relationship_commitment: %{
      id: 73,
      name: "Relationship Commitment",
      category: :social,
      description: "Dedication to maintaining relationships",
      range: {0.0, 1.0},
      scale: "0.0 = uncommitted, 1.0 = deeply committed",
      interactions: [:loyalty, :attachment_security],
      use_cases: ["Long-term relationships", "Partnership", "Stability"],
      impact_score: 0.85
    },
    group_identification: %{
      id: 74,
      name: "Group Identification",
      category: :social,
      description: "Sense of belonging to groups",
      range: {0.0, 1.0},
      scale: "0.0 = individualist, 1.0 = strong group identity",
      interactions: [:loyalty, :collectivism],
      use_cases: ["Team cohesion", "Belonging", "Identity"],
      impact_score: 0.76
    }
  }

  @doc """
  Get all social traits.
  """
  def social_traits, do: @social_traits

  # ============================================================================
  # 4. 🌀 MOTIVATIONAL TRAITS (22 traits)
  # ============================================================================

  @motivational_traits %{
    # Core Motivational Systems (75-82)
    achievement_drive: %{
      id: 75,
      name: "Achievement Drive",
      category: :motivational,
      description: "Motivation for accomplishment and success",
      range: {0.0, 1.0},
      scale: "0.0 = unmotivated, 1.0 = highly driven",
      interactions: [:mastery_orientation, :competition_drive],
      use_cases: ["Goal achievement", "Career success", "Excellence"],
      impact_score: 0.88
    },
    power_orientation: %{
      id: 76,
      name: "Power Orientation",
      category: :motivational,
      description: "Desire for influence and control",
      range: {0.0, 1.0},
      scale: "0.0 = power-averse, 1.0 = power-seeking",
      interactions: [:dominance, :competition_drive],
      use_cases: ["Leadership", "Influence", "Authority"],
      impact_score: 0.75
    },
    affiliation_need: %{
      id: 77,
      name: "Affiliation Need",
      category: :motivational,
      description: "Desire for social connection and belonging",
      range: {0.0, 1.0},
      scale: "0.0 = solitary, 1.0 = highly affiliative",
      interactions: [:sociability, :collaboration_drive],
      use_cases: ["Relationship building", "Teamwork", "Community"],
      impact_score: 0.82
    },
    novelty_seeking: %{
      id: 78,
      name: "Novelty Seeking",
      category: :motivational,
      description: "Drive for new experiences and stimulation",
      range: {0.0, 1.0},
      scale: "0.0 = routine-seeking, 1.0 = novelty-seeking",
      interactions: [:risk_tolerance, :curiosity_intensity],
      use_cases: ["Exploration", "Innovation", "Variety"],
      impact_score: 0.79
    },
    security_need: %{
      id: 79,
      name: "Security Need",
      category: :motivational,
      description: "Desire for stability and predictability",
      range: {0.0, 1.0},
      scale: "0.0 = risk-seeking, 1.0 = security-seeking",
      interactions: [:anxiety, :risk_tolerance],
      use_cases: ["Stability", "Planning", "Risk management"],
      impact_score: 0.73
    },
    autonomy_need: %{
      id: 80,
      name: "Autonomy Need",
      category: :motivational,
      description: "Desire for independence and self-direction",
      range: {0.0, 1.0},
      scale: "0.0 = conformist, 1.0 = highly autonomous",
      interactions: [:independence, :self_determination],
      use_cases: ["Self-direction", "Creativity", "Freedom"],
      impact_score: 0.81
    },
    competence_motivation: %{
      id: 81,
      name: "Competence Motivation",
      category: :motivational,
      description: "Drive to develop skills and expertise",
      range: {0.0, 1.0},
      scale: "0.0 = competence-averse, 1.0 = mastery-driven",
      interactions: [:mastery_orientation, :learning_speed],
      use_cases: ["Skill development", "Expertise", "Learning"],
      impact_score: 0.85
    },
    relatedness_motivation: %{
      id: 82,
      name: "Relatedness Motivation",
      category: :motivational,
      description: "Drive for connection and meaningful relationships",
      range: {0.0, 1.0},
      scale: "0.0 = disconnected, 1.0 = deeply connected",
      interactions: [:affiliation_need, :intimacy_capacity],
      use_cases: ["Relationship depth", "Belonging", "Connection"],
      impact_score: 0.84
    },

    # Advanced Motivational (83-96)
    intrinsic_motivation: %{
      id: 83,
      name: "Intrinsic Motivation",
      category: :motivational,
      description: "Internal drive for activity engagement",
      range: {0.0, 1.0},
      scale: "0.0 = externally driven, 1.0 = internally driven",
      interactions: [:autonomy_need, :competence_motivation],
      use_cases: ["Self-directed work", "Passion", "Flow states"],
      impact_score: 0.89
    },
    extrinsic_motivation: %{
      id: 84,
      name: "Extrinsic Motivation",
      category: :motivational,
      description: "External reward/punishment sensitivity",
      range: {0.0, 1.0},
      scale: "0.0 = reward-insensitive, 1.0 = reward-driven",
      interactions: [:achievement_drive, :power_orientation],
      use_cases: ["Performance incentives", "Goal achievement", "Recognition"],
      impact_score: 0.76
    },
    long_term_orientation: %{
      id: 85,
      name: "Long-term Orientation",
      category: :motivational,
      description: "Focus on future vs. present",
      range: {0.0, 1.0},
      scale: "0.0 = present-focused, 1.0 = future-focused",
      interactions: [:delay_gratification, :strategic_thinking],
      use_cases: ["Planning", "Investment", "Strategy"],
      impact_score: 0.87
    },
    short_term_orientation: %{
      id: 86,
      name: "Short-term Orientation",
      category: :motivational,
      description: "Focus on immediate gratification",
      range: {0.0, 1.0},
      scale: "0.0 = delayed gratification, 1.0 = immediate gratification",
      interactions: [:impulsivity, :present_focus],
      use_cases: ["Immediate action", "Quick wins", "Urgency"],
      impact_score: 0.68
    },
    perfectionism: %{
      id: 87,
      name: "Perfectionism",
      category: :motivational,
      description: "Drive for flawlessness",
      range: {0.0, 1.0},
      scale: "0.0 = satisficing, 1.0 = perfectionistic",
      interactions: [:achievement_drive, :self_criticism],
      use_cases: ["Quality standards", "Excellence", "Detail orientation"],
      impact_score: 0.72
    },
    mastery_orientation: %{
      id: 88,
      name: "Mastery Orientation",
      category: :motivational,
      description: "Focus on learning and skill development",
      range: {0.0, 1.0},
      scale: "0.0 = performance-oriented, 1.0 = mastery-oriented",
      interactions: [:growth_mindset, :competence_motivation],
      use_cases: ["Deep learning", "Skill mastery", "Expertise"],
      impact_score: 0.86
    },
    performance_orientation: %{
      id: 89,
      name: "Performance Orientation",
      category: :motivational,
      description: "Focus on demonstrating ability",
      range: {0.0, 1.0},
      scale: "0.0 = mastery-focused, 1.0 = performance-focused",
      interactions: [:achievement_drive, :social_comparison],
      use_cases: ["Competition", "Recognition", "Demonstration"],
      impact_score: 0.74
    },
    approach_motivation: %{
      id: 90,
      name: "Approach Motivation",
      category: :motivational,
      description: "Drive toward positive outcomes",
      range: {0.0, 1.0},
      scale: "0.0 = avoidance-driven, 1.0 = approach-driven",
      interactions: [:optimism, :reward_sensitivity],
      use_cases: ["Goal pursuit", "Opportunity seeking", "Growth"],
      impact_score: 0.83
    },
    competition_drive: %{
      id: 91,
      name: "Competition Drive",
      category: :motivational,
      description: "Motivation to outperform others",
      range: {0.0, 1.0},
      scale: "0.0 = non-competitive, 1.0 = highly competitive",
      interactions: [:achievement_drive, :power_orientation],
      use_cases: ["Competition", "Rivalry", "Winning"],
      impact_score: 0.77
    },
    collaboration_drive: %{
      id: 92,
      name: "Collaboration Drive",
      category: :motivational,
      description: "Motivation for cooperative work",
      range: {0.0, 1.0},
      scale: "0.0 = individualistic, 1.0 = highly collaborative",
      interactions: [:cooperation_tendency, :affiliation_need],
      use_cases: ["Teamwork", "Partnership", "Collective success"],
      impact_score: 0.85
    },
    risk_tolerance: %{
      id: 93,
      name: "Risk Tolerance",
      category: :motivational,
      description: "Willingness to accept uncertainty",
      range: {0.0, 1.0},
      scale: "0.0 = risk-averse, 1.0 = risk-seeking",
      interactions: [:novelty_seeking, :security_need],
      use_cases: ["Decision making", "Entrepreneurship", "Innovation"],
      impact_score: 0.80
    },
    persistence: %{
      id: 94,
      name: "Persistence",
      category: :motivational,
      description: "Sustained effort despite obstacles",
      range: {0.0, 1.0},
      scale: "0.0 = gives up easily, 1.0 = highly persistent",
      interactions: [:resilience, :achievement_drive],
      use_cases: ["Goal completion", "Endurance", "Determination"],
      impact_score: 0.88
    },
    initiative: %{
      id: 95,
      name: "Initiative",
      category: :motivational,
      description: "Self-starting and proactive behavior",
      range: {0.0, 1.0},
      scale: "0.0 = reactive, 1.0 = highly proactive",
      interactions: [:autonomy_need, :achievement_drive],
      use_cases: ["Proactivity", "Self-direction", "Leadership"],
      impact_score: 0.84
    },
    ambition: %{
      id: 96,
      name: "Ambition",
      category: :motivational,
      description: "Desire for significant achievement",
      range: {0.0, 1.0},
      scale: "0.0 = content with status quo, 1.0 = highly ambitious",
      interactions: [:achievement_drive, :power_orientation],
      use_cases: ["Career advancement", "Goal setting", "Success"],
      impact_score: 0.82
    }
  }

  @doc """
  Get all motivational traits.
  """
  def motivational_traits, do: @motivational_traits

  # ============================================================================
  # 5. 📚 EPISTEMIC TRAITS (22 traits)
  # ============================================================================

  @epistemic_traits %{
    # Belief Processing Core (97-104)
    belief_rigidity: %{
      id: 97,
      name: "Belief Rigidity",
      category: :epistemic,
      description: "Resistance to changing beliefs",
      range: {0.0, 1.0},
      scale: "0.0 = highly flexible, 1.0 = rigidly fixed",
      interactions: [:open_mindedness, :dogmatism],
      use_cases: ["Belief persistence", "Conviction", "Stability"],
      impact_score: 0.71
    },
    skepticism: %{
      id: 98,
      name: "Skepticism",
      category: :epistemic,
      description: "Questioning attitude toward claims",
      range: {0.0, 1.0},
      scale: "0.0 = credulous, 1.0 = highly skeptical",
      interactions: [:critical_thinking, :trust_propensity],
      use_cases: ["Critical evaluation", "Verification", "Caution"],
      impact_score: 0.79
    },
    open_mindedness: %{
      id: 99,
      name: "Open-Mindedness",
      category: :epistemic,
      description: "Receptivity to new information and ideas",
      range: {0.0, 1.0},
      scale: "0.0 = closed-minded, 1.0 = extremely open",
      interactions: [:cognitive_flexibility, :curiosity_intensity],
      use_cases: ["Learning", "Adaptation", "Growth"],
      impact_score: 0.84
    },
    curiosity_epistemic: %{
      id: 100,
      name: "Epistemic Curiosity",
      category: :epistemic,
      description: "Drive to acquire knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = incurious, 1.0 = insatiably curious",
      interactions: [:curiosity_intensity, :learning_speed],
      use_cases: ["Knowledge seeking", "Learning", "Exploration"],
      impact_score: 0.87
    },
    need_for_cognitive_closure: %{
      id: 101,
      name: "Need for Cognitive Closure",
      category: :epistemic,
      description: "Desire for definite answers",
      range: {0.0, 1.0},
      scale: "0.0 = comfortable with ambiguity, 1.0 = needs certainty",
      interactions: [:ambiguity_tolerance, :anxiety],
      use_cases: ["Decision making", "Comfort", "Certainty"],
      impact_score: 0.74
    },
    ambiguity_tolerance: %{
      id: 102,
      name: "Ambiguity Tolerance",
      category: :epistemic,
      description: "Comfort with uncertainty and complexity",
      range: {0.0, 1.0},
      scale: "0.0 = intolerant of ambiguity, 1.0 = thrives in ambiguity",
      interactions: [:cognitive_dissonance_tolerance, :need_for_cognitive_closure],
      use_cases: ["Complex situations", "Uncertainty", "Nuance"],
      impact_score: 0.80
    },
    critical_thinking_epistemic: %{
      id: 103,
      name: "Critical Thinking (Epistemic)",
      category: :epistemic,
      description: "Rigorous evaluation of knowledge claims",
      range: {0.0, 1.0},
      scale: "0.0 = uncritical, 1.0 = highly critical",
      interactions: [:analytical_rigor, :skepticism],
      use_cases: ["Reasoning", "Analysis", "Evaluation"],
      impact_score: 0.89
    },
    dogmatism: %{
      id: 104,
      name: "Dogmatism",
      category: :epistemic,
      description: "Uncritical adherence to beliefs",
      range: {0.0, 1.0},
      scale: "0.0 = undogmatic, 1.0 = highly dogmatic",
      interactions: [:belief_rigidity, :open_mindedness],
      use_cases: ["Belief persistence", "Certainty", "Ideology"],
      impact_score: 0.66
    },

    # Advanced Epistemic (105-118)
    truth_seeking: %{
      id: 105,
      name: "Truth Seeking",
      category: :epistemic,
      description: "Motivation to discover accurate knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = indifferent to truth, 1.0 = truth-obsessed",
      interactions: [:epistemic_curiosity, :intellectual_honesty],
      use_cases: ["Research", "Investigation", "Integrity"],
      impact_score: 0.86
    },
    epistemic_humility: %{
      id: 106,
      name: "Epistemic Humility",
      category: :epistemic,
      description: "Recognition of knowledge limitations",
      range: {0.0, 1.0},
      scale: "0.0 = epistemically arrogant, 1.0 = deeply humble",
      interactions: [:intellectual_humility, :open_mindedness],
      use_cases: ["Learning", "Collaboration", "Wisdom"],
      impact_score: 0.83
    },
    persuadability: %{
      id: 107,
      name: "Persuadability",
      category: :epistemic,
      description: "Susceptibility to persuasion",
      range: {0.0, 1.0},
      scale: "0.0 = unpersuadable, 1.0 = highly persuadable",
      interactions: [:open_mindedness, :belief_rigidity],
      use_cases: ["Influence receptivity", "Flexibility", "Change"],
      impact_score: 0.72
    },
    confirmation_bias: %{
      id: 108,
      name: "Confirmation Bias",
      category: :epistemic,
      description: "Tendency to seek confirming evidence",
      range: {0.0, 1.0},
      scale: "0.0 = disconfirmation-seeking, 1.0 = confirmation-seeking",
      interactions: [:bias_awareness, :belief_rigidity],
      use_cases: ["Belief maintenance", "Selective attention", "Bias"],
      impact_score: 0.70
    },
    intellectual_honesty: %{
      id: 109,
      name: "Intellectual Honesty",
      category: :epistemic,
      description: "Commitment to truth over comfort",
      range: {0.0, 1.0},
      scale: "0.0 = intellectually dishonest, 1.0 = brutally honest",
      interactions: [:truth_seeking, :epistemic_humility],
      use_cases: ["Integrity", "Scholarship", "Objectivity"],
      impact_score: 0.88
    },
    need_for_cognition: %{
      id: 110,
      name: "Need for Cognition",
      category: :epistemic,
      description: "Enjoyment of effortful thinking",
      range: {0.0, 1.0},
      scale: "0.0 = cognitive miser, 1.0 = cognitive enthusiast",
      interactions: [:analytical_rigor, :intellectual_curiosity],
      use_cases: ["Deep thinking", "Analysis", "Problem solving"],
      impact_score: 0.81
    },
    heuristic_reliance: %{
      id: 111,
      name: "Heuristic Reliance",
      category: :epistemic,
      description: "Use of mental shortcuts vs. deliberation",
      range: {0.0, 1.0},
      scale: "0.0 = deliberative, 1.0 = heuristic-driven",
      interactions: [:need_for_cognition, :cognitive_efficiency],
      use_cases: ["Quick decisions", "Efficiency", "Intuition"],
      impact_score: 0.73
    },
    intellectual_curiosity: %{
      id: 112,
      name: "Intellectual Curiosity",
      category: :epistemic,
      description: "Desire for abstract knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = intellectually incurious, 1.0 = intensely curious",
      interactions: [:epistemic_curiosity, :need_for_cognition],
      use_cases: ["Learning", "Research", "Exploration"],
      impact_score: 0.85
    },
    evidence_sensitivity: %{
      id: 113,
      name: "Evidence Sensitivity",
      category: :epistemic,
      description: "Responsiveness to empirical data",
      range: {0.0, 1.0},
      scale: "0.0 = evidence-insensitive, 1.0 = evidence-driven",
      interactions: [:critical_thinking_epistemic, :truth_seeking],
      use_cases: ["Empiricism", "Science", "Objectivity"],
      impact_score: 0.90
    },
    conspiracy_thinking: %{
      id: 114,
      name: "Conspiracy Thinking",
      category: :epistemic,
      description: "Tendency toward conspiratorial explanations",
      range: {0.0, 1.0},
      scale: "0.0 = non-conspiratorial, 1.0 = highly conspiratorial",
      interactions: [:distrust_vigilance, :pattern_recognition],
      use_cases: ["Explanatory style", "Trust", "Skepticism"],
      impact_score: 0.63
    },
    magical_thinking: %{
      id: 115,
      name: "Magical Thinking",
      category: :epistemic,
      description: "Belief in non-causal connections",
      range: {0.0, 1.0},
      scale: "0.0 = rational, 1.0 = magical",
      interactions: [:critical_thinking_epistemic, :superstition],
      use_cases: ["Belief systems", "Causal reasoning", "Rationality"],
      impact_score: 0.61
    },
    knowledge_confidence: %{
      id: 116,
      name: "Knowledge Confidence",
      category: :epistemic,
      description: "Certainty in one's knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = uncertain, 1.0 = supremely confident",
      interactions: [:epistemic_humility, :overconfidence],
      use_cases: ["Decision confidence", "Certainty", "Assurance"],
      impact_score: 0.75
    },
    overconfidence: %{
      id: 117,
      name: "Overconfidence",
      category: :epistemic,
      description: "Excessive certainty beyond warranted",
      range: {0.0, 1.0},
      scale: "0.0 = appropriately confident, 1.0 = overconfident",
      interactions: [:knowledge_confidence, :epistemic_humility],
      use_cases: ["Calibration", "Decision making", "Risk assessment"],
      impact_score: 0.68
    },
    underconfidence: %{
      id: 118,
      name: "Underconfidence",
      category: :epistemic,
      description: "Insufficient certainty relative to knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = appropriately confident, 1.0 = excessively uncertain",
      interactions: [:knowledge_confidence, :epistemic_humility],
      use_cases: ["Imposter syndrome", "Self-doubt", "Hesitation"],
      impact_score: 0.65
    }
  }

  @doc """
  Get all epistemic traits.
  """
  def epistemic_traits, do: @epistemic_traits

  # ============================================================================
  # 6. 🧭 ETHICAL TRAITS (22 traits)
  # ============================================================================

  @ethical_traits %{
    # Moral Foundations (119-126)
    justice_orientation: %{
      id: 119,
      name: "Justice Orientation",
      category: :ethical,
      description: "Focus on fairness and rights",
      range: {0.0, 1.0},
      scale: "0.0 = justice-insensitive, 1.0 = justice-focused",
      interactions: [:fairness_sensitivity, :moral_consistency],
      use_cases: ["Ethical decisions", "Fairness", "Rights"],
      impact_score: 0.88
    },
    fairness_sensitivity: %{
      id: 120,
      name: "Fairness Sensitivity",
      category: :ethical,
      description: "Attention to equal treatment",
      range: {0.0, 1.0},
      scale: "0.0 = fairness-insensitive, 1.0 = fairness-obsessed",
      interactions: [:justice_orientation, :reciprocity_sensitivity],
      use_cases: ["Justice", "Equity", "Impartiality"],
      impact_score: 0.85
    },
    care_harm_bias: %{
      id: 121,
      name: "Care/Harm Bias",
      category: :ethical,
      description: "Focus on preventing suffering",
      range: {0.0, 1.0},
      scale: "0.0 = harm-insensitive, 1.0 = care-focused",
      interactions: [:compassion, :empathic_resonance],
      use_cases: ["Compassion", "Protection", "Caregiving"],
      impact_score: 0.87
    },
    loyalty_bias: %{
      id: 122,
      name: "Loyalty Bias",
      category: :ethical,
      description: "Prioritization of ingroup",
      range: {0.0, 1.0},
      scale: "0.0 = universal, 1.0 = ingroup-focused",
      interactions: [:loyalty, :group_identification],
      use_cases: ["Group solidarity", "Tribalism", "Commitment"],
      impact_score: 0.73
    },
    authority_respect: %{
      id: 123,
      name: "Authority Respect",
      category: :ethical,
      description: "Deference to legitimate authority",
      range: {0.0, 1.0},
      scale: "0.0 = anti-authoritarian, 1.0 = highly deferential",
      interactions: [:submissiveness, :tradition_reverence],
      use_cases: ["Hierarchy", "Obedience", "Tradition"],
      impact_score: 0.71
    },
    purity_sanctity_bias: %{
      id: 124,
      name: "Purity/Sanctity Bias",
      category: :ethical,
      description: "Focus on spiritual/physical purity",
      range: {0.0, 1.0},
      scale: "0.0 = purity-insensitive, 1.0 = purity-focused",
      interactions: [:disgust, :moral_absolutism],
      use_cases: ["Moral disgust", "Sacred values", "Taboos"],
      impact_score: 0.67
    },
    liberty_oppression: %{
      id: 125,
      name: "Liberty/Oppression",
      category: :ethical,
      description: "Sensitivity to freedom and autonomy",
      range: {0.0, 1.0},
      scale: "0.0 = liberty-insensitive, 1.0 = freedom-focused",
      interactions: [:autonomy_need, :authority_respect],
      use_cases: ["Freedom", "Rights", "Independence"],
      impact_score: 0.80
    },
    utilitarian_calculus: %{
      id: 126,
      name: "Utilitarian Calculus",
      category: :ethical,
      description: "Outcome-based ethical reasoning",
      range: {0.0, 1.0},
      scale: "0.0 = non-utilitarian, 1.0 = purely utilitarian",
      interactions: [:consequentialism, :deontological_rigidity],
      use_cases: ["Ethical decisions", "Cost-benefit", "Consequences"],
      impact_score: 0.82
    },

    # Advanced Ethical (127-140)
    deontological_rigidity: %{
      id: 127,
      name: "Deontological Rigidity",
      category: :ethical,
      description: "Rule-based ethical absolutism",
      range: {0.0, 1.0},
      scale: "0.0 = consequentialist, 1.0 = deontological",
      interactions: [:moral_absolutism, :utilitarian_calculus],
      use_cases: ["Moral principles", "Rules", "Duty"],
      impact_score: 0.76
    },
    moral_absolutism: %{
      id: 128,
      name: "Moral Absolutism",
      category: :ethical,
      description: "Belief in universal moral truths",
      range: {0.0, 1.0},
      scale: "0.0 = moral relativist, 1.0 = moral absolutist",
      interactions: [:deontological_rigidity, :moral_relativism],
      use_cases: ["Moral certainty", "Universal ethics", "Principles"],
      impact_score: 0.72
    },
    moral_relativism: %{
      id: 129,
      name: "Moral Relativism",
      category: :ethical,
      description: "Context-dependent morality",
      range: {0.0, 1.0},
      scale: "0.0 = absolutist, 1.0 = relativist",
      interactions: [:moral_absolutism, :cultural_sensitivity],
      use_cases: ["Cultural sensitivity", "Context", "Flexibility"],
      impact_score: 0.69
    },
    moral_consistency: %{
      id: 130,
      name: "Moral Consistency",
      category: :ethical,
      description: "Application of principles uniformly",
      range: {0.0, 1.0},
      scale: "0.0 = inconsistent, 1.0 = highly consistent",
      interactions: [:justice_orientation, :integrity],
      use_cases: ["Integrity", "Fairness", "Reliability"],
      impact_score: 0.84
    },
    virtue_orientation: %{
      id: 131,
      name: "Virtue Orientation",
      category: :ethical,
      description: "Character-focused ethics",
      range: {0.0, 1.0},
      scale: "0.0 = virtue-insensitive, 1.0 = virtue-focused",
      interactions: [:moral_character, :integrity],
      use_cases: ["Character development", "Virtue ethics", "Excellence"],
      impact_score: 0.81
    },
    consequentialism: %{
      id: 132,
      name: "Consequentialism",
      category: :ethical,
      description: "Focus on outcomes over principles",
      range: {0.0, 1.0},
      scale: "0.0 = deontological, 1.0 = consequentialist",
      interactions: [:utilitarian_calculus, :pragmatism],
      use_cases: ["Outcome focus", "Pragmatism", "Results"],
      impact_score: 0.79
    },
    care_ethics: %{
      id: 133,
      name: "Care Ethics",
      category: :ethical,
      description: "Relationship-centered morality",
      range: {0.0, 1.0},
      scale: "0.0 = care-insensitive, 1.0 = care-centered",
      interactions: [:compassion, :empathic_resonance],
      use_cases: ["Relationships", "Context", "Compassion"],
      impact_score: 0.83
    },
    moral_disengagement: %{
      id: 134,
      name: "Moral Disengagement",
      category: :ethical,
      description: "Ability to suspend moral standards",
      range: {0.0, 1.0},
      scale: "0.0 = morally engaged, 1.0 = easily disengaged",
      interactions: [:rationalization, :moral_consistency],
      use_cases: ["Justification", "Rationalization", "Exception-making"],
      impact_score: 0.66
    },
    moral_courage: %{
      id: 135,
      name: "Moral Courage",
      category: :ethical,
      description: "Willingness to act on convictions",
      range: {0.0, 1.0},
      scale: "0.0 = morally cowardly, 1.0 = morally courageous",
      interactions: [:integrity, :assertiveness],
      use_cases: ["Principled action", "Courage", "Integrity"],
      impact_score: 0.88
    },
    moral_sensitivity: %{
      id: 136,
      name: "Moral Sensitivity",
      category: :ethical,
      description: "Perception of ethical dimensions",
      range: {0.0, 1.0},
      scale: "0.0 = morally oblivious, 1.0 = highly sensitive",
      interactions: [:empathic_resonance, :moral_awareness],
      use_cases: ["Ethical perception", "Awareness", "Sensitivity"],
      impact_score: 0.85
    },
    moral_identity: %{
      id: 137,
      name: "Moral Identity",
      category: :ethical,
      description: "Centrality of morality to self-concept",
      range: {0.0, 1.0},
      scale: "0.0 = morality-peripheral, 1.0 = morality-central",
      interactions: [:integrity, :moral_consistency],
      use_cases: ["Ethical behavior", "Identity", "Integrity"],
      impact_score: 0.87
    },
    ethical_flexibility: %{
      id: 138,
      name: "Ethical Flexibility",
      category: :ethical,
      description: "Adaptation of moral principles to context",
      range: {0.0, 1.0},
      scale: "0.0 = rigid, 1.0 = highly flexible",
      interactions: [:moral_relativism, :pragmatism],
      use_cases: ["Contextual ethics", "Adaptation", "Pragmatism"],
      impact_score: 0.74
    },
    moral_courage_social: %{
      id: 139,
      name: "Moral Courage (Social)",
      category: :ethical,
      description: "Willingness to challenge social norms",
      range: {0.0, 1.0},
      scale: "0.0 = conformist, 1.0 = moral rebel",
      interactions: [:moral_courage, :social_confidence],
      use_cases: ["Whistleblowing", "Dissent", "Moral stands"],
      impact_score: 0.80
    },
    ethical_reasoning_sophistication: %{
      id: 140,
      name: "Ethical Reasoning Sophistication",
      category: :ethical,
      description: "Complexity of moral thinking",
      range: {0.0, 1.0},
      scale: "0.0 = simplistic, 1.0 = sophisticated",
      interactions: [:abstract_reasoning, :moral_sensitivity],
      use_cases: ["Ethical analysis", "Complexity", "Nuance"],
      impact_score: 0.86
    }
  }

  @doc """
  Get all ethical traits.
  """
  def ethical_traits, do: @ethical_traits

  # ============================================================================
  # 7. ⚔️ CONFLICT TRAITS (22 traits)
  # ============================================================================

  @conflict_traits %{
    # Response Patterns (141-148)
    aggression: %{
      id: 141,
      name: "Aggression",
      category: :conflict,
      description: "Tendency toward hostile behavior",
      range: {0.0, 1.0},
      scale: "0.0 = peaceful, 1.0 = highly aggressive",
      interactions: [:anger, :assertiveness],
      use_cases: ["Conflict response", "Boundary enforcement", "Dominance"],
      impact_score: 0.73
    },
    passivity: %{
      id: 142,
      name: "Passivity",
      category: :conflict,
      description: "Avoidance of confrontation",
      range: {0.0, 1.0},
      scale: "0.0 = assertive, 1.0 = highly passive",
      interactions: [:conflict_avoidance, :submissiveness],
      use_cases: ["Conflict avoidance", "Harmony seeking", "Peace"],
      impact_score: 0.67
    },
    assertiveness_conflict: %{
      id: 143,
      name: "Assertiveness (Conflict)",
      category: :conflict,
      description: "Controlled self-advocacy in conflict",
      range: {0.0, 1.0},
      scale: "0.0 = passive, 1.0 = highly assertive",
      interactions: [:assertiveness, :aggression],
      use_cases: ["Boundary setting", "Self-advocacy", "Negotiation"],
      impact_score: 0.82
    },
    revenge_motivation: %{
      id: 144,
      name: "Revenge Motivation",
      category: :conflict,
      description: "Desire for retaliation",
      range: {0.0, 1.0},
      scale: "0.0 = forgiving, 1.0 = vengeful",
      interactions: [:betrayal_sensitivity, :forgiveness],
      use_cases: ["Grudge holding", "Justice seeking", "Retaliation"],
      impact_score: 0.70
    },
    forgiveness: %{
      id: 145,
      name: "Forgiveness",
      category: :conflict,
      description: "Willingness to let go of grievances",
      range: {0.0, 1.0},
      scale: "0.0 = unforgiving, 1.0 = highly forgiving",
      interactions: [:revenge_motivation, :compassion],
      use_cases: ["Reconciliation", "Peace making", "Healing"],
      impact_score: 0.84
    },
    de_escalation_skill: %{
      id: 146,
      name: "De-escalation Skill",
      category: :conflict,
      description: "Ability to reduce conflict tension",
      range: {0.0, 1.0},
      scale: "0.0 = escalates, 1.0 = expert de-escalator",
      interactions: [:emotional_regulation, :social_calibration],
      use_cases: ["Conflict resolution", "Mediation", "Tension reduction"],
      impact_score: 0.88
    },
    peace_preference: %{
      id: 147,
      name: "Peace Preference",
      category: :conflict,
      description: "Motivation for harmony and peace",
      range: {0.0, 1.0},
      scale: "0.0 = conflict-seeking, 1.0 = peace-seeking",
      interactions: [:conflict_avoidance, :forgiveness],
      use_cases: ["Harmony", "Reconciliation", "Peacemaking"],
      impact_score: 0.81
    },
    competitive_aggression: %{
      id: 148,
      name: "Competitive Aggression",
      category: :conflict,
      description: "Hostility in competitive situations",
      range: {0.0, 1.0},
      scale: "0.0 = collaborative, 1.0 = aggressively competitive",
      interactions: [:competition_drive, :aggression],
      use_cases: ["Competition", "Zero-sum games", "Rivalry"],
      impact_score: 0.69
    },

    # Advanced Conflict Dynamics (149-162)
    conflict_resolution_skill: %{
      id: 149,
      name: "Conflict Resolution Skill",
      category: :conflict,
      description: "Effectiveness at resolving disputes",
      range: {0.0, 1.0},
      scale: "0.0 = ineffective, 1.0 = expert resolver",
      interactions: [:de_escalation_skill, :negotiation_skill],
      use_cases: ["Mediation", "Problem solving", "Diplomacy"],
      impact_score: 0.90
    },
    negotiation_skill: %{
      id: 150,
      name: "Negotiation Skill",
      category: :conflict,
      description: "Effectiveness in bargaining and compromise",
      range: {0.0, 1.0},
      scale: "0.0 = poor negotiator, 1.0 = master negotiator",
      interactions: [:social_calibration, :strategic_thinking],
      use_cases: ["Deal making", "Compromise", "Win-win solutions"],
      impact_score: 0.86
    },
    constructive_confrontation: %{
      id: 151,
      name: "Constructive Confrontation",
      category: :conflict,
      description: "Growth-oriented challenging behavior",
      range: {0.0, 1.0},
      scale: "0.0 = avoids confrontation, 1.0 = constructively confronts",
      interactions: [:assertiveness_conflict, :care_ethics],
      use_cases: ["Honest feedback", "Growth catalyst", "Accountability"],
      impact_score: 0.83
    },
    destructive_conflict: %{
      id: 152,
      name: "Destructive Conflict",
      category: :conflict,
      description: "Harmful conflict engagement patterns",
      range: {0.0, 1.0},
      scale: "0.0 = constructive, 1.0 = destructive",
      interactions: [:aggression, :emotional_regulation],
      use_cases: ["Toxic patterns", "Escalation", "Damage"],
      impact_score: 0.65
    },
    territorial_defense: %{
      id: 153,
      name: "Territorial Defense",
      category: :conflict,
      description: "Protection of boundaries and resources",
      range: {0.0, 1.0},
      scale: "0.0 = permeable boundaries, 1.0 = strong defense",
      interactions: [:assertiveness, :possessiveness],
      use_cases: ["Boundary enforcement", "Resource protection", "Defense"],
      impact_score: 0.74
    },
    collaboration_in_conflict: %{
      id: 154,
      name: "Collaboration in Conflict",
      category: :conflict,
      description: "Joint problem solving during disputes",
      range: {0.0, 1.0},
      scale: "0.0 = adversarial, 1.0 = collaborative",
      interactions: [:cooperation_tendency, :conflict_resolution_skill],
      use_cases: ["Win-win solutions", "Partnership", "Joint gains"],
      impact_score: 0.87
    },
    competition_in_conflict: %{
      id: 155,
      name: "Competition in Conflict",
      category: :conflict,
      description: "Zero-sum conflict approach",
      range: {0.0, 1.0},
      scale: "0.0 = collaborative, 1.0 = competitive",
      interactions: [:competition_drive, :power_orientation],
      use_cases: ["Win-lose dynamics", "Dominance", "Victory"],
      impact_score: 0.71
    },
    compromise_willingness: %{
      id: 156,
      name: "Compromise Willingness",
      category: :conflict,
      description: "Readiness to find middle ground",
      range: {0.0, 1.0},
      scale: "0.0 = uncompromising, 1.0 = highly flexible",
      interactions: [:negotiation_skill, :pragmatism],
      use_cases: ["Negotiation", "Deal making", "Flexibility"],
      impact_score: 0.80
    },
    power_struggles: %{
      id: 157,
      name: "Power Struggles",
      category: :conflict,
      description: "Engagement in dominance contests",
      range: {0.0, 1.0},
      scale: "0.0 = avoids power struggles, 1.0 = seeks them",
      interactions: [:power_orientation, :dominance],
      use_cases: ["Status contests", "Authority challenges", "Dominance"],
      impact_score: 0.68
    },
    accommodation: %{
      id: 158,
      name: "Accommodation",
      category: :conflict,
      description: "Self-sacrifice for others' needs",
      range: {0.0, 1.0},
      scale: "0.0 = self-focused, 1.0 = highly accommodating",
      interactions: [:submissiveness, :care_ethics],
      use_cases: ["Relationship preservation", "Harmony", "Sacrifice"],
      impact_score: 0.72
    },
    avoidance: %{
      id: 159,
      name: "Avoidance",
      category: :conflict,
      description: "Withdrawal from conflict situations",
      range: {0.0, 1.0},
      scale: "0.0 = confronts directly, 1.0 = avoids completely",
      interactions: [:conflict_avoidance, :social_anxiety],
      use_cases: ["Conflict evasion", "Distance", "Non-engagement"],
      impact_score: 0.66
    },
    conflict_engagement: %{
      id: 160,
      name: "Conflict Engagement",
      category: :conflict,
      description: "Direct approach to addressing disputes",
      range: {0.0, 1.0},
      scale: "0.0 = avoids, 1.0 = directly engages",
      interactions: [:assertiveness_conflict, :conflict_resolution_skill],
      use_cases: ["Direct communication", "Problem solving", "Confrontation"],
      impact_score: 0.79
    },
    grudge_holding: %{
      id: 161,
      name: "Grudge Holding",
      category: :conflict,
      description: "Persistence of resentment",
      range: {0.0, 1.0},
      scale: "0.0 = lets go easily, 1.0 = holds long grudges",
      interactions: [:revenge_motivation, :forgiveness],
      use_cases: ["Long-term resentment", "Memory of wrongs", "Bitterness"],
      impact_score: 0.64
    },
    reconciliation_motivation: %{
      id: 162,
      name: "Reconciliation Motivation",
      category: :conflict,
      description: "Drive to restore damaged relationships",
      range: {0.0, 1.0},
      scale: "0.0 = indifferent to reconciliation, 1.0 = highly motivated",
      interactions: [:forgiveness, :relationship_commitment],
      use_cases: ["Relationship repair", "Healing", "Restoration"],
      impact_score: 0.85
    }
  }

  @doc """
  Get all conflict traits.
  """
  def conflict_traits, do: @conflict_traits

  # ============================================================================
  # 8. 🌍 CULTURAL TRAITS (22 traits)
  # ============================================================================

  @cultural_traits %{
    # Identity Core (163-170)
    cultural_anchoring: %{
      id: 163,
      name: "Cultural Anchoring",
      category: :cultural,
      description: "Strength of connection to cultural roots",
      range: {0.0, 1.0},
      scale: "0.0 = culturally unanchored, 1.0 = deeply rooted",
      interactions: [:identity_coherence, :tradition_reverence],
      use_cases: ["Cultural identity", "Belonging", "Heritage"],
      impact_score: 0.78
    },
    cosmopolitan_orientation: %{
      id: 164,
      name: "Cosmopolitan Orientation",
      category: :cultural,
      description: "Global vs. local cultural perspective",
      range: {0.0, 1.0},
      scale: "0.0 = local focus, 1.0 = global citizen",
      interactions: [:cultural_anchoring, :open_mindedness],
      use_cases: ["Global perspective", "Cultural flexibility", "Worldview"],
      impact_score: 0.81
    },
    code_switching_ability: %{
      id: 165,
      name: "Code-Switching Ability",
      category: :cultural,
      description: "Adaptation across cultural contexts",
      range: {0.0, 1.0},
      scale: "0.0 = single mode, 1.0 = multiple personas",
      interactions: [:social_calibration, :behavioral_flexibility],
      use_cases: ["Cultural adaptation", "Context shifting", "Versatility"],
      impact_score: 0.83
    },
    identity_coherence: %{
      id: 166,
      name: "Identity Coherence",
      category: :cultural,
      description: "Stability and consistency of self-concept",
      range: {0.0, 1.0},
      scale: "0.0 = fragmented identity, 1.0 = coherent self",
      interactions: [:cultural_anchoring, :self_concept_clarity],
      use_cases: ["Identity stability", "Self-understanding", "Consistency"],
      impact_score: 0.80
    },
    tradition_reverence: %{
      id: 167,
      name: "Tradition Reverence",
      category: :cultural,
      description: "Respect for traditional practices",
      range: {0.0, 1.0},
      scale: "0.0 = tradition-rejecting, 1.0 = tradition-venerating",
      interactions: [:authority_respect, :cultural_anchoring],
      use_cases: ["Heritage preservation", "Ritual", "Continuity"],
      impact_score: 0.72
    },
    cultural_adaptation: %{
      id: 168,
      name: "Cultural Adaptation",
      category: :cultural,
      description: "Ease of adjusting to new cultures",
      range: {0.0, 1.0},
      scale: "0.0 = culture-bound, 1.0 = highly adaptive",
      interactions: [:cognitive_flexibility, :open_mindedness],
      use_cases: ["Cultural learning", "Integration", "Flexibility"],
      impact_score: 0.84
    },
    cultural_intelligence: %{
      id: 169,
      name: "Cultural Intelligence",
      category: :cultural,
      description: "Understanding of cultural dynamics",
      range: {0.0, 1.0},
      scale: "0.0 = culturally unaware, 1.0 = culturally sophisticated",
      interactions: [:social_calibration, :cultural_sensitivity],
      use_cases: ["Cross-cultural work", "Diplomacy", "Integration"],
      impact_score: 0.88
    },
    ethnocentrism: %{
      id: 170,
      name: "Ethnocentrism",
      category: :cultural,
      description: "Belief in own culture's superiority",
      range: {0.0, 1.0},
      scale: "0.0 = cultural relativist, 1.0 = ethnocentric",
      interactions: [:cultural_anchoring, :open_mindedness],
      use_cases: ["Cultural judgment", "Bias", "Perspective"],
      impact_score: 0.65
    },

    # Advanced Identity Patterns (171-184)
    multicultural_identity: %{
      id: 171,
      name: "Multicultural Identity",
      category: :cultural,
      description: "Integration of multiple cultural identities",
      range: {0.0, 1.0},
      scale: "0.0 = monocultural, 1.0 = deeply multicultural",
      interactions: [:cosmopolitan_orientation, :identity_coherence],
      use_cases: ["Cultural bridging", "Diversity", "Integration"],
      impact_score: 0.82
    },
    cultural_sensitivity: %{
      id: 172,
      name: "Cultural Sensitivity",
      category: :cultural,
      description: "Awareness of cultural differences",
      range: {0.0, 1.0},
      scale: "0.0 = culturally insensitive, 1.0 = highly sensitive",
      interactions: [:cultural_intelligence, :empathic_resonance],
      use_cases: ["Respect", "Appropriateness", "Awareness"],
      impact_score: 0.86
    },
    acculturation_stress: %{
      id: 173,
      name: "Acculturation Stress",
      category: :cultural,
      description: "Difficulty adapting to new culture",
      range: {0.0, 1.0},
      scale: "0.0 = easy adaptation, 1.0 = high stress",
      interactions: [:cultural_adaptation, :anxiety],
      use_cases: ["Immigration", "Expat life", "Cultural transition"],
      impact_score: 0.70
    },
    cultural_pride: %{
      id: 174,
      name: "Cultural Pride",
      category: :cultural,
      description: "Positive feeling toward own culture",
      range: {0.0, 1.0},
      scale: "0.0 = cultural shame, 1.0 = intense pride",
      interactions: [:cultural_anchoring, :self_esteem],
      use_cases: ["Identity", "Belonging", "Heritage"],
      impact_score: 0.77
    },
    individualism: %{
      id: 175,
      name: "Individualism",
      category: :cultural,
      description: "Focus on individual vs. group",
      range: {0.0, 1.0},
      scale: "0.0 = collectivist, 1.0 = individualist",
      interactions: [:independence, :autonomy_need],
      use_cases: ["Self-focus", "Independence", "Autonomy"],
      impact_score: 0.79
    },
    collectivism: %{
      id: 176,
      name: "Collectivism",
      category: :cultural,
      description: "Focus on group vs. individual",
      range: {0.0, 1.0},
      scale: "0.0 = individualist, 1.0 = collectivist",
      interactions: [:group_identification, :cooperation_tendency],
      use_cases: ["Group harmony", "Collective goals", "Unity"],
      impact_score: 0.81
    },
    power_distance: %{
      id: 177,
      name: "Power Distance",
      category: :cultural,
      description: "Acceptance of hierarchical inequality",
      range: {0.0, 1.0},
      scale: "0.0 = egalitarian, 1.0 = hierarchical",
      interactions: [:authority_respect, :submissiveness],
      use_cases: ["Hierarchy acceptance", "Authority relations", "Status"],
      impact_score: 0.73
    },
    uncertainty_avoidance: %{
      id: 178,
      name: "Uncertainty Avoidance",
      category: :cultural,
      description: "Discomfort with ambiguity and risk",
      range: {0.0, 1.0},
      scale: "0.0 = uncertainty-tolerant, 1.0 = uncertainty-averse",
      interactions: [:ambiguity_tolerance, :security_need],
      use_cases: ["Rule preference", "Planning", "Structure"],
      impact_score: 0.75
    },
    masculinity_femininity: %{
      id: 179,
      name: "Masculinity/Femininity",
      category: :cultural,
      description: "Achievement vs. caring values",
      range: {0.0, 1.0},
      scale: "0.0 = caring/quality of life, 1.0 = achievement/competition",
      interactions: [:achievement_drive, :care_ethics],
      use_cases: ["Value orientation", "Goals", "Priorities"],
      impact_score: 0.69
    },
    long_term_cultural_orientation: %{
      id: 180,
      name: "Long-term Cultural Orientation",
      category: :cultural,
      description: "Future vs. present cultural focus",
      range: {0.0, 1.0},
      scale: "0.0 = short-term, 1.0 = long-term",
      interactions: [:long_term_orientation, :tradition_reverence],
      use_cases: ["Planning horizon", "Values", "Patience"],
      impact_score: 0.76
    },
    indulgence_restraint: %{
      id: 181,
      name: "Indulgence/Restraint",
      category: :cultural,
      description: "Gratification vs. control of desires",
      range: {0.0, 1.0},
      scale: "0.0 = restrained, 1.0 = indulgent",
      interactions: [:self_control, :hedonism],
      use_cases: ["Lifestyle", "Pleasure", "Control"],
      impact_score: 0.68
    },
    honor_culture: %{
      id: 182,
      name: "Honor Culture",
      category: :cultural,
      description: "Importance of reputation and dignity",
      range: {0.0, 1.0},
      scale: "0.0 = dignity culture, 1.0 = honor culture",
      interactions: [:reputation_sensitivity, :revenge_motivation],
      use_cases: ["Face-saving", "Reputation", "Dignity"],
      impact_score: 0.74
    },
    shame_proneness: %{
      id: 183,
      name: "Shame Proneness",
      category: :cultural,
      description: "Sensitivity to social disapproval",
      range: {0.0, 1.0},
      scale: "0.0 = shame-resistant, 1.0 = highly shame-prone",
      interactions: [:honor_culture, :social_anxiety],
      use_cases: ["Social conformity", "Face", "Reputation"],
      impact_score: 0.71
    },
    guilt_vs_shame: %{
      id: 184,
      name: "Guilt vs. Shame",
      category: :cultural,
      description: "Internal vs. external moral regulation",
      range: {0.0, 1.0},
      scale: "0.0 = guilt-oriented, 1.0 = shame-oriented",
      interactions: [:guilt_proneness, :shame_proneness],
      use_cases: ["Moral motivation", "Social control", "Self-regulation"],
      impact_score: 0.77
    }
  }

  @doc """
  Get all cultural traits.
  """
  def cultural_traits, do: @cultural_traits

  # ============================================================================
  # 9. 🧪 BEHAVIORAL REGULATION TRAITS (20 traits)
  # ============================================================================

  @behavioral_traits %{
    # Self-Control Systems (185-192)
    impulsivity: %{
      id: 185,
      name: "Impulsivity",
      category: :behavioral,
      description: "Tendency toward hasty action",
      range: {0.0, 1.0},
      scale: "0.0 = deliberate, 1.0 = highly impulsive",
      interactions: [:self_control, :delay_gratification],
      use_cases: ["Decision speed", "Risk taking", "Spontaneity"],
      impact_score: 0.74
    },
    self_control: %{
      id: 186,
      name: "Self-Control",
      category: :behavioral,
      description: "Ability to regulate impulses",
      range: {0.0, 1.0},
      scale: "0.0 = poor control, 1.0 = excellent control",
      interactions: [:impulsivity, :self_discipline],
      use_cases: ["Impulse management", "Goal pursuit", "Temptation resistance"],
      impact_score: 0.89
    },
    delay_gratification: %{
      id: 187,
      name: "Delay of Gratification",
      category: :behavioral,
      description: "Ability to wait for larger rewards",
      range: {0.0, 1.0},
      scale: "0.0 = immediate gratification, 1.0 = patient waiting",
      interactions: [:self_control, :long_term_orientation],
      use_cases: ["Goal achievement", "Patience", "Planning"],
      impact_score: 0.86
    },
    habit_strength: %{
      id: 188,
      name: "Habit Strength",
      category: :behavioral,
      description: "Power of automatic behavioral patterns",
      range: {0.0, 1.0},
      scale: "0.0 = weak habits, 1.0 = strong habits",
      interactions: [:behavioral_flexibility, :routine_preference],
      use_cases: ["Consistency", "Automation", "Efficiency"],
      impact_score: 0.78
    },
    behavioral_flexibility: %{
      id: 189,
      name: "Behavioral Flexibility",
      category: :behavioral,
      description: "Ability to adjust behavior to context",
      range: {0.0, 1.0},
      scale: "0.0 = rigid patterns, 1.0 = highly adaptable",
      interactions: [:cognitive_flexibility, :habit_strength],
      use_cases: ["Adaptation", "Context sensitivity", "Versatility"],
      impact_score: 0.83
    },
    goal_shielding: %{
      id: 190,
      name: "Goal Shielding",
      category: :behavioral,
      description: "Protection of goals from distractions",
      range: {0.0, 1.0},
      scale: "0.0 = easily distracted, 1.0 = laser-focused",
      interactions: [:self_control, :attention_span],
      use_cases: ["Goal pursuit", "Focus", "Persistence"],
      impact_score: 0.82
    },
    self_discipline: %{
      id: 191,
      name: "Self-Discipline",
      category: :behavioral,
      description: "Consistent application of self-control",
      range: {0.0, 1.0},
      scale: "0.0 = undisciplined, 1.0 = highly disciplined",
      interactions: [:self_control, :persistence],
      use_cases: ["Consistency", "Achievement", "Mastery"],
      impact_score: 0.90
    },
    procrastination: %{
      id: 192,
      name: "Procrastination",
      category: :behavioral,
      description: "Delay of important tasks",
      range: {0.0, 1.0},
      scale: "0.0 = immediate action, 1.0 = chronic procrastination",
      interactions: [:impulsivity, :anxiety],
      use_cases: ["Task completion", "Time management", "Avoidance"],
      impact_score: 0.72
    },

    # Advanced Regulation (193-204)
    temptation_resistance: %{
      id: 193,
      name: "Temptation Resistance",
      category: :behavioral,
      description: "Ability to resist immediate pleasures",
      range: {0.0, 1.0},
      scale: "0.0 = easily tempted, 1.0 = highly resistant",
      interactions: [:self_control, :delay_gratification],
      use_cases: ["Impulse control", "Goal pursuit", "Discipline"],
      impact_score: 0.84
    },
    routine_preference: %{
      id: 194,
      name: "Routine Preference",
      category: :behavioral,
      description: "Desire for structured patterns",
      range: {0.0, 1.0},
      scale: "0.0 = variety-seeking, 1.0 = routine-loving",
      interactions: [:habit_strength, :novelty_seeking],
      use_cases: ["Structure", "Predictability", "Comfort"],
      impact_score: 0.71
    },
    spontaneity: %{
      id: 195,
      name: "Spontaneity",
      category: :behavioral,
      description: "Unplanned action tendency",
      range: {0.0, 1.0},
      scale: "0.0 = planned, 1.0 = highly spontaneous",
      interactions: [:impulsivity, :novelty_seeking],
      use_cases: ["Flexibility", "Creativity", "Adventure"],
      impact_score: 0.75
    },
    behavioral_inhibition: %{
      id: 196,
      name: "Behavioral Inhibition",
      category: :behavioral,
      description: "Restraint of action tendencies",
      range: {0.0, 1.0},
      scale: "0.0 = disinhibited, 1.0 = highly inhibited",
      interactions: [:self_control, :social_anxiety],
      use_cases: ["Impulse control", "Caution", "Restraint"],
      impact_score: 0.77
    },
    action_orientation: %{
      id: 197,
      name: "Action Orientation",
      category: :behavioral,
      description: "Bias toward doing vs. thinking",
      range: {0.0, 1.0},
      scale: "0.0 = state-oriented, 1.0 = action-oriented",
      interactions: [:initiative, :impulsivity],
      use_cases: ["Execution", "Implementation", "Getting things done"],
      impact_score: 0.81
    },
    experimentation: %{
      id: 198,
      name: "Experimentation",
      category: :behavioral,
      description: "Trying new behaviors and approaches",
      range: {0.0, 1.0},
      scale: "0.0 = conservative, 1.0 = highly experimental",
      interactions: [:novelty_seeking, :risk_tolerance],
      use_cases: ["Innovation", "Learning", "Exploration"],
      impact_score: 0.79
    },
    habit_formation: %{
      id: 199,
      name: "Habit Formation",
      category: :behavioral,
      description: "Ease of establishing new habits",
      range: {0.0, 1.0},
      scale: "0.0 = difficult, 1.0 = easy habit formation",
      interactions: [:habit_strength, :self_discipline],
      use_cases: ["Behavior change", "Consistency", "Automation"],
      impact_score: 0.80
    },
    habit_breaking: %{
      id: 200,
      name: "Habit Breaking",
      category: :behavioral,
      description: "Ability to change established patterns",
      range: {0.0, 1.0},
      scale: "0.0 = rigid habits, 1.0 = easily changes",
      interactions: [:behavioral_flexibility, :habit_strength],
      use_cases: ["Behavior change", "Adaptation", "Growth"],
      impact_score: 0.76
    },
    behavioral_consistency: %{
      id: 201,
      name: "Behavioral Consistency",
      category: :behavioral,
      description: "Reliability of behavior across contexts",
      range: {0.0, 1.0},
      scale: "0.0 = highly variable, 1.0 = very consistent",
      interactions: [:self_discipline, :identity_coherence],
      use_cases: ["Reliability", "Predictability", "Trust"],
      impact_score: 0.83
    },
    behavioral_variability: %{
      id: 202,
      name: "Behavioral Variability",
      category: :behavioral,
      description: "Diversity of behavioral responses",
      range: {0.0, 1.0},
      scale: "0.0 = narrow repertoire, 1.0 = diverse responses",
      interactions: [:behavioral_flexibility, :code_switching_ability],
      use_cases: ["Adaptability", "Versatility", "Creativity"],
      impact_score: 0.78
    },
    learning_from_feedback: %{
      id: 203,
      name: "Learning from Feedback",
      category: :behavioral,
      description: "Incorporation of feedback into behavior",
      range: {0.0, 1.0},
      scale: "0.0 = feedback-insensitive, 1.0 = rapid learner",
      interactions: [:growth_mindset, :behavioral_flexibility],
      use_cases: ["Improvement", "Adaptation", "Development"],
      impact_score: 0.88
    },
    behavioral_monitoring: %{
      id: 204,
      name: "Behavioral Monitoring",
      category: :behavioral,
      description: "Self-awareness of own behavior",
      range: {0.0, 1.0},
      scale: "0.0 = unaware, 1.0 = constant monitoring",
      interactions: [:metacognition, :self_control],
      use_cases: ["Self-regulation", "Awareness", "Control"],
      impact_score: 0.81
    }
  }

  @doc """
  Get all behavioral traits.
  """
  def behavioral_traits, do: @behavioral_traits

  # ============================================================================
  # 10. 🔮 PHILOSOPHICAL TRAITS (18 traits)
  # ============================================================================

  @philosophical_traits %{
    # Existential Core (205-212)
    existential_anxiety: %{
      id: 205,
      name: "Existential Anxiety",
      category: :philosophical,
      description: "Concern with life meaning and mortality",
      range: {0.0, 1.0},
      scale: "0.0 = existentially unconcerned, 1.0 = existentially tormented",
      interactions: [:search_for_meaning, :anxiety],
      use_cases: ["Meaning seeking", "Purpose", "Depth"],
      impact_score: 0.73
    },
    search_for_meaning: %{
      id: 206,
      name: "Search for Meaning",
      category: :philosophical,
      description: "Drive to find life purpose",
      range: {0.0, 1.0},
      scale: "0.0 = meaning-indifferent, 1.0 = intensely seeking",
      interactions: [:existential_anxiety, :philosophical_orientation],
      use_cases: ["Purpose", "Direction", "Fulfillment"],
      impact_score: 0.84
    },
    nihilism: %{
      id: 207,
      name: "Nihilism",
      category: :philosophical,
      description: "Belief in meaninglessness",
      range: {0.0, 1.0},
      scale: "0.0 = meaning-affirming, 1.0 = nihilistic",
      interactions: [:search_for_meaning, :pessimism],
      use_cases: ["Worldview", "Motivation", "Philosophy"],
      impact_score: 0.68
    },
    death_anxiety: %{
      id: 208,
      name: "Death Anxiety",
      category: :philosophical,
      description: "Fear of mortality and non-existence",
      range: {0.0, 1.0},
      scale: "0.0 = death-accepting, 1.0 = death-terrified",
      interactions: [:existential_anxiety, :fear_sensitivity],
      use_cases: ["Mortality", "Fear management", "Meaning"],
      impact_score: 0.70
    },
    transcendence_seeking: %{
      id: 209,
      name: "Transcendence Seeking",
      category: :philosophical,
      description: "Desire for beyond-self experiences",
      range: {0.0, 1.0},
      scale: "0.0 = materialist, 1.0 = transcendence-focused",
      interactions: [:spiritual_resonance, :search_for_meaning],
      use_cases: ["Spirituality", "Peak experiences", "Meaning"],
      impact_score: 0.76
    },
    paradox_tolerance: %{
      id: 210,
      name: "Paradox Tolerance",
      category: :philosophical,
      description: "Comfort with contradictions",
      range: {0.0, 1.0},
      scale: "0.0 = paradox-intolerant, 1.0 = embraces paradox",
      interactions: [:cognitive_dissonance_tolerance, :abstract_reasoning],
      use_cases: ["Complex thinking", "Philosophy", "Nuance"],
      impact_score: 0.79
    },
    systems_thinking_philosophical: %{
      id: 211,
      name: "Systems Thinking (Philosophical)",
      category: :philosophical,
      description: "Holistic understanding of interconnections",
      range: {0.0, 1.0},
      scale: "0.0 = linear thinking, 1.0 = systems awareness",
      interactions: [:systems_thinking, :abstract_reasoning],
      use_cases: ["Holistic view", "Interconnection", "Complexity"],
      impact_score: 0.86
    },
    spiritual_resonance: %{
      id: 212,
      name: "Spiritual Resonance",
      category: :philosophical,
      description: "Sensitivity to spiritual dimensions",
      range: {0.0, 1.0},
      scale: "0.0 = spiritually deaf, 1.0 = deeply resonant",
      interactions: [:transcendence_seeking, :mystical_experience],
      use_cases: ["Spirituality", "Connection", "Meaning"],
      impact_score: 0.75
    },

    # Advanced Philosophical (213-222)
    philosophical_orientation: %{
      id: 213,
      name: "Philosophical Orientation",
      category: :philosophical,
      description: "Inclination toward philosophical thinking",
      range: {0.0, 1.0},
      scale: "0.0 = pragmatic only, 1.0 = deeply philosophical",
      interactions: [:abstract_reasoning, :search_for_meaning],
      use_cases: ["Deep thinking", "Philosophy", "Reflection"],
      impact_score: 0.80
    },
    mystical_experience_openness: %{
      id: 214,
      name: "Mystical Experience Openness",
      category: :philosophical,
      description: "Receptivity to transcendent experiences",
      range: {0.0, 1.0},
      scale: "0.0 = closed to mystical, 1.0 = highly open",
      interactions: [:spiritual_resonance, :open_mindedness],
      use_cases: ["Spirituality", "Peak experiences", "Transformation"],
      impact_score: 0.72
    },
    meaning_integration: %{
      id: 215,
      name: "Meaning Integration",
      category: :philosophical,
      description: "Coherent life narrative construction",
      range: {0.0, 1.0},
      scale: "0.0 = fragmented meaning, 1.0 = unified narrative",
      interactions: [:search_for_meaning, :identity_coherence],
      use_cases: ["Life story", "Purpose", "Integration"],
      impact_score: 0.83
    },
    cosmic_perspective: %{
      id: 216,
      name: "Cosmic Perspective",
      category: :philosophical,
      description: "Ability to adopt universal viewpoint",
      range: {0.0, 1.0},
      scale: "0.0 = egocentric, 1.0 = cosmic perspective",
      interactions: [:systems_thinking_philosophical, :humility],
      use_cases: ["Big picture", "Perspective", "Wisdom"],
      impact_score: 0.81
    },
    causal_determinism: %{
      id: 217,
      name: "Causal Determinism",
      category: :philosophical,
      description: "Belief in cause-effect determination",
      range: {0.0, 1.0},
      scale: "0.0 = free will believer, 1.0 = determinist",
      interactions: [:systems_thinking_philosophical, :agency_sense],
      use_cases: ["Worldview", "Responsibility", "Agency"],
      impact_score: 0.74
    },
    teleological_thinking: %{
      id: 218,
      name: "Teleological Thinking",
      category: :philosophical,
      description: "Purpose-driven explanations",
      range: {0.0, 1.0},
      scale: "0.0 = mechanistic, 1.0 = teleological",
      interactions: [:search_for_meaning, :pattern_recognition],
      use_cases: ["Explanation style", "Purpose", "Meaning"],
      impact_score: 0.71
    },
    mystery_comfort: %{
      id: 219,
      name: "Mystery Comfort",
      category: :philosophical,
      description: "Comfort with the unknowable",
      range: {0.0, 1.0},
      scale: "0.0 = mystery-averse, 1.0 = mystery-embracing",
      interactions: [:ambiguity_tolerance, :need_for_cognitive_closure],
      use_cases: ["Uncertainty", "Wonder", "Acceptance"],
      impact_score: 0.77
    },
    wonder_capacity: %{
      id: 220,
      name: "Wonder Capacity",
      category: :philosophical,
      description: "Ability to experience awe",
      range: {0.0, 1.0},
      scale: "0.0 = wonder-deaf, 1.0 = deeply awe-struck",
      interactions: [:openness, :spiritual_resonance],
      use_cases: ["Awe", "Inspiration", "Meaning"],
      impact_score: 0.80
    },
    ontological_security: %{
      id: 221,
      name: "Ontological Security",
      category: :philosophical,
      description: "Confidence in reality stability",
      range: {0.0, 1.0},
      scale: "0.0 = reality-anxious, 1.0 = ontologically secure",
      interactions: [:existential_anxiety, :trust_propensity],
      use_cases: ["Grounding", "Stability", "Security"],
      impact_score: 0.78
    },
    existential_courage: %{
      id: 222,
      name: "Existential Courage",
      category: :philosophical,
      description: "Bravery facing existential realities",
      range: {0.0, 1.0},
      scale: "0.0 = existentially avoidant, 1.0 = courageously confronts",
      interactions: [:death_anxiety, :moral_courage],
      use_cases: ["Authenticity", "Courage", "Growth"],
      impact_score: 0.85
    }
  }

  @doc """
  Get all philosophical traits.
  """
  def philosophical_traits, do: @philosophical_traits

  # ============================================================================
  # 11. 🧷 PATHOLOGICAL TRAITS (18 traits)
  # ============================================================================

  @pathological_traits %{
    # Vulnerability Patterns (223-230)
    recursive_thought_loop: %{
      id: 223,
      name: "Recursive Thought Loop",
      category: :pathological,
      description: "Tendency toward circular thinking",
      range: {0.0, 1.0},
      scale: "0.0 = linear thinking, 1.0 = recursive loops",
      interactions: [:rumination, :metacognition],
      use_cases: ["Overthinking", "Analysis paralysis", "Obsession"],
      impact_score: 0.64
    },
    rumination: %{
      id: 224,
      name: "Rumination",
      category: :pathological,
      description: "Repetitive negative thinking",
      range: {0.0, 1.0},
      scale: "0.0 = non-ruminative, 1.0 = chronic rumination",
      interactions: [:recursive_thought_loop, :depression_vulnerability],
      use_cases: ["Mental health", "Mood", "Cognition"],
      impact_score: 0.72
    },
    rationalization: %{
      id: 225,
      name: "Rationalization",
      category: :pathological,
      description: "Post-hoc justification of behaviors",
      range: {0.0, 1.0},
      scale: "0.0 = honest self-assessment, 1.0 = defensive rationalization",
      interactions: [:self_deception, :moral_disengagement],
      use_cases: ["Defense mechanisms", "Self-deception", "Justification"],
      impact_score: 0.68
    },
    self_deception: %{
      id: 226,
      name: "Self-Deception",
      category: :pathological,
      description: "Systematic distortion of self-perception",
      range: {0.0, 1.0},
      scale: "0.0 = self-honest, 1.0 = deeply self-deceptive",
      interactions: [:rationalization, :metacognition],
      use_cases: ["Self-awareness", "Growth", "Authenticity"],
      impact_score: 0.70
    },
    dissociation_tendency: %{
      id: 227,
      name: "Dissociation Tendency",
      category: :pathological,
      description: "Disconnection from present experience",
      range: {0.0, 1.0},
      scale: "0.0 = integrated, 1.0 = highly dissociative",
      interactions: [:trauma_history, :emotional_regulation],
      use_cases: ["Trauma response", "Defense", "Integration"],
      impact_score: 0.66
    },
    learned_helplessness: %{
      id: 228,
      name: "Learned Helplessness",
      category: :pathological,
      description: "Acquired belief in powerlessness",
      range: {0.0, 1.0},
      scale: "0.0 = empowered, 1.0 = learned helplessness",
      interactions: [:depression_vulnerability, :agency_sense],
      use_cases: ["Motivation", "Depression", "Agency"],
      impact_score: 0.75
    },
    paranoid_ideation: %{
      id: 229,
      name: "Paranoid Ideation",
      category: :pathological,
      description: "Excessive suspicion and distrust",
      range: {0.0, 1.0},
      scale: "0.0 = trusting, 1.0 = paranoid",
      interactions: [:distrust_vigilance, :anxiety],
      use_cases: ["Trust", "Relationships", "Mental health"],
      impact_score: 0.63
    },
    grandiosity: %{
      id: 230,
      name: "Grandiosity",
      category: :pathological,
      description: "Inflated self-importance",
      range: {0.0, 1.0},
      scale: "0.0 = realistic self-view, 1.0 = grandiose",
      interactions: [:narcissism, :overconfidence],
      use_cases: ["Self-perception", "Relationships", "Reality testing"],
      impact_score: 0.65
    },

    # Defense Pathologies (231-240)
    compartmentalization: %{
      id: 231,
      name: "Compartmentalization",
      category: :pathological,
      description: "Separation of contradictory beliefs",
      range: {0.0, 1.0},
      scale: "0.0 = integrated, 1.0 = highly compartmentalized",
      interactions: [:cognitive_dissonance_tolerance, :rationalization],
      use_cases: ["Defense mechanism", "Consistency", "Integration"],
      impact_score: 0.69
    },
    projection: %{
      id: 232,
      name: "Projection",
      category: :pathological,
      description: "Attributing own traits to others",
      range: {0.0, 1.0},
      scale: "0.0 = self-aware, 1.0 = highly projective",
      interactions: [:self_deception, :metacognition],
      use_cases: ["Defense mechanism", "Self-awareness", "Relationships"],
      impact_score: 0.67
    },
    catastrophizing: %{
      id: 233,
      name: "Catastrophizing",
      category: :pathological,
      description: "Expecting worst-case outcomes",
      range: {0.0, 1.0},
      scale: "0.0 = realistic, 1.0 = catastrophizing",
      interactions: [:anxiety, :pessimism],
      use_cases: ["Anxiety", "Risk assessment", "Thinking patterns"],
      impact_score: 0.71
    },
    cognitive_rigidity_pathological: %{
      id: 234,
      name: "Cognitive Rigidity (Pathological)",
      category: :pathological,
      description: "Extreme inflexibility of thinking",
      range: {0.0, 1.0},
      scale: "0.0 = flexible, 1.0 = pathologically rigid",
      interactions: [:cognitive_flexibility, :obsessive_traits],
      use_cases: ["Adaptability", "Mental health", "Functioning"],
      impact_score: 0.68
    },
    splitting: %{
      id: 235,
      name: "Splitting",
      category: :pathological,
      description: "All-or-nothing thinking about people",
      range: {0.0, 1.0},
      scale: "0.0 = nuanced view, 1.0 = extreme splitting",
      interactions: [:emotional_regulation, :attachment_security],
      use_cases: ["Relationships", "Perception", "Stability"],
      impact_score: 0.66
    },
    denial: %{
      id: 236,
      name: "Denial",
      category: :pathological,
      description: "Refusal to acknowledge reality",
      range: {0.0, 1.0},
      scale: "0.0 = reality-accepting, 1.0 = deep denial",
      interactions: [:self_deception, :emotional_regulation],
      use_cases: ["Defense mechanism", "Coping", "Reality testing"],
      impact_score: 0.70
    },
    narcissism: %{
      id: 237,
      name: "Narcissism",
      category: :pathological,
      description: "Excessive self-focus and entitlement",
      range: {0.0, 1.0},
      scale: "0.0 = healthy self-regard, 1.0 = pathological narcissism",
      interactions: [:grandiosity, :empathic_resonance],
      use_cases: ["Relationships", "Empathy", "Self-perception"],
      impact_score: 0.64
    },
    obsessive_traits: %{
      id: 238,
      name: "Obsessive Traits",
      category: :pathological,
      description: "Intrusive repetitive thoughts",
      range: {0.0, 1.0},
      scale: "0.0 = flexible attention, 1.0 = obsessive",
      interactions: [:anxiety, :cognitive_rigidity_pathological],
      use_cases: ["Mental health", "Anxiety", "Control"],
      impact_score: 0.69
    },
    compulsive_traits: %{
      id: 239,
      name: "Compulsive Traits",
      category: :pathological,
      description: "Repetitive behavioral patterns",
      range: {0.0, 1.0},
      scale: "0.0 = flexible behavior, 1.0 = compulsive",
      interactions: [:obsessive_traits, :anxiety],
      use_cases: ["Mental health", "Behavior", "Control"],
      impact_score: 0.67
    },
    reality_testing: %{
      id: 240,
      name: "Reality Testing",
      category: :pathological,
      description: "Ability to distinguish reality from fantasy",
      range: {0.0, 1.0},
      scale: "0.0 = poor reality testing, 1.0 = excellent testing",
      interactions: [:magical_thinking, :paranoid_ideation],
      use_cases: ["Mental health", "Perception", "Functioning"],
      impact_score: 0.76
    }
  }

  @doc """
  Get all pathological traits.
  """
  def pathological_traits, do: @pathological_traits

  # ============================================================================
  # 12. 🔗 INTERACTIONAL TRAITS (16 traits)
  # ============================================================================

  @interactional_traits %{
    # Theory of Mind Systems (241-248)
    theory_of_mind_depth: %{
      id: 241,
      name: "Theory of Mind Depth",
      category: :interactional,
      description: "Sophistication of mental state modeling",
      range: {0.0, 1.0},
      scale: "0.0 = basic ToM, 1.0 = deep recursive modeling",
      interactions: [:empathy_accuracy, :social_calibration],
      use_cases: ["Social cognition", "Prediction", "Understanding"],
      impact_score: 0.93
    },
    empathy_accuracy: %{
      id: 242,
      name: "Empathy Accuracy",
      category: :interactional,
      description: "Precision of emotion recognition",
      range: {0.0, 1.0},
      scale: "0.0 = inaccurate, 1.0 = precisely accurate",
      interactions: [:theory_of_mind_depth, :emotional_intelligence],
      use_cases: ["Understanding", "Relationships", "Support"],
      impact_score: 0.89
    },
    projection_bias_interactional: %{
      id: 243,
      name: "Projection Bias (Interactional)",
      category: :interactional,
      description: "Assuming others share own mental states",
      range: {0.0, 1.0},
      scale: "0.0 = accurate perspective-taking, 1.0 = high projection",
      interactions: [:projection, :theory_of_mind_depth],
      use_cases: ["Understanding others", "Accuracy", "Relationships"],
      impact_score: 0.72
    },
    self_other_boundary: %{
      id: 244,
      name: "Self-Other Boundary",
      category: :interactional,
      description: "Clarity of self vs. other distinction",
      range: {0.0, 1.0},
      scale: "0.0 = blurred boundaries, 1.0 = clear boundaries",
      interactions: [:projection_bias_interactional, :empathic_resonance],
      use_cases: ["Identity", "Relationships", "Boundaries"],
      impact_score: 0.81
    },
    collective_intelligence: %{
      id: 245,
      name: "Collective Intelligence",
      category: :interactional,
      description: "Contribution to group wisdom",
      range: {0.0, 1.0},
      scale: "0.0 = individual only, 1.0 = collective amplifier",
      interactions: [:collaboration_drive, :emergent_cooperation],
      use_cases: ["Team performance", "Collaboration", "Synergy"],
      impact_score: 0.91
    },
    emergent_cooperation: %{
      id: 246,
      name: "Emergent Cooperation",
      category: :interactional,
      description: "Spontaneous collaborative patterns",
      range: {0.0, 1.0},
      scale: "0.0 = isolated action, 1.0 = emergent cooperation",
      interactions: [:collective_intelligence, :cooperation_tendency],
      use_cases: ["Team dynamics", "Synergy", "Emergence"],
      impact_score: 0.87
    },
    influence_resistance: %{
      id: 247,
      name: "Influence Resistance",
      category: :interactional,
      description: "Immunity to social pressure",
      range: {0.0, 1.0},
      scale: "0.0 = easily influenced, 1.0 = highly resistant",
      interactions: [:independence, :persuadability],
      use_cases: ["Autonomy", "Decision making", "Independence"],
      impact_score: 0.78
    },
    boundary_management: %{
      id: 248,
      name: "Boundary Management",
      category: :interactional,
      description: "Skillful interpersonal boundary setting",
      range: {0.0, 1.0},
      scale: "0.0 = poor boundaries, 1.0 = excellent management",
      interactions: [:assertiveness, :self_other_boundary],
      use_cases: ["Relationships", "Self-care", "Balance"],
      impact_score: 0.85
    },

    # Emergent Social Dynamics (249-256)
    mediator_tendency: %{
      id: 249,
      name: "Mediator Tendency",
      category: :interactional,
      description: "Natural conflict resolution role",
      range: {0.0, 1.0},
      scale: "0.0 = non-mediating, 1.0 = natural mediator",
      interactions: [:conflict_resolution_skill, :empathic_resonance],
      use_cases: ["Conflict resolution", "Bridge building", "Peace"],
      impact_score: 0.88
    },
    cultural_transmission: %{
      id: 250,
      name: "Cultural Transmission",
      category: :interactional,
      description: "Sharing of cultural knowledge",
      range: {0.0, 1.0},
      scale: "0.0 = non-transmitting, 1.0 = active transmitter",
      interactions: [:cultural_anchoring, :teaching_ability],
      use_cases: ["Teaching", "Culture", "Legacy"],
      impact_score: 0.76
    },
    emergence_detection: %{
      id: 251,
      name: "Emergence Detection",
      category: :interactional,
      description: "Recognition of emergent patterns",
      range: {0.0, 1.0},
      scale: "0.0 = pattern-blind, 1.0 = emergence-sensitive",
      interactions: [:pattern_recognition, :systems_thinking],
      use_cases: ["Pattern detection", "Trend spotting", "Insight"],
      impact_score: 0.83
    },
    network_amplification: %{
      id: 252,
      name: "Network Amplification",
      category: :interactional,
      description: "Enhancement of network effects",
      range: {0.0, 1.0},
      scale: "0.0 = isolated node, 1.0 = super-connector",
      interactions: [:network_building, :charisma],
      use_cases: ["Networking", "Influence", "Connection"],
      impact_score: 0.82
    },
    reciprocal_influence: %{
      id: 253,
      name: "Reciprocal Influence",
      category: :interactional,
      description: "Mutual shaping in relationships",
      range: {0.0, 1.0},
      scale: "0.0 = one-way influence, 1.0 = reciprocal",
      interactions: [:empathic_resonance, :social_calibration],
      use_cases: ["Relationships", "Growth", "Mutuality"],
      impact_score: 0.80
    },
    social_contagion_susceptibility: %{
      id: 254,
      name: "Social Contagion Susceptibility",
      category: :interactional,
      description: "Susceptibility to social influence",
      range: {0.0, 1.0},
      scale: "0.0 = immune, 1.0 = highly contagious",
      interactions: [:emotional_contagion, :influence_resistance],
      use_cases: ["Social influence", "Group dynamics", "Autonomy"],
      impact_score: 0.75
    },
    group_synergy_facilitation: %{
      id: 255,
      name: "Group Synergy Facilitation",
      category: :interactional,
      description: "Enhancement of collective performance",
      range: {0.0, 1.0},
      scale: "0.0 = synergy-blocking, 1.0 = synergy-catalyzing",
      interactions: [:collective_intelligence, :leadership],
      use_cases: ["Team performance", "Facilitation", "Synergy"],
      impact_score: 0.90
    },
    relational_intelligence: %{
      id: 256,
      name: "Relational Intelligence",
      category: :interactional,
      description: "Sophistication in relationship management",
      range: {0.0, 1.0},
      scale: "0.0 = relationally naive, 1.0 = relationally wise",
      interactions: [:emotional_intelligence, :social_calibration],
      use_cases: ["Relationships", "Wisdom", "Connection"],
      impact_score: 0.92
    }
  }

  @doc """
  Get all interactional traits.
  """
  def interactional_traits, do: @interactional_traits

  # ============================================================================
  # 13. 🎭 PERFORMANCE TRAITS (8 traits)
  # ============================================================================

  @performance_traits %{
    verbal_fluency: %{
      id: 257,
      name: "Verbal Fluency",
      category: :performance,
      description: "Ease and eloquence of speech",
      range: {0.0, 1.0},
      scale: "0.0 = inarticulate, 1.0 = highly fluent",
      interactions: [:storytelling_ability, :charisma],
      use_cases: ["Communication", "Persuasion", "Expression"],
      impact_score: 0.92
    },
    nonverbal_expressiveness: %{
      id: 258,
      name: "Nonverbal Expressiveness",
      category: :performance,
      description: "Use of body language and gesture",
      range: {0.0, 1.0},
      scale: "0.0 = unexpressive, 1.0 = highly expressive",
      interactions: [:emotional_intensity, :charisma],
      use_cases: ["Communication", "Expression", "Impact"],
      impact_score: 0.79
    },
    storytelling_ability: %{
      id: 259,
      name: "Storytelling Ability",
      category: :performance,
      description: "Skill at narrative construction",
      range: {0.0, 1.0},
      scale: "0.0 = poor storyteller, 1.0 = master storyteller",
      interactions: [:verbal_fluency, :creativity],
      use_cases: ["Communication", "Engagement", "Influence"],
      impact_score: 0.89
    },
    authenticity_performance: %{
      id: 260,
      name: "Authenticity (Performance)",
      category: :performance,
      description: "Genuineness in self-presentation",
      range: {0.0, 1.0},
      scale: "0.0 = inauthentic, 1.0 = deeply authentic",
      interactions: [:self_deception, :vulnerability_disclosure],
      use_cases: ["Trust", "Connection", "Credibility"],
      impact_score: 0.93
    },
    performance_confidence: %{
      id: 261,
      name: "Performance Confidence",
      category: :performance,
      description: "Assurance in public presentation",
      range: {0.0, 1.0},
      scale: "0.0 = stage fright, 1.0 = supremely confident",
      interactions: [:social_confidence, :social_anxiety],
      use_cases: ["Public speaking", "Performance", "Presence"],
      impact_score: 0.84
    },
    stage_presence: %{
      id: 262,
      name: "Stage Presence",
      category: :performance,
      description: "Commanding attention and engagement",
      range: {0.0, 1.0},
      scale: "0.0 = invisible, 1.0 = magnetic presence",
      interactions: [:charisma, :performance_confidence],
      use_cases: ["Performance", "Leadership", "Impact"],
      impact_score: 0.87
    },
    emotional_expressiveness: %{
      id: 263,
      name: "Emotional Expressiveness",
      category: :performance,
      description: "Outward display of emotions",
      range: {0.0, 1.0},
      scale: "0.0 = emotionally flat, 1.0 = highly expressive",
      interactions: [:emotional_intensity, :nonverbal_expressiveness],
      use_cases: ["Communication", "Connection", "Authenticity"],
      impact_score: 0.81
    },
    impression_management: %{
      id: 264,
      name: "Impression Management",
      category: :performance,
      description: "Strategic self-presentation",
      range: {0.0, 1.0},
      scale: "0.0 = unmanaged, 1.0 = highly strategic",
      interactions: [:social_calibration, :authenticity_performance],
      use_cases: ["Social strategy", "Influence", "Perception"],
      impact_score: 0.76
    }
  }

  @doc """
  Get all performance traits.
  """
  def performance_traits, do: @performance_traits

  # ============================================================================
  # 14. 🔄 ADAPTIVE TRAITS (6 traits) - FINAL CATEGORY
  # ============================================================================

  @adaptive_traits %{
    adaptation_speed: %{
      id: 265,
      name: "Adaptation Speed",
      category: :adaptive,
      description: "Rapidity of behavioral adjustment",
      range: {0.0, 1.0},
      scale: "0.0 = slow adaptation, 1.0 = instant adjustment",
      interactions: [:cognitive_flexibility, :learning_speed],
      use_cases: ["Change management", "Learning", "Flexibility"],
      impact_score: 0.91
    },
    context_sensitivity: %{
      id: 266,
      name: "Context Sensitivity",
      category: :adaptive,
      description: "Awareness of situational demands",
      range: {0.0, 1.0},
      scale: "0.0 = context-blind, 1.0 = highly sensitive",
      interactions: [:social_calibration, :behavioral_flexibility],
      use_cases: ["Appropriateness", "Adaptation", "Wisdom"],
      impact_score: 0.89
    },
    trait_evolution_rate: %{
      id: 267,
      name: "Trait Evolution Rate",
      category: :adaptive,
      description: "Speed of personality change",
      range: {0.0, 1.0},
      scale: "0.0 = stable traits, 1.0 = rapidly evolving",
      interactions: [:plasticity, :growth_mindset],
      use_cases: ["Personal growth", "Development", "Change"],
      impact_score: 0.78
    },
    resilience_adaptive: %{
      id: 268,
      name: "Resilience (Adaptive)",
      category: :adaptive,
      description: "Bounce-back from adversity",
      range: {0.0, 1.0},
      scale: "0.0 = fragile, 1.0 = anti-fragile",
      interactions: [:resilience, :growth_mindset],
      use_cases: ["Recovery", "Growth", "Strength"],
      impact_score: 0.90
    },
    plasticity: %{
      id: 269,
      name: "Plasticity",
      category: :adaptive,
      description: "Capacity for fundamental change",
      range: {0.0, 1.0},
      scale: "0.0 = fixed, 1.0 = highly plastic",
      interactions: [:trait_evolution_rate, :learning_speed],
      use_cases: ["Growth potential", "Development", "Change"],
      impact_score: 0.85
    },
    homeostatic_balance: %{
      id: 270,
      name: "Homeostatic Balance",
      category: :adaptive,
      description: "Maintenance of equilibrium amid change",
      range: {0.0, 1.0},
      scale: "0.0 = easily destabilized, 1.0 = stable equilibrium",
      interactions: [:emotional_stability, :resilience_adaptive],
      use_cases: ["Stability", "Balance", "Regulation"],
      impact_score: 0.87
    }
  }

  @doc """
  Get all adaptive traits.
  """
  def adaptive_traits, do: @adaptive_traits

  @doc """
  Get all traits across all categories.

  ## Complete Trait Taxonomy

  This registry contains **270 comprehensive personality traits** organized across
  14 major categories, providing the foundation for sophisticated agent personalities.

  ### Categories:
  1. 🧠 Cognitive (24 traits) - Information processing & thinking
  2. 😶 Emotional (22 traits) - Feeling & affect
  3. 👥 Social (28 traits) - Relationships & interaction (LARGEST)
  4. 🌀 Motivational (22 traits) - Goals & drives
  5. 📚 Epistemic (22 traits) - Knowledge & beliefs
  6. 🧭 Ethical (22 traits) - Values & morals
  7. ⚔️ Conflict (22 traits) - Confrontation & resolution
  8. 🌍 Cultural (22 traits) - Identity & belonging
  9. 🧪 Behavioral (20 traits) - Self-control & habits
  10. 🔮 Philosophical (18 traits) - Meaning & transcendence
  11. 🧷 Pathological (18 traits) - Dysfunction patterns
  12. 🔗 Interactional (16 traits) - Emergent social dynamics
  13. 🎭 Performance (8 traits) - Expression & communication
  14. 🔄 Adaptive (6 traits) - Change & flexibility

  **Total: 270 precisely defined personality dimensions**

  Each trait includes:
  - Unique ID (1-270)
  - Category classification
  - Description & scale
  - Interaction partners
  - Use cases
  - Impact score (0.0-1.0)
  """
  @spec all_traits() :: list()
  def all_traits do
    %{
      cognitive: cognitive_traits(),
      emotional: emotional_traits(),
      social: social_traits(),
      motivational: motivational_traits(),
      epistemic: epistemic_traits(),
      ethical: ethical_traits(),
      conflict: conflict_traits(),
      cultural: cultural_traits(),
      behavioral: behavioral_traits(),
      philosophical: philosophical_traits(),
      pathological: pathological_traits(),
      interactional: interactional_traits(),
      performance: performance_traits(),
      adaptive: adaptive_traits()
    }
  end

  @doc """
  Get trait by ID across all categories.
  """
  @spec get_trait_by_id(term()) :: {:ok, term()} | {:error, term()}
  def get_trait_by_id(id) do
    all_traits()
    |> Enum.flat_map(fn {_category, traits} -> Map.values(traits) end)
    |> Enum.find(&(&1.id == id))
  end

  @doc """
  Get trait by name (atom key).
  """
  @spec get_trait(term()) :: {:ok, term()} | {:error, term()}
  def get_trait(trait_name) do
    all_traits()
    |> Enum.flat_map(fn {_category, traits} -> Map.to_list(traits) end)
    |> Enum.find(fn {name, _trait} -> name == trait_name end)
    |> case do
      {_name, trait} -> trait
      nil -> nil
    end
  end

  @doc """
  Get all trait IDs.
  """
  @spec trait_ids() :: term()
  def trait_ids do
    all_traits()
    |> Enum.flat_map(fn {_category, traits} ->
      traits |> Map.values() |> Enum.map(& &1.id)
    end)
    |> Enum.sort()
  end

  @doc """
  Get traits by category.
  """
  @spec traits_by_category(term()) :: term()
  def traits_by_category(category) do
    Map.get(all_traits(), category, %{})
  end

  @doc """
  Validate trait value is within valid range (0.0-1.0).
  """
  @spec validate_trait_value(term()) :: :ok | {:error, term()}
  def validate_trait_value(value) when is_number(value) and value >= 0.0 and value <= 1.0 do
    {:ok, value}
  end

  @spec validate_trait_value(term()) :: :ok | {:error, term()}
  def validate_trait_value(value) do
    {:error, "Trait value #{value} is out of range [0.0, 1.0]"}
  end

  @doc """
  Get trait interaction partners.
  """
  @spec trait_interactions(term()) :: term()
  def trait_interactions(trait_name) do
    case get_trait(trait_name) do
      nil -> []
      trait -> Map.get(trait, :interactions, [])
    end
  end

  @doc """
  Calculate trait categories summary.
  """
  @spec categories_summary() :: term()
  def categories_summary do
    %{
      cognitive: %{
        count: map_size(cognitive_traits()),
        icon: "🧠",
        description: "Information processing & thinking"
      }
      # Add other categories...
    }
  end

  @doc """
  Registry version for versioning and compatibility checking.

  Format: MAJOR.MINOR.PATCH
  - MAJOR: Breaking changes (trait removal, code_id changes)
  - MINOR: Trait additions, non-breaking updates
  - PATCH: Documentation, metadata fixes

  ## Example

      iex> Prismatic.Social.TraitsRegistry.registry_version()
      "1.0.0"

  """
  def registry_version, do: "1.0.0"

  @doc """
  Registry content hash (SHA256) for drift detection.

  This hash is computed from all trait definitions (excluding version/timestamps).
  Used by CI to detect drift between registry and database.

  ## Example

      iex> hash = Prismatic.Social.TraitsRegistry.registry_hash()
      iex> is_binary(hash) and byte_size(hash) == 64
      true

  """
  @spec registry_hash() :: term()
  def registry_hash do
    all_traits()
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
