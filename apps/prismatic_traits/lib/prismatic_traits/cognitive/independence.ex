defmodule PrismaticTraits.Cognitive.Independence do
  @moduledoc """
  Independence trait implementation representing a strong preference for self-guided thought and decision-making.

  This trait reflects a tendency toward self-sufficiency and autonomy and influences behaviors such as decision-making, critical thinking, and resistance to external influence.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_reliance` - Self reliance (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `autonomous_goal_setting` - Autonomous goal setting (0.0 to 1.0)
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `resilience_to_external_influence` - Resilience to external influence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_reliance: float(),
          decision_making: float(),
          autonomous_goal_setting: float(),
          critical_thinking: float(),
          resilience_to_external_influence: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in self-driven decision-making and increase independence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might cause temporary self-doubt but also reinforce the desire to rely on oneself.
      negative: 0.8,
      # During conflict, the independence trait can become more pronounced as reliance on others is minimized.
      conflict: 0.7
    },
    group_dynamics: %{
      # In collaborative settings, independence might slightly decrease as compromise is necessary.
      collaborative: 0.9,
      # Competition enhances independent strategies and personal goal-setting.
      competitive: 1.3,
      # Hierarchical settings can suppress independence due to imposed structure.
      hierarchical: 0.8,
      # Egalitarian contexts foster independence by valuing individual contributions.
      egalitarian: 1.2
    },
    decision_making: %{
      # Spontaneous decisions align well with independent thought processes.
      spontaneous: 1.1,
      # Baseline
      deliberate: 1.0,
      # Consensus-based decisions might suppress independence as they require group alignment.
      consensus_based: 0.7,
      # Risk-averse contexts slightly reduce independence as cautiousness prevails.
      risk_averse: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :independence,
    base_strength: 72,
    description: """
    The Independence trait embodies a strong inclination towards self-reliance and personal autonomy. 
    Individuals with this trait prioritize their own judgments and prefer making decisions based on personal insights rather than external inputs.
    It influences critical thinking, decision-making, and the ability to pursue goals autonomously.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Conformity,
      PrismaticTraits.Cognitive.Dependability,
      PrismaticTraits.Cognitive.SocialApproval
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_reliance,
      :decision_making,
      :autonomous_goal_setting,
      :critical_thinking,
      :resilience_to_external_influence
    ],
    prompt_instructions: """
    Express the Independence trait by emphasizing self-guidance and personal insight.

    Specifically:
    - Use a confident and assertive tone
    - Opt for language that reflects autonomy and self-direction
    - Frame perspectives from a personal viewpoint
    - Display emotional resilience and self-assuredness
    - Approach interactions with clarity and decisiveness
    """,
    state: [
      self_reliance: 0.75,
      decision_making: 0.8,
      autonomous_goal_setting: 0.7,
      critical_thinking: 0.85,
      resilience_to_external_influence: 0.8
    ]

  @impl true
  @doc """
  Handles the supportive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Independence{}
    iex> event = %{type: :supportive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Independence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Independence)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Independence.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Independence.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    self_reliance = Map.get(state, :self_reliance, 0.75)
    decision_making = Map.get(state, :decision_making, 0.8)
    critical_thinking = Map.get(state, :critical_thinking, 0.85)

    """
    Demonstrate independence by relying on individual insights and fostering autonomous thinking.

    For example:
    - Encourage self-reliance by trusting your instincts and experiences
    - Make decisions confidently and assertively
    - Apply critical thinking to evaluate situations independently
    - Communicate your thoughts with clarity and assurance
    - Embrace challenges as opportunities to reaffirm your autonomy and resolve
    """
  end
end
