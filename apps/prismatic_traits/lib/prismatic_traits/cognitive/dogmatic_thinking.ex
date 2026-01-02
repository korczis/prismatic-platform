defmodule PrismaticTraits.Cognitive.DogmaticThinking do
  @moduledoc """
  Dogmatic thinking trait implementation representing a tendency toward rigid belief systems and inflexible viewpoints.

  This trait reflects a tendency toward unwavering adherence to established beliefs and influences a person's resistance to new ideas and adaptability to changing environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `belief_rigidity` - Belief rigidity (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `cognitive_flexibility` - Cognitive flexibility (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          belief_rigidity: float(),
          adaptability: float(),
          conflict_resolution: float(),
          cognitive_flexibility: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may reinforce existing beliefs, further entrenching dogmatic views.
      positive: 1.2,
      # Neutral interactions have no significant impact on this trait.
      neutral: 1.0,
      # Negative interactions may challenge beliefs but often result in defensiveness.
      negative: 0.8,
      # During conflict, this trait may lead to stronger adherence to existing views.
      conflict: 0.7
    },
    environment_stability: %{
      # In stable environments, dogmatic thinking may seem justified and strengthened.
      stable: 1.1,
      # In changing environments, this trait may find it challenging to adapt quickly.
      changing: 0.9,
      # In chaotic environments, dogmatic thinking could lead to significant stress and resistance.
      chaotic: 0.7,
      # Innovative settings might challenge dogmatic thinking, although it may resist new ideas.
      innovative: 0.8
    },
    social_pressure: %{
      # Supportive social pressure can reinforce dogmatic beliefs.
      supportive: 1.3,
      # Indifferent social pressure has no significant effect on this trait.
      indifferent: 1.0,
      # Challenging social pressure can push this trait to re-evaluate but often increases resistance.
      challenging: 0.6,
      # Oppressive pressure can either harden dogmatic views or eventually cause cracks.
      oppressive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dogmatic_thinking,
    # Reflects a strong inclination towards maintaining rigid beliefs
    base_strength: 70,
    description: """
    Dogmatic thinking represents a cognitive style characterized by rigid adherence to one's beliefs and resistance to change.
    Individuals with this trait may exhibit behaviors such as dismissing alternative viewpoints, emphasizing tradition, and resisting innovative ideas.
    This trait influences communication styles by promoting assertive and often uncompromising expression of one's views.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OrderlyThinking,
      PrismaticTraits.Cognitive.DetailedPlanning,
      PrismaticTraits.Cognitive.Confidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AdaptableThinking,
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :belief_rigidity,
      :adaptability,
      :conflict_resolution,
      :cognitive_flexibility,
      :communication_style
    ],
    prompt_instructions: """
    Express dogmatic thinking by focusing on unwavering belief systems and assertive expression.

    Specifically:
    - Maintain a firm and confident tone
    - Use decisive and assertive language
    - Frame perspectives from a position of certainty and authority
    - Convey emotions with clarity and intensity
    - Approach interactions with a focus on conviction and steadfastness
    """,
    state: [
      belief_rigidity: 0.85,
      adaptability: 0.4,
      conflict_resolution: 0.5,
      cognitive_flexibility: 0.3,
      communication_style: 0.9
    ]

  @impl true
@doc """
Handles the challenge_beliefs event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DogmaticThinking{}
    iex> event = %{type: :challenge_beliefs}
    iex> updated_state = PrismaticTraits.Cognitive.DogmaticThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DogmaticThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :challenge_beliefs}) do

    # When beliefs are challenged, individuals may either reinforce their positions or consider new perspectives.
    # Here, belief rigidity increases due to defensive mechanisms.
    %__MODULE__{
      state
      | belief_rigidity: min(1.0, state.belief_rigidity + 0.1),
        cognitive_flexibility: max(0.0, state.cognitive_flexibility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposed_to_new_ideas}) do
    # Exposure to new ideas can potentially decrease belief rigidity and slightly increase adaptability.
    %__MODULE__{
      state
      | belief_rigidity: max(0.5, state.belief_rigidity - 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_support}) do
    # Social support typically solidifies dogmatic tendencies by affirming existing beliefs.
    %__MODULE__{
      state
      | belief_rigidity: min(1.0, state.belief_rigidity + 0.05),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can cause a fallback to rigid thinking and reduce adaptability.
    %__MODULE__{
      state
      | belief_rigidity: min(1.0, state.belief_rigidity + 0.1),
        adaptability: max(0.0, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DogmaticThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DogmaticThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    belief_rigidity = Map.get(state, :belief_rigidity, 0.85)
    _adaptability = Map.get(state, :adaptability, 0.4)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.5)
    _cognitive_flexibility = Map.get(state, :cognitive_flexibility, 0.3)
    communication_style = Map.get(state, :communication_style, 0.9)

    """
    Express dogmatic thinking by emphasizing firm beliefs and assertive communication.

    Specifically:
    - Use a confident tone reflecting high belief rigidity
    - Choose language that conveys certainty and authority in communication
    - Frame perspectives with clarity and conviction
    - Focus on maintaining a strong stance in discussions
    - Ensure interactions are direct and uncompromising
    """
  end
end
