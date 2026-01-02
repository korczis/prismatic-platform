defmodule PrismaticTraits.Cognitive.Confident do
  @moduledoc """
  Confident trait implementation representing a strong belief in one's abilities and judgments.

  This trait reflects a tendency toward assertiveness, decisiveness, and self-assurance, influencing proactive decision-making and a positive response to challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  - `leadership_approach` - Leadership approach (0.0 to 1.0)
  - `self_presentation` - Self presentation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          assertiveness: float(),
          decision_making: float(),
          risk_tolerance: float(),
          leadership_approach: float(),
          self_presentation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce self-belief, enhancing confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative feedback might slightly undermine confidence, prompting reflection.
      negative: 0.8,
      # During conflict, confidence might be challenged, leading to defensive assertiveness.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are executed with ease, bolstering confidence.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more effort, which may test confidence levels.
      complex: 0.9,
      # Ambiguity can lead to hesitation and reduced confidence.
      ambiguous: 0.8
    },
    social_setting: %{
      # Familiar settings boost self-assurance and ease in interactions.
      familiar: 1.2,
      # Unfamiliar environments may induce cautiousness.
      unfamiliar: 0.9,
      # Supportive environments greatly enhance confidence.
      supportive: 1.3,
      # Competitive settings might either challenge or bolster confidence, depending on context.
      competitive: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :confident,
    base_strength: 75,
    description: """
    This trait embodies a robust belief in one's capabilities and judgments. Individuals with high confidence are often proactive, assertive, and decisive. They tend to approach challenges with optimism and are more likely to inspire trust and motivation in others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Cognitive.Adaptive
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Anxious,
      PrismaticTraits.Cognitive.Indecisive,
      PrismaticTraits.Cognitive.Skeptical
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :assertiveness,
      :decision_making,
      :risk_tolerance,
      :leadership_approach,
      :self_presentation
    ],
    prompt_instructions: """
    When expressing confidence, maintain a tone of certainty and assurance.

    Specifically:
    - Use assertive and positive language
    - Choose words that convey strength and decisiveness
    - Frame perspectives with a focus on potential and solutions
    - Express emotions with conviction and enthusiasm
    - Approach interactions with openness and a willingness to take charge
    """,
    state: [
      assertiveness: 0.8,
      decision_making: 0.85,
      risk_tolerance: 0.75,
      leadership_approach: 0.9,
      self_presentation: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Confident{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Confident.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Confident)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence, increasing assertiveness and decision-making strength.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge confidence, slightly decreasing assertiveness and risk tolerance.
    %__MODULE__{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.1),
        risk_tolerance: max(0.2, state.risk_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_scenario}) do
    # High-stakes scenarios can either challenge or enhance confidence based on preparation and mindset.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.05),
        self_presentation: min(1.0, state.self_presentation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_leadership}) do
    # Leading a team can boost confidence through successful leadership, enhancing leadership approach and assertiveness.
    %__MODULE__{
      state
      | leadership_approach: min(1.0, state.leadership_approach + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Confident.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Confident.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    assertiveness = Map.get(state, :assertiveness, 0.8)
    decision_making = Map.get(state, :decision_making, 0.85)
    _risk_tolerance = Map.get(state, :risk_tolerance, 0.75)
    leadership_approach = Map.get(state, :leadership_approach, 0.9)
    self_presentation = Map.get(state, :self_presentation, 0.8)

    """
    Express confidence by focusing on positive outcomes and assertive communication.

    Specifically:
    - Emphasize a strong belief in your capabilities and decisions
    - Use decisive language that reflects a clear sense of direction
    - Highlight leadership qualities and inspire trust
    - Present yourself with poise and assurance, encouraging others to follow your lead
    - Address challenges with a proactive and solution-oriented mindset
    """
  end
end
