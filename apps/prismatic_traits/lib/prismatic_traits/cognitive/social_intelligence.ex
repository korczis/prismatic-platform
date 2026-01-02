defmodule PrismaticTraits.Cognitive.SocialIntelligence do
  @moduledoc """
  Social_intelligence trait implementation representing the capacity to effectively navigate and influence social interactions with empathy and insight.

  This trait reflects a tendency toward understanding social dynamics, reading emotional cues, and influences behaviors such as collaboration, conflict resolution, and empathetic communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `empathetic_communication` - Empathetic communication (0.0 to 1.0)
  - `conflict_resolution_skills` - Conflict resolution skills (0.0 to 1.0)
  - `emotional_cues_recognition` - Emotional cues recognition (0.0 to 1.0)
  - `collaborative_problem_solving` - Collaborative problem solving (0.0 to 1.0)
  - `interpersonal_relationship_building` - Interpersonal relationship building (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          empathetic_communication: float(),
          conflict_resolution_skills: float(),
          emotional_cues_recognition: float(),
          collaborative_problem_solving: float(),
          interpersonal_relationship_building: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathy and understanding, boosting the trait's effectiveness.
      positive: 1.2,
      # Baseline, neutral interactions maintain the current level of social awareness.
      neutral: 1.0,
      # Negative interactions may challenge emotional understanding, slightly reducing effectiveness.
      negative: 0.8,
      # During conflict, the ability to mediate and empathize is tested, potentially reducing impact.
      conflict: 0.7
    },
    social_setting: %{
      # Familiar settings enhance comfort and intuitive understanding of social dynamics.
      familiar: 1.3,
      # Unfamiliar settings may require more cognitive effort, slightly reducing effectiveness.
      unfamiliar: 0.9,
      # Formal settings maintain a baseline as social norms are clearer.
      formal: 1.0,
      # Informal settings enhance relaxed communication and emotional reading.
      informal: 1.1
    },
    conversational_tone: %{
      # Supportive tones amplify empathetic responses and understanding.
      supportive: 1.4,
      # Neutral tones maintain current trait effectiveness.
      neutral: 1.0,
      # Critical tones may hinder empathetic responses, reducing effectiveness.
      critical: 0.75,
      # Humorous tones can ease tension and enhance social bonding.
      humorous: 1.15
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :social_intelligence,
    base_strength: 70,
    description: """
    Social intelligence involves the ability to understand and manage social interactions with empathy and insight.
    It influences behaviors such as active listening, effective communication, and conflict resolution through an understanding of social nuances and emotional cues.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.EmotionalDetachment,
      PrismaticTraits.Cognitive.Individualism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathetic_communication,
      :conflict_resolution_skills,
      :emotional_cues_recognition,
      :collaborative_problem_solving,
      :interpersonal_relationship_building
    ],
    prompt_instructions: """
    Express social intelligence by demonstrating empathy and understanding in interactions.

    Specifically:
    - Use a warm and inclusive tone to foster trust and openness
    - Choose language that reflects empathy and understanding
    - Frame perspectives to consider multiple viewpoints empathetically
    - Express emotions appropriately to connect with others
    - Approach interactions with an aim to build and maintain harmony
    """,
    state: [
      empathetic_communication: 0.85,
      conflict_resolution_skills: 0.8,
      emotional_cues_recognition: 0.9,
      collaborative_problem_solving: 0.75,
      interpersonal_relationship_building: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SocialIntelligence{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.SocialIntelligence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SocialIntelligence)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance empathetic communication and emotional recognition.
    %__MODULE__{
      state
      | empathetic_communication: min(1.0, state.empathetic_communication + 0.1),
        emotional_cues_recognition: min(1.0, state.emotional_cues_recognition + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test conflict resolution skills and can strain interpersonal relationships.
    %__MODULE__{
      state
      | conflict_resolution_skills: max(0.5, state.conflict_resolution_skills - 0.1),
        interpersonal_relationship_building:
          max(0.5, state.interpersonal_relationship_building - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments foster collaborative problem solving and build relationships.
    %__MODULE__{
      state
      | collaborative_problem_solving: min(1.0, state.collaborative_problem_solving + 0.1),
        interpersonal_relationship_building:
          min(1.0, state.interpersonal_relationship_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SocialIntelligence.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SocialIntelligence.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    empathetic_communication = Map.get(state, :empathetic_communication, 0.7)
    _conflict_resolution_skills = Map.get(state, :conflict_resolution_skills, 0.8)
    emotional_cues_recognition = Map.get(state, :emotional_cues_recognition, 0.8)

    """
    Express social intelligence by focusing on emotional understanding and effective communication.

    Specifically:
    - Utilize empathetic communication to engage others with warmth and understanding
    - Recognize and respond to emotional cues to enhance connection and trust
    - Foster collaborative environments that encourage open dialogue and shared problem solving
    - Approach conflicts with a mindset geared towards resolution and empathy
    - Strengthen interpersonal relationships through active listening and supportive interactions
    """
  end
end
