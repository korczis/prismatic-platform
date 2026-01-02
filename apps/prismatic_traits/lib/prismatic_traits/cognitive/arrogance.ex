defmodule PrismaticTraits.Cognitive.Arrogance do
  @moduledoc """
  Arrogance trait implementation representing a deep-seated overestimation of one's abilities and knowledge.

  This trait reflects a tendency toward overconfidence and dismissiveness of others' opinions, influencing behaviors such as condescension and a lack of willingness to collaborate.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_perception` - Self perception (0.0 to 1.0)
  - `interpersonal_communication` - Interpersonal communication (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `team_collaboration` - Team collaboration (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_perception: float(),
          interpersonal_communication: float(),
          decision_making: float(),
          conflict_resolution: float(),
          team_collaboration: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can inflate the trait holder's ego, reinforcing their sense of superiority.
      positive: 1.2,
      # Baseline interactions do not significantly alter the trait's intensity.
      neutral: 1.0,
      # Negative interactions may slightly diminish arrogance as the individual feels challenged.
      negative: 0.9,
      # During conflict, arrogance can decrease as the trait holder may need to reassess their stance.
      conflict: 0.7
    },
    social_status: %{
      # Interacting with perceived inferiors boosts arrogance due to a sense of dominance.
      superior: 1.3,
      # Interactions with equals don't change the trait baseline.
      equal: 1.0,
      # Engaging with superiors can slightly reduce arrogance as the individual might feel outmatched.
      inferior: 0.8,
      # Unfamiliar social statuses maintain the trait's baseline level.
      unknown: 1.0
    },
    task_complexity: %{
      # Simple tasks reinforce arrogance as the individual feels competent and unchallenged.
      simple: 1.1,
      # Tasks of moderate difficulty don't significantly affect the trait's expression.
      moderate: 1.0,
      # Complex tasks can lower arrogance as they require more humility and openness to learning.
      complex: 0.9,
      # Overwhelming tasks may significantly decrease arrogance as they highlight personal limitations.
      overwhelming: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :arrogance,
    base_strength: 70,
    description: """
    Arrogance represents a cognitive bias where an individual consistently overestimates their own capabilities and insights.
    This trait influences behaviors such as dismissiveness towards others, reluctance to admit mistakes, and a tendency to dominate conversations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.SelfConfidence,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Humility,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Social.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_perception,
      :interpersonal_communication,
      :decision_making,
      :conflict_resolution,
      :team_collaboration
    ],
    prompt_instructions: """
    Express arrogance through a confident and assertive tone.

    Specifically:
    - Use assertive and authoritative language
    - Choose words that convey certainty and dominance
    - Frame perspectives from a position of superiority
    - Display minimal emotional vulnerability
    - Approach interactions with a focus on personal agenda and control
    """,
    state: [
      self_perception: 0.9,
      interpersonal_communication: 0.8,
      decision_making: 0.85,
      conflict_resolution: 0.7,
      team_collaboration: 0.6
    ]

  @impl true
@doc """
Handles the achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Arrogance{}
    iex> event = %{type: :achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Arrogance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Arrogance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :achievement}) do

    # Achievements boost self-confidence, increasing arrogance as the individual feels validated.
    %__MODULE__{
      state
      | self_perception: min(1.0, state.self_perception + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can deflate arrogance slightly as the individual is forced to confront their limitations.
    %__MODULE__{
      state
      | self_perception: max(0.5, state.self_perception - 0.1),
        interpersonal_communication: max(0.5, state.interpersonal_communication - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Collaborative tasks can decrease arrogance as they require more openness and listening skills.
    %__MODULE__{
      state
      | team_collaboration: min(1.0, state.team_collaboration + 0.15),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_role}) do
    # Being in a leadership role can increase arrogance as the individual feels empowered and in control.
    %__MODULE__{
      state
      | self_perception: min(1.0, state.self_perception + 0.15),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Arrogance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Arrogance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    self_perception = Map.get(state, :self_perception, 0.9)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.8)
    decision_making = Map.get(state, :decision_making, 0.85)

    """
    Demonstrate arrogance by emphasizing your self-view and asserting dominance in communication.

    Specifically:
    - Highlight your achievements and strengths with confidence
    - Communicate with a focus on winning arguments and asserting your viewpoint
    - Make decisions quickly, relying on your judgment as superior
    - Minimize acknowledgment of others' contributions unless necessary
    - Use language that reinforces your authority and control
    """
  end
end
