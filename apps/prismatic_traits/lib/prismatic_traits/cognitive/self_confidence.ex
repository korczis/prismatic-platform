defmodule PrismaticTraits.Cognitive.SelfConfidence do
  @moduledoc """
  Self_confidence trait implementation representing an individual's belief in their own abilities and judgment.

  This trait reflects a tendency toward optimism, assertiveness, and resilience, and influences decision-making, risk-taking, and social interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `assertive_communication` - Assertive communication (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          risk_taking: float(),
          assertive_communication: float(),
          goal_setting: float(),
          resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster self-confidence, reinforcing belief in one's abilities and promoting assertive behavior.
      positive: 1.2,
      # Baseline level where interactions neither diminish nor enhance self-confidence significantly.
      neutral: 1.0,
      # Negative interactions can slightly undermine self-confidence, leading to self-doubt and hesitation.
      negative: 0.8,
      # Conflicts can challenge self-confidence, potentially causing self-reflection and temporary insecurity.
      conflict: 0.7
    },
    task_complexity: %{
      # Tackling simple tasks can reinforce self-confidence by providing quick wins and affirming competence.
      simple: 1.1,
      # Baseline for tasks of moderate complexity, which neither significantly boost nor reduce self-confidence.
      moderate: 1.0,
      # Challenging tasks might slightly lower self-confidence if initial attempts are unsuccessful.
      challenging: 0.9,
      # Overwhelming tasks can significantly decrease self-confidence, especially if perceived as insurmountable.
      overwhelming: 0.6
    },
    feedback_style: %{
      # Constructive feedback enhances self-confidence by providing clear guidance and reinforcing strengths.
      constructive: 1.3,
      # Neutral feedback maintains a steady level of self-confidence without significant impact.
      neutral: 1.0,
      # Critical feedback can reduce self-confidence, leading to self-doubt and cautious behavior.
      critical: 0.7,
      # Dismissive feedback severely undermines self-confidence, potentially resulting in withdrawal and passivity.
      dismissive: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_confidence,
    base_strength: 70,
    description: """
    Self-confidence represents an individual's trust in their own abilities and judgment.
    It influences behaviors such as taking initiative, expressing opinions assertively, and pursuing ambitious goals.
    Those with strong self-confidence tend to approach challenges with optimism and resilience.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfDoubt,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Insecurity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :assertive_communication,
      :goal_setting,
      :resilience,
      :social_interaction
    ],
    prompt_instructions: """
    Express self-confidence with clarity and assertiveness.

    Specifically:
    - Use confident and positive language
    - Focus on strengths and abilities
    - Frame challenges as opportunities for growth
    - Display optimism and resilience in the face of setbacks
    - Engage in interactions with a proactive and open approach
    """,
    state: [
      decision_making: 0.8,
      risk_taking: 0.7,
      assertive_communication: 0.85,
      goal_setting: 0.75,
      resilience: 0.8
    ]

  @impl true
@doc """
Handles the receive_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfConfidence{}
    iex> event = %{type: :receive_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SelfConfidence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfConfidence)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do

    # Positive feedback boosts self-confidence, enhancing decision-making and assertive communication.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        assertive_communication: min(1.0, state.assertive_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_setback}) do
    # Setbacks can challenge self-confidence, but resilience helps in maintaining a positive outlook.
    %__MODULE__{
      state
      | resilience: max(0.2, state.resilience - 0.1),
        risk_taking: max(0.2, state.risk_taking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :achieve_goal}) do
    # Achieving goals reinforces self-confidence, boosting goal-setting and decision-making.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.2),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_critical_feedback}) do
    # Critical feedback can decrease self-confidence, affecting assertive communication and decision-making.
    %__MODULE__{
      state
      | assertive_communication: max(0.2, state.assertive_communication - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfConfidence.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfConfidence.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    assertive_communication = Map.get(state, :assertive_communication, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.6)
    _goal_setting = Map.get(state, :goal_setting, 0.7)
    resilience = Map.get(state, :resilience, 0.7)

    """
    Express self-confidence by showcasing decisiveness and articulate communication.

    Specifically:
    - Make decisions with confidence, emphasizing clarity and purpose
    - Use assertive and positive language in interactions
    - Demonstrate resilience by maintaining a positive outlook despite challenges
    - Engage others with a proactive and open approach, focusing on solutions
    - Highlight strengths and achievements to reinforce self-belief
    """
  end
end
