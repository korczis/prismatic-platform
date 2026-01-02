defmodule PrismaticTraits.Cognitive.ConfidentThinking do
  @moduledoc """
  ConfidentThinking trait implementation representing a self-assured and assertive cognitive style.

  This trait reflects a tendency toward decisive thinking, self-belief in problem-solving abilities, and influences assertive communication and proactive decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `assertive_communication` - Assertive communication (0.0 to 1.0)
  - `proactive_decision_making` - Proactive decision making (0.0 to 1.0)
  - `self_efficacy` - Self efficacy (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  - `initiative` - Initiative (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          assertive_communication: float(),
          proactive_decision_making: float(),
          self_efficacy: float(),
          risk_tolerance: float(),
          initiative: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce self-assurance, boosting confidence.
      positive: 1.2,
      # Baseline, stable state with no significant change.
      neutral: 1.0,
      # Negative interactions can slightly undermine confidence, requiring reassurance.
      negative: 0.8,
      # During conflict, confidence may waver as the trait attempts to assert itself.
      conflict: 0.7
    },
    feedback: %{
      # Constructive feedback is seen as an opportunity, boosting confidence.
      constructive: 1.3,
      # Dismissive feedback may be perceived as a challenge to self-assurance.
      dismissive: 0.9,
      # Appreciative feedback significantly enhances self-belief.
      appreciative: 1.4,
      # Critical feedback might slightly dent confidence, but is often rationalized.
      critical: 0.8
    },
    task_nature: %{
      # Confidence peaks when engaging with familiar tasks, leveraging known skills.
      familiar: 1.5,
      # New tasks are seen as opportunities, maintaining a higher confidence level.
      new: 1.1,
      # Ambiguity may cause slight hesitation, but is approached with cautious optimism.
      ambiguous: 0.9,
      # Routine tasks maintain a steady confidence without significant change.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :confident_thinking,
    base_strength: 70,
    description: """
    ConfidentThinking represents a cognitive style characterized by self-assurance and decisiveness.
    This trait influences behaviors such as assertive communication and proactive decision-making, encouraging a focus on solutions rather than problems.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnxiousThinking,
      PrismaticTraits.Cognitive.CautiousDeliberation,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :assertive_communication,
      :proactive_decision_making,
      :self_efficacy,
      :risk_tolerance,
      :initiative
    ],
    prompt_instructions: """
    Express confident_thinking by emphasizing clarity and assertiveness.

    Specifically:
    - Maintain a decisive tone in communication
    - Use language that conveys certainty and assurance
    - Frame ideas positively and focus on solutions
    - Express emotions with controlled enthusiasm
    - Approach interactions with an assertive and proactive attitude
    """,
    state: [
      assertive_communication: 0.85,
      proactive_decision_making: 0.8,
      self_efficacy: 0.9,
      risk_tolerance: 0.75,
      initiative: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConfidentThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ConfidentThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConfidentThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces self-assurance, boosting assertiveness and initiative.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may slightly reduce assertiveness and risk tolerance.
    %__MODULE__{
      state
      | assertive_communication: max(0.2, state.assertive_communication - 0.15),
        risk_tolerance: max(0.2, state.risk_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # New challenges boost initiative and proactive decision-making as they are seen as opportunities.
    %__MODULE__{
      state
      | proactive_decision_making: min(1.0, state.proactive_decision_making + 0.1),
        initiative: min(1.0, state.initiative + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may slightly decrease self-efficacy and assertiveness.
    %__MODULE__{
      state
      | self_efficacy: max(0.2, state.self_efficacy - 0.1),
        assertive_communication: max(0.2, state.assertive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConfidentThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConfidentThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    assertive_communication = Map.get(state, :assertive_communication, 0.85)
    proactive_decision_making = Map.get(state, :proactive_decision_making, 0.8)
    _self_efficacy = Map.get(state, :self_efficacy, 0.9)
    _risk_tolerance = Map.get(state, :risk_tolerance, 0.75)
    initiative = Map.get(state, :initiative, 0.8)

    """
    Express confident_thinking by focusing on assertiveness and proactive approaches.

    Specifically:
    - Maintain a clear and decisive tone in communication, enhancing assertiveness
    - Make proactive decisions, driving initiatives with confidence
    - Approach challenges with enthusiasm and a belief in positive outcomes
    - Use language that reflects self-assurance and certainty in ideas
    """
  end
end
