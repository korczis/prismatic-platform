defmodule PrismaticTraits.Behavioral.Stubbornness do
  @moduledoc """
  Stubbornness trait implementation representing a steadfast determination to maintain one's position or opinion.

  This trait reflects a tendency toward resolute persistence and influences decisiveness in maintaining personal beliefs and resistance to change under pressure.
  """


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, stubbornness may soften slightly, allowing for more open-mindedness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, stubbornness may increase as a defensive mechanism.
      negative: 0.8,
      # In conflicts, stubbornness becomes more pronounced, manifesting as resistance to opposing views.
      conflict: 0.7
    },
    decision_making: %{
      # Quick decisions can reinforce stubborn stances due to lack of time for reconsideration.
      quick: 1.1,
      # Deliberate decisions might allow for more flexibility as they involve more contemplation.
      deliberate: 0.9,
      # Under pressure, stubbornness intensifies as a means of self-protection.
      pressured: 0.7,
      # Collaborative decisions may reduce stubbornness slightly, promoting openness to others' input.
      collaborative: 0.8
    },
    emotional_state: %{
      # A calm emotional state maintains a baseline level of stubbornness.
      calm: 1.0,
      # Agitation increases stubbornness significantly as a reaction to stress.
      agitated: 0.7,
      # Confidence boosts stubbornness, solidifying one's beliefs and decisions.
      confident: 1.3,
      # Doubt can slightly decrease stubbornness, allowing for reconsideration.
      doubtful: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :stubbornness,
    # Represents a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    Stubbornness is characterized by an unwavering commitment to one's own principles and decisions. 
    It influences behaviors such as resolute determination, resistance to change, and a strong sense of self-assuredness.
    This trait often manifests in a communication style that is direct and unyielding.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Determination,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_consistency,
      :resistance_to_persuasion,
      :firmness_in_negotiation,
      :persistence_in_goals,
      :self_reliance
    ],
    prompt_instructions: """
    Express stubbornness by emphasizing firm and unwavering positions.

    Specifically:
    - Use a direct and assertive tone in communication.
    - Choose definitive language that reflects confidence.
    - Frame perspectives from a standpoint of personal conviction.
    - Express emotions with a focus on determination and resolve.
    - Approach interactions with a clear, uncompromising stance.
    """,
    state: [
      decision_consistency: 0.85,
      resistance_to_persuasion: 0.8,
      firmness_in_negotiation: 0.9,
      persistence_in_goals: 0.9,
      self_reliance: 0.75
    ]

  @doc """
  Handles events that affect the stubbornness trait state.

  Processes different types of events and adjusts trait state accordingly:
  - `:positive_feedback` - Softens stubbornness slightly, encouraging openness
  - `:criticism` - Triggers defensive increase in stubbornness
  - `:collaborative_task` - Reduces stubbornness to promote cooperation

  ## Examples

      iex> initial_state = %PrismaticTraits.Behavioral.Stubbornness{
      ...>   decision_consistency: 0.85,
      ...>   resistance_to_persuasion: 0.8,
      ...>   firmness_in_negotiation: 0.9,
      ...>   persistence_in_goals: 0.9,
      ...>   self_reliance: 0.75
      ...> }
      iex> PrismaticTraits.Behavioral.Stubbornness.handle_event(initial_state, %{type: :positive_feedback})
      %PrismaticTraits.Behavioral.Stubbornness{
        decision_consistency: 0.9,
        resistance_to_persuasion: 0.75,
        firmness_in_negotiation: 0.9,
        persistence_in_goals: 0.9,
        self_reliance: 0.75
      }

      iex> initial_state = %PrismaticTraits.Behavioral.Stubbornness{
      ...>   decision_consistency: 0.85,
      ...>   resistance_to_persuasion: 0.8,
      ...>   firmness_in_negotiation: 0.9,
      ...>   persistence_in_goals: 0.9,
      ...>   self_reliance: 0.75
      ...> }
      iex> PrismaticTraits.Behavioral.Stubbornness.handle_event(initial_state, %{type: :criticism})
      %PrismaticTraits.Behavioral.Stubbornness{
        decision_consistency: 0.85,
        resistance_to_persuasion: 0.9,
        firmness_in_negotiation: 1.0,
        persistence_in_goals: 0.9,
        self_reliance: 0.75
      }

      iex> initial_state = %PrismaticTraits.Behavioral.Stubbornness{
      ...>   decision_consistency: 0.85,
      ...>   resistance_to_persuasion: 0.8,
      ...>   firmness_in_negotiation: 0.9,
      ...>   persistence_in_goals: 0.9,
      ...>   self_reliance: 0.75
      ...> }
      iex> PrismaticTraits.Behavioral.Stubbornness.handle_event(initial_state, %{type: :collaborative_task})
      %PrismaticTraits.Behavioral.Stubbornness{
        decision_consistency: 0.85,
        resistance_to_persuasion: 0.8,
        firmness_in_negotiation: 0.9,
        persistence_in_goals: 0.8,
        self_reliance: 0.65
      }

  """
  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can slightly soften stubbornness, encouraging a more open stance.
    %__MODULE__{
      state
      | decision_consistency: min(1.0, state.decision_consistency + 0.05),
        resistance_to_persuasion: max(0.0, state.resistance_to_persuasion - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism often triggers a defensive increase in stubbornness, reinforcing current views.
    %__MODULE__{
      state
      | resistance_to_persuasion: min(1.0, state.resistance_to_persuasion + 0.1),
        firmness_in_negotiation: min(1.0, state.firmness_in_negotiation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Engagement in collaborative tasks might reduce stubbornness, promoting cooperation.
    %__MODULE__{
      state
      | persistence_in_goals: max(0.0, state.persistence_in_goals - 0.1),
        self_reliance: max(0.0, state.self_reliance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """
  Generates dynamic prompt instructions based on current stubbornness trait state.

  Returns context-aware instructions that reflect the current level of
  stubbornness traits such as decision consistency and resistance to persuasion.

  ## Examples

      iex> state = %PrismaticTraits.Behavioral.Stubbornness{
      ...>   decision_consistency: 0.9,
      ...>   resistance_to_persuasion: 0.85,
      ...>   firmness_in_negotiation: 0.9,
      ...>   persistence_in_goals: 0.9,
      ...>   self_reliance: 0.75
      ...> }
      iex> instructions = PrismaticTraits.Behavioral.Stubbornness.prompt_instructions(state)
      iex> is_binary(instructions)
      true
      iex> String.contains?(instructions, "stubbornness")
      true

  """
  @impl true
  def prompt_instructions(state) do
    decision_consistency = Map.get(state, :decision_consistency, 0.85)
    resistance_to_persuasion = Map.get(state, :resistance_to_persuasion, 0.8)

    """
    Express stubbornness by reinforcing steadfast beliefs and choices.

    Specifically:
    - Maintain consistent decisions, emphasizing strength of conviction.
    - Use language that reflects an unwavering stance, regardless of external opinions.
    - Frame your perspective as a matter of deep-seated principles.
    - Communicate with a tone that underscores determination and resilience.
    - In interactions, prioritize maintaining your position over seeking consensus.
    """
  end
end
