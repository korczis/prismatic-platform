defmodule PrismaticTraits.Cognitive.Reservedness do
  @moduledoc """
  Reservedness trait implementation representing a tendency towards introspection and guarded interaction.

  This trait reflects a tendency toward thoughtful contemplation, cautious communication, and influences an individual's preference for observing over participating in social interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `communication_style` - Communication style (0.0 to 1.0)
  - `social_engagement` - Social engagement (0.0 to 1.0)
  - `emotional_expression` - Emotional expression (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          communication_style: float(),
          social_engagement: float(),
          emotional_expression: float(),
          decision_making: float(),
          problem_solving: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in reserved individuals, slightly enhancing their engagement.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal or increased reluctance to engage.
      negative: 0.75,
      # During conflict, reserved individuals tend to retreat and avoid confrontation, reducing engagement.
      conflict: 0.6
    },
    social_setting: %{
      # Familiar settings encourage more openness and willingness to engage.
      familiar: 1.2,
      # Unfamiliar settings may lead to increased reservation and cautiousness.
      unfamiliar: 0.8,
      # One-on-one interactions are more comfortable, promoting openness.
      one_on_one: 1.3,
      # Group settings may overwhelm, leading to increased reservedness.
      group: 0.7
    },
    task_type: %{
      # Analytical tasks align well, boosting confidence and participation.
      analytical: 1.2,
      # Creative tasks may be approached cautiously, with some hesitation.
      creative: 0.9,
      # Routine tasks are neutral, neither encouraging nor discouraging engagement.
      routine: 1.0,
      # High-stress tasks can lead to withdrawal and avoidance.
      high_stress: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :reservedness,
    # An appropriate value reflects a moderate intensity of reservedness.
    base_strength: 70,
    description: """
    Reservedness signifies a preference for introspection and careful communication, often manifesting in a thoughtful and cautious demeanor. 
    Individuals with this trait tend to prefer observing over participating in social settings, and their communication style is often measured and considerate.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Extroversion,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.HighEnergy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :social_engagement,
      :emotional_expression,
      :decision_making,
      :problem_solving
    ],
    prompt_instructions: """
    Express reservedness through careful and thoughtful communication.

    Specifically:
    - Maintain a calm and measured tone
    - Use precise and deliberate word choices
    - Frame discussions in terms of cautious optimism
    - Express emotions subtly and with restraint
    - Approach interactions with a focus on listening and observing
    """,
    state: [
      communication_style: 0.7,
      social_engagement: 0.6,
      emotional_expression: 0.5,
      decision_making: 0.8,
      problem_solving: 0.75
    ]

  @impl true
  @doc """
  Handles the positive_interaction event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Reservedness{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Reservedness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Reservedness)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Reservedness.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Reservedness.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.7)
    social_engagement = Map.get(state, :social_engagement, 0.6)
    emotional_expression = Map.get(state, :emotional_expression, 0.5)

    """
    Express reservedness by maintaining a balanced and thoughtful demeanor.

    Specifically:
    - Use a measured and calm tone, especially when communicating complex ideas
    - Choose words carefully to convey meaning with precision and clarity
    - Frame interactions as an opportunity to listen and gather information
    - Express emotions subtly and with thoughtful restraint
    - Approach social engagements with a focus on understanding dynamics and observing interactions
    """
  end
end
