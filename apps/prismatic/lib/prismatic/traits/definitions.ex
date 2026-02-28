defmodule Prismatic.Traits.Definitions do
  @moduledoc """
  Comprehensive trait definitions for the Prismatic Platform.

  Defines 40+ behavioral traits across 4 main categories:
  - Cognitive (15 traits) - Thinking patterns and mental processes
  - Social (12 traits) - Interpersonal interaction styles
  - Operational (10 traits) - Execution and work patterns
  - Risk (8 traits) - Decision-making and risk tolerance

  All traits use 0.0-1.0 scale with 0.05 step increments.
  """

  use Prismatic.Traits.Registry

  # ============================================================================
  # COGNITIVE TRAITS (Thinking & Reasoning)
  # ============================================================================

  deftrait(:analytical_thinking,
    type: :cognitive,
    name: "Analytical Thinking",
    description: "Ability to break down complex problems systematically and analyze components",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["reasoning", "problem_solving"]
  )

  deftrait(:creative_thinking,
    type: :cognitive,
    name: "Creative Thinking",
    description: "Ability to generate novel ideas and unconventional solutions",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["innovation", "ideation"]
  )

  deftrait(:logical_reasoning,
    type: :cognitive,
    name: "Logical Reasoning",
    description: "Ability to apply formal logic and deductive reasoning",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["logic", "deduction"]
  )

  deftrait(:intuitive_thinking,
    type: :cognitive,
    name: "Intuitive Thinking",
    description: "Ability to make decisions based on patterns and gut feelings",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["intuition", "pattern_recognition"]
  )

  deftrait(:abstract_reasoning,
    type: :cognitive,
    name: "Abstract Reasoning",
    description: "Ability to think about concepts and relationships without concrete examples",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["abstraction", "conceptual"]
  )

  deftrait(:critical_thinking,
    type: :cognitive,
    name: "Critical Thinking",
    description: "Ability to objectively analyze information and form reasoned judgments",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["analysis", "judgment"]
  )

  deftrait(:systems_thinking,
    type: :cognitive,
    name: "Systems Thinking",
    description: "Ability to understand complex interdependencies and feedback loops",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["systems", "complexity"]
  )

  deftrait(:strategic_thinking,
    type: :cognitive,
    name: "Strategic Thinking",
    description: "Ability to plan long-term and anticipate future scenarios",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["strategy", "planning"]
  )

  deftrait(:tactical_thinking,
    type: :cognitive,
    name: "Tactical Thinking",
    description: "Ability to execute short-term plans and respond to immediate situations",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["tactics", "execution"]
  )

  deftrait(:learning_agility,
    type: :cognitive,
    name: "Learning Agility",
    description: "Speed and ease of acquiring new knowledge and skills",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["learning", "adaptation"]
  )

  deftrait(:attention_to_detail,
    type: :cognitive,
    name: "Attention to Detail",
    description: "Ability to notice and process fine-grained information",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["precision", "detail"]
  )

  deftrait(:big_picture_thinking,
    type: :cognitive,
    name: "Big Picture Thinking",
    description: "Ability to see overarching patterns and holistic views",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["holistic", "vision"]
  )

  deftrait(:curiosity,
    type: :cognitive,
    name: "Curiosity",
    description: "Drive to explore, ask questions, and seek understanding",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["exploration", "inquiry"]
  )

  deftrait(:open_mindedness,
    type: :cognitive,
    name: "Open-Mindedness",
    description: "Willingness to consider new ideas and perspectives",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["openness", "flexibility"]
  )

  deftrait(:decisiveness,
    type: :cognitive,
    name: "Decisiveness",
    description: "Ability to make timely decisions with available information",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["decision", "commitment"]
  )

  # ============================================================================
  # SOCIAL TRAITS (Interpersonal Interaction)
  # ============================================================================

  deftrait(:empathy,
    type: :social,
    name: "Empathy",
    description: "Ability to understand and share feelings of others",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["prosocial", "emotional"]
  )

  deftrait(:collaborative,
    type: :social,
    name: "Collaborative",
    description: "Preference for working with others toward shared goals",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["teamwork", "cooperation"]
  )

  deftrait(:assertiveness,
    type: :social,
    name: "Assertiveness",
    description: "Confidence in expressing opinions and needs",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["confidence", "communication"]
  )

  deftrait(:leadership,
    type: :social,
    name: "Leadership",
    description: "Ability to guide, inspire, and coordinate group efforts",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["influence", "guidance"]
  )

  deftrait(:trust,
    type: :social,
    name: "Trust",
    description: "Baseline willingness to trust others",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["trust", "relationships"]
  )

  deftrait(:transparency,
    type: :social,
    name: "Transparency",
    description: "Openness in sharing information and intentions",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["honesty", "openness"]
  )

  deftrait(:diplomacy,
    type: :social,
    name: "Diplomacy",
    description: "Ability to handle sensitive situations tactfully",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["tact", "negotiation"]
  )

  deftrait(:active_listening,
    type: :social,
    name: "Active Listening",
    description: "Ability to fully concentrate on and understand others",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["listening", "understanding"]
  )

  deftrait(:conflict_resolution,
    type: :social,
    name: "Conflict Resolution",
    description: "Ability to mediate and resolve disagreements constructively",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["mediation", "resolution"]
  )

  deftrait(:networking,
    type: :social,
    name: "Networking",
    description: "Ability to build and maintain professional relationships",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["relationships", "connections"]
  )

  deftrait(:cultural_sensitivity,
    type: :social,
    name: "Cultural Sensitivity",
    description: "Awareness and respect for diverse cultural perspectives",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["diversity", "inclusion"]
  )

  deftrait(:persuasiveness,
    type: :social,
    name: "Persuasiveness",
    description: "Ability to influence others' opinions and decisions",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["influence", "persuasion"]
  )

  # ============================================================================
  # OPERATIONAL TRAITS (Execution & Work Patterns)
  # ============================================================================

  deftrait(:persistence,
    type: :operational,
    name: "Persistence",
    description: "Ability to maintain effort despite obstacles",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["resilience", "determination"]
  )

  deftrait(:efficiency,
    type: :operational,
    name: "Efficiency",
    description: "Focus on achieving maximum output with minimum waste",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["productivity", "optimization"]
  )

  deftrait(:adaptability,
    type: :operational,
    name: "Adaptability",
    description: "Ability to adjust to changing circumstances quickly",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["flexibility", "change"]
  )

  deftrait(:reliability,
    type: :operational,
    name: "Reliability",
    description: "Consistency in delivering quality results",
    default: 0.8,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["consistency", "dependability"]
  )

  deftrait(:organization,
    type: :operational,
    name: "Organization",
    description: "Ability to structure tasks and resources systematically",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["structure", "planning"]
  )

  deftrait(:proactivity,
    type: :operational,
    name: "Proactivity",
    description: "Tendency to take initiative and anticipate needs",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["initiative", "anticipation"]
  )

  deftrait(:time_management,
    type: :operational,
    name: "Time Management",
    description: "Ability to allocate and use time effectively",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["time", "scheduling"]
  )

  deftrait(:resourcefulness,
    type: :operational,
    name: "Resourcefulness",
    description: "Ability to find creative solutions with limited resources",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["creativity", "problem_solving"]
  )

  deftrait(:quality_focus,
    type: :operational,
    name: "Quality Focus",
    description: "Emphasis on producing high-quality outcomes",
    default: 0.7,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["quality", "excellence"]
  )

  deftrait(:autonomy,
    type: :operational,
    name: "Autonomy",
    description: "Preference for independent work and self-direction",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["independence", "self_management"]
  )

  # ============================================================================
  # RISK TRAITS (Decision-Making Under Uncertainty)
  # ============================================================================

  deftrait(:risk_tolerance,
    type: :risk,
    name: "Risk Tolerance",
    description: "Willingness to accept uncertainty and potential negative outcomes",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["risk", "uncertainty"]
  )

  deftrait(:cautiousness,
    type: :risk,
    name: "Cautiousness",
    description: "Tendency to carefully evaluate before acting",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["caution", "prudence"]
  )

  deftrait(:boldness,
    type: :risk,
    name: "Boldness",
    description: "Willingness to take decisive action in uncertain situations",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["boldness", "courage"]
  )

  deftrait(:conservative_approach,
    type: :risk,
    name: "Conservative Approach",
    description: "Preference for traditional, proven methods",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["conservative", "traditional"]
  )

  deftrait(:experimental_mindset,
    type: :risk,
    name: "Experimental Mindset",
    description: "Willingness to try new, unproven approaches",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["experimentation", "innovation"]
  )

  deftrait(:error_tolerance,
    type: :risk,
    name: "Error Tolerance",
    description: "Acceptance of mistakes as learning opportunities",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["learning", "resilience"]
  )

  deftrait(:calculated_risk_taking,
    type: :risk,
    name: "Calculated Risk-Taking",
    description: "Ability to assess and take appropriate measured risks",
    default: 0.6,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["analysis", "strategy"]
  )

  deftrait(:comfort_with_ambiguity,
    type: :risk,
    name: "Comfort with Ambiguity",
    description: "Ability to function effectively in unclear situations",
    default: 0.5,
    constraints: %{min: 0.0, max: 1.0, step: 0.05},
    tags: ["ambiguity", "uncertainty"]
  )

  # ============================================================================
  # COMPOSITE TRAITS (Calculated from Base Traits)
  # ============================================================================

  defcomposite(:rapport,
    name: "Rapport Building",
    description: "Overall ability to build positive relationships",
    weights: %{empathy: 0.4, open_mindedness: 0.3, trust: 0.3}
  )

  defcomposite(:problem_solving,
    name: "Problem Solving",
    description: "Overall problem-solving effectiveness",
    weights: %{
      analytical_thinking: 0.3,
      creative_thinking: 0.25,
      critical_thinking: 0.25,
      resourcefulness: 0.2
    }
  )

  defcomposite(:execution_excellence,
    name: "Execution Excellence",
    description: "Overall execution and delivery capability",
    weights: %{efficiency: 0.3, reliability: 0.3, quality_focus: 0.25, persistence: 0.15}
  )

  defcomposite(:innovation_potential,
    name: "Innovation Potential",
    description: "Capacity for innovative thinking and action",
    weights: %{
      creative_thinking: 0.35,
      experimental_mindset: 0.3,
      curiosity: 0.2,
      open_mindedness: 0.15
    }
  )

  defcomposite(:strategic_leadership,
    name: "Strategic Leadership",
    description: "Combined strategic and leadership capabilities",
    weights: %{
      leadership: 0.35,
      strategic_thinking: 0.3,
      systems_thinking: 0.2,
      decisiveness: 0.15
    }
  )

  defcomposite(:adaptive_resilience,
    name: "Adaptive Resilience",
    description: "Ability to adapt and persist through challenges",
    weights: %{adaptability: 0.4, persistence: 0.3, error_tolerance: 0.3}
  )
end
