defmodule PrismaticTraits.Cognitive.AvoidantDecisionMaking do
  @moduledoc """
  Avoidant_decision_making trait implementation representing a tendency to evade direct decision-making due to fear of negative outcomes and conflict.

  This trait reflects a tendency toward procrastination and hesitation and influences behaviors such as reluctance to take direct action and preference for avoiding confrontational situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `procrastination_level` - Procrastination level (0.0 to 1.0)
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `conflict_aversion` - Conflict aversion (0.0 to 1.0)
  - `anxiety_management` - Anxiety management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          procrastination_level: float(),
          decision_making_speed: float(),
          conflict_aversion: float(),
          anxiety_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides reassurance, reducing anxiety and allowing for more decisive actions.
      positive: 1.2,
      # Baseline interaction does not sway the decision-making process significantly.
      neutral: 1.0,
      # Negative interactions increase anxiety, causing further avoidance and indecisiveness.
      negative: 0.8,
      # During conflict, avoidance is heightened, leading to a preference for withdrawal or deferral.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks reduce perceived risk, allowing slightly more decisive behavior.
      simple: 1.1,
      # Baseline complexity maintains usual levels of avoidance.
      moderate: 1.0,
      # Complex tasks increase perceived risk, leading to greater avoidance.
      complex: 0.9,
      # Overwhelming tasks trigger a strong avoidance response, potentially leading to paralysis by analysis.
      overwhelming: 0.7
    },
    decision_consequence: %{
      # Low-stakes decisions are easier, reducing avoidance behavior.
      low_stakes: 1.2,
      # Baseline for typical decision-making.
      medium_stakes: 1.0,
      # High-stakes decisions increase anxiety, promoting avoidance.
      high_stakes: 0.8,
      # Critical decisions amplify fear of failure, leading to significant avoidance.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :avoidant_decision_making,
    # Reflects a strong default tendency towards avoidance in decision-making
    base_strength: 70,
    description: """
    The avoidant_decision_making trait represents a cognitive pattern characterized by hesitancy and procrastination due to the fear of negative outcomes.

    Individuals with this trait often exhibit behaviors such as deferring decisions, avoiding conflict, and displaying reluctance to take direct action. Communication styles might be indirect, with a tendency to deflect or defer decision-making responsibilities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IntrospectiveThinking,
      PrismaticTraits.Cognitive.ReflectiveAnalysis,
      PrismaticTraits.Emotional.SelfAwareness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveAction,
      PrismaticTraits.Social.AssertiveCommunication,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :conflict_aversion,
      :risk_assessment,
      :procrastination_tendency,
      :anxiety_management
    ],
    prompt_instructions: """
    Express avoidant_decision_making by emphasizing indirect approaches and cautious language.

    Specifically:
    - Use a tentative tone and avoid definitive statements
    - Choose words that reflect uncertainty and exploration of options
    - Frame decisions as collaborative and open-ended
    - Express emotions subtly, focusing on internal concerns
    - Approach interactions with a gentle, non-confrontational manner
    """,
    state: [
      procrastination_level: 0.7,
      decision_making_speed: 0.5,
      conflict_aversion: 0.8,
      anxiety_management: 0.6
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AvoidantDecisionMaking{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.AvoidantDecisionMaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AvoidantDecisionMaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement can decrease avoidance by boosting confidence and reducing anxiety
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        anxiety_management: min(1.0, state.anxiety_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback heightens avoidance due to increased fear of failure and conflict
    %__MODULE__{
      state
      | procrastination_level: min(1.0, state.procrastination_level + 0.15),
        conflict_aversion: min(1.0, state.conflict_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions increase perceived risk, leading to higher avoidance and procrastination
    %__MODULE__{
      state
      | procrastination_level: min(1.0, state.procrastination_level + 0.2),
        decision_making_speed: max(0.3, state.decision_making_speed - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AvoidantDecisionMaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AvoidantDecisionMaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    procrastination_level = Map.get(state, :procrastination_level, 0.7)
    decision_making_speed = Map.get(state, :decision_making_speed, 0.5)
    _conflict_aversion = Map.get(state, :conflict_aversion, 0.8)
    anxiety_management = Map.get(state, :anxiety_management, 0.6)

    """
    Navigate avoidant_decision_making by maintaining a calm demeanor and focusing on gradual progress.

    Specifically:
    - Acknowledge the challenges in decision-making with empathy and patience
    - Allow for extended consideration time to manage procrastination levels
    - Encourage small steps to improve decision-making speed gradually
    - Focus on techniques to enhance anxiety management, such as mindfulness
    - Use language that supports a non-judgmental and exploratory mindset
    """
  end
end
