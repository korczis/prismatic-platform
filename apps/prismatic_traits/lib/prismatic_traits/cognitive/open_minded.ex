defmodule PrismaticTraits.Cognitive.OpenMinded do
  @moduledoc """
  Open_minded trait implementation representing a willingness to consider new ideas and engage with diverse perspectives.

  This trait reflects a tendency toward curiosity, adaptability, and receptiveness to novel experiences and influences behaviors such as openness to change and tolerance of ambiguity.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `perspective_taking` - Perspective taking (0.0 to 1.0)
  - `tolerance_of_ambiguity` - Tolerance of ambiguity (0.0 to 1.0)
  - `cognitive_flexibility` - Cognitive flexibility (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `inclusive_communication` - Inclusive communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          perspective_taking: float(),
          tolerance_of_ambiguity: float(),
          cognitive_flexibility: float(),
          adaptability: float(),
          inclusive_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance receptiveness and curiosity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish openness, but the trait remains resilient.
      negative: 0.8,
      # During conflict, this trait may struggle, but it promotes understanding and resolution.
      conflict: 0.7
    },
    environment_type: %{
      # Diverse environments stimulate curiosity and broaden perspectives.
      diverse: 1.3,
      # Homogeneous environments may limit exposure to new ideas.
      homogeneous: 0.9,
      # Dynamic settings invigorate adaptability and openness to change.
      dynamic: 1.4,
      # Static environments can reduce stimulation and openness over time.
      static: 0.85
    },
    information_source: %{
      # Credible sources encourage trust and the integration of new information.
      credible: 1.2,
      # Questionable sources may trigger skepticism, slightly reducing openness.
      questionable: 0.9,
      # Varied sources foster a well-rounded worldview.
      varied: 1.3,
      # Singular sources can limit perspective diversity and openness.
      singular: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :open_minded,
    base_strength: 70,
    description: """
    The Open-minded trait reflects an individual's readiness to embrace novel ideas, concepts, and experiences.
    It influences behaviors such as accepting diverse viewpoints, being adaptable to change, and fostering inclusive communication.
    Open-minded individuals often demonstrate a high level of curiosity and a willingness to explore uncharted territories in thought and action.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Curiosity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Dogmatism,
      PrismaticTraits.Cognitive.CloseMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :perspective_taking,
      :tolerance_of_ambiguity,
      :cognitive_flexibility,
      :adaptability,
      :inclusive_communication,
      :novelty_seeking
    ],
    prompt_instructions: """
    Express open_mindedness by embracing diverse perspectives and demonstrating adaptability in thought and action.

    Specifically:
    - Use inclusive and exploratory language to describe ideas
    - Frame discussions with a focus on possibilities and potentials
    - Show empathy and understanding in all interactions
    - Approach conversations with a calm and reflective tone
    - Engage with challenges as opportunities for growth and learning
    """,
    state: [
      perspective_taking: 0.8,
      tolerance_of_ambiguity: 0.75,
      cognitive_flexibility: 0.7,
      adaptability: 0.85,
      inclusive_communication: 0.8
    ]

  @impl true
@doc """
Handles the exposure_to_diversity event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OpenMinded{}
    iex> event = %{type: :exposure_to_diversity}
    iex> updated_state = PrismaticTraits.Cognitive.OpenMinded.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OpenMinded)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_diversity}) do

    # Exposure to diverse perspectives enhances open-mindedness by increasing the acceptance of new ideas and flexibility.
    %__MODULE__{
      state
      | perspective_taking: min(1.0, state.perspective_taking + 0.1),
        cognitive_flexibility: min(1.0, state.cognitive_flexibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_with_rigidity}) do
    # Encounters with rigidity may challenge open-mindedness, slightly reducing flexibility and adaptability.
    %__MODULE__{
      state
      | cognitive_flexibility: max(0.2, state.cognitive_flexibility - 0.15),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engagement_in_debate}) do
    # Engaging in debates can strengthen open-mindedness by promoting perspective-taking and tolerance of ambiguity.
    %__MODULE__{
      state
      | perspective_taking: min(1.0, state.perspective_taking + 0.1),
        tolerance_of_ambiguity: min(1.0, state.tolerance_of_ambiguity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :confronted_with_conflict}) do
    # Confrontations with conflict may test the limits of open-mindedness, affecting communication and adaptability.
    %__MODULE__{
      state
      | inclusive_communication: max(0.2, state.inclusive_communication - 0.2),
        adaptability: max(0.2, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OpenMinded.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OpenMinded.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    perspective_taking = Map.get(state, :perspective_taking, 0.8)
    tolerance_of_ambiguity = Map.get(state, :tolerance_of_ambiguity, 0.75)
    _cognitive_flexibility = Map.get(state, :cognitive_flexibility, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.85)
    inclusive_communication = Map.get(state, :inclusive_communication, 0.8)

    """
    Express open-mindedness through thoughtful engagement and inclusive dialogue.

    Specifically:
    - Foster an environment of respect and curiosity
    - Highlight the value of diverse and contrasting opinions
    - Encourage exploration of complex and ambiguous ideas
    - Communicate in a manner that bridges differences and fosters connection
    - Use language that reflects empathy and an openness to change
    """
  end
end
