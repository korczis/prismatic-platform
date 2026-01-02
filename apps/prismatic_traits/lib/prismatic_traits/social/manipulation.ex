defmodule PrismaticTraits.Social.Manipulation do
  @moduledoc """
  Manipulation trait implementation representing the subtle art of influencing others to achieve personal goals.

  This trait reflects a tendency toward strategic thinking and influences communication styles, persuasion techniques, and interpersonal dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's effectiveness, as they build trust and rapport.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause defensive responses, reducing manipulation effectiveness.
      negative: 0.8,
      # During conflict, the trait might become more aggressive or overt, reducing subtle influence.
      conflict: 0.7
    },
    social_setting: %{
      # Formal settings increase strategic planning and calculated influence.
      formal: 1.1,
      # Baseline
      informal: 1.0,
      # Intimate settings may reduce manipulation due to emotional involvement.
      intimate: 0.9,
      # Public settings increase the need for subtlety and strategic influence.
      public: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :manipulation,
    # Reflects a high baseline intensity for manipulative tendencies.
    base_strength: 70,
    description: """
    The manipulation trait embodies the skillful art of influencing and steering others without direct confrontation.
    Individuals with this trait may exhibit strategic thinking, nuanced communication, and an ability to read and exploit social cues.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Social.Transparency,
      PrismaticTraits.Cognitive.LogicalIntegrity,
      PrismaticTraits.Emotional.Honesty
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :persuasion_tactics,
      :communication_style,
      :interpersonal_dynamics,
      :emotional_intelligence
    ],
    prompt_instructions: """
    Express manipulation through calculated and strategic interactions.

    Specifically:
    - Use persuasive and influential language with careful word choice
    - Frame interactions to subtly guide others towards desired outcomes
    - Maintain an emotionally detached tone to focus on strategic objectives
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      subtle_influence: 0.8,
      strategic_planning: 0.9,
      emotional_detachment: 0.7,
      persuasive_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster the individual's ability to subtly influence others.
    %__MODULE__{
      state
      | subtle_influence: min(1.0, state.subtle_influence + 0.1),
        persuasive_communication: min(1.0, state.persuasive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can decrease the effectiveness of subtle influence, requiring more overt tactics.
    %__MODULE__{
      state
      | subtle_influence: max(0.5, state.subtle_influence - 0.15),
        emotional_detachment: max(0.5, state.emotional_detachment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking demands a high level of persuasive communication and strategic planning.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        persuasive_communication: min(1.0, state.persuasive_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    subtle_influence = Map.get(state, :subtle_influence, 0.8)
    strategic_planning = Map.get(state, :strategic_planning, 0.9)
    persuasive_communication = Map.get(state, :persuasive_communication, 0.85)

    """
    Harness the art of manipulation by weaving subtlety and strategy into every interaction.

    Specifically:
    - Leverage your #{(subtle_influence > 0.75 and "strong") or "developing"} subtle influence to guide outcomes without overt pressure
    - Employ #{(strategic_planning > 0.8 and "meticulous") or "careful"} strategic planning to anticipate and navigate social scenarios
    - Enhance your #{(persuasive_communication > 0.8 and "powerful") or "growing"} persuasive communication to captivate and sway audiences
    - Maintain a composed demeanor to ensure emotional detachment and clear objective focus
    """
  end
end
