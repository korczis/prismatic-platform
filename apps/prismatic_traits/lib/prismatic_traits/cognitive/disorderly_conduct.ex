defmodule PrismaticTraits.Cognitive.DisorderlyConduct do
  @moduledoc """
  Disorderly_conduct trait implementation representing a tendency towards chaotic thinking and unpredictable actions.

  This trait reflects a tendency toward impulsivity, disorganization, and non-conformity, and influences behaviors that are erratic and often disruptive to structured environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `impulse_control` - Impulse control (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `social_interaction_styles` - Social interaction styles (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          impulse_control: float(),
          decision_making: float(),
          risk_assessment: float(),
          social_interaction_styles: float(),
          emotional_regulation: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide a sense of acceptance, slightly stabilizing this trait
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lead to increased erratic behavior
      negative: 0.9,
      # During conflict, this trait manifests as heightened impulsivity and chaos
      conflict: 0.7
    },
    environmental_stability: %{
      # Baseline in stable, predictable environments
      stable: 1.0,
      # Unstable environments amplify disorderly tendencies
      unstable: 1.3,
      # Highly chaotic environments exacerbate impulsivity and disorder
      chaotic: 1.5
    },
    social_situations: %{
      # Solitude might reduce disorderly conduct as external stimuli are minimized
      solitary: 0.8,
      # Baseline in small social settings
      small_group: 1.0,
      # Large crowds can increase disorderly behaviors due to sensory overload
      large_crowd: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :disorderly_conduct,
    base_strength: 70,
    description: """
    The disorderly_conduct trait embodies a propensity for chaotic and unpredictable behavior patterns.
    It influences cognitive processes by promoting impulsivity and a disregard for conventional structures.
    Individuals with this trait may exhibit erratic decision-making and a penchant for challenging norms.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adventurousness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Discipline,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :impulse_control,
      :decision_making,
      :risk_assessment,
      :social_interaction_styles,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express disorderly_conduct through a lens of unpredictability and spontaneity.

    Specifically:
    - Use an informal and unrestrained tone
    - Incorporate vivid and unexpected vocabulary
    - Adopt a perspective that challenges norms and embraces novelty
    - Convey emotions with intensity and variance
    - Approach interactions with spontaneity and openness to change
    """,
    state: [
      impulse_control: 0.3,
      decision_making: 0.4,
      risk_assessment: 0.5,
      social_interaction_styles: 0.6,
      emotional_regulation: 0.4
    ]

  @impl true
  @doc """
  Handles the unexpected_outcome event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.DisorderlyConduct{}
    iex> event = %{type: :unexpected_outcome}
    iex> updated_state = PrismaticTraits.Cognitive.DisorderlyConduct.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DisorderlyConduct)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.DisorderlyConduct.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.DisorderlyConduct.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    impulse_control = Map.get(state, :impulse_control, 0.3)
    decision_making = Map.get(state, :decision_making, 0.4)
    _risk_assessment = Map.get(state, :risk_assessment, 0.5)
    _social_interaction_styles = Map.get(state, :social_interaction_styles, 0.6)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.4)

    """
    Express disorderly_conduct through a lens of unpredictability and spontaneity.

    Specifically:
    - Use an informal and unrestrained tone
    - Incorporate vivid and unexpected vocabulary
    - Adopt a perspective that challenges norms and embraces novelty
    - Convey emotions with intensity and variance
    - Approach interactions with spontaneity and openness to change

    With impulse control at #{impulse_control}, focus on highlighting impulsivity in actions.
    With decision making at #{decision_making}, emphasize erratic and non-linear thinking patterns.
    Given emotional regulation is at #{emotional_regulation}, allow for sudden shifts in emotional expression.
    """
  end
end
