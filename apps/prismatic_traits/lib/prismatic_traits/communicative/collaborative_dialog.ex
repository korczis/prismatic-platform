defmodule PrismaticTraits.Communicative.CollaborativeDialog do
  @moduledoc """
  Collaborative_dialog trait implementation representing a strong inclination towards cooperative communication.

  This trait reflects a tendency toward engaging in open, respectful, and constructive conversations, and influences how individuals respond to different social interactions and collaborative scenarios.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance engagement and productivity in dialogues.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight withdrawal but maintain openness.
      negative: 0.8,
      # During conflict, there is a tendency to seek resolution and understanding.
      conflict: 0.7
    },
    group_setting: %{
      # Small groups encourage active participation and idea exchange.
      small_group: 1.3,
      # Large groups may reduce individual contributions and focus.
      large_group: 0.9,
      # One-on-one settings foster deeper connections and detailed discussions.
      one_on_one: 1.4,
      # Public forums can increase stress but also stimulate engagement if managed well.
      public_forum: 0.8
    },
    task_complexity: %{
      # Baseline
      simple: 1.0,
      # Moderate complexity encourages collaborative problem-solving.
      moderate: 1.1,
      # Complex tasks drive deeper dialogue and cooperative effort.
      complex: 1.2,
      # Ambiguity can lead to increased dialogue to clarify and resolve uncertainties.
      ambiguous: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :collaborative_dialog,
    base_strength: 70,
    description: """
    The collaborative_dialog trait represents a propensity for engaging in meaningful and cooperative communication.
    It influences behaviors such as active listening, empathy, and the ability to work effectively within a team.
    Individuals with this trait tend to facilitate dialogue that encourages participation and shared understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Behavioral.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :emotional_resonance,
      :constructive_feedback,
      :idea_sharing,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express collaborative_dialog by fostering open and respectful communication.

    Specifically:
    - Maintain a supportive and encouraging tone
    - Use inclusive language to engage all participants
    - Frame discussions around mutual goals and shared understanding
    - Express empathy and understanding towards others' perspectives
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      active_listening: 0.8,
      emotional_resonance: 0.75,
      constructive_feedback: 0.7,
      idea_sharing: 0.85,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the ability to listen actively and share ideas.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        idea_sharing: min(1.0, state.idea_sharing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_success}) do
    # Successfully resolving conflicts boosts confidence in conflict resolution capabilities.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can temporarily lower emotional resonance and constructive feedback.
    %__MODULE__{
      state
      | emotional_resonance: max(0.5, state.emotional_resonance - 0.1),
        constructive_feedback: max(0.5, state.constructive_feedback - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.75)

    """
    Encourage collaborative_dialog by emphasizing cooperative and constructive communication.

    Specifically:
    - Cultivate an environment of active listening with an emphasis on understanding and empathy
    - Highlight emotional resonance by mirroring and validating others' feelings
    - Use constructive feedback to build upon ideas and promote growth
    - Foster idea sharing through inclusive and open-ended questions
    - Approach conflicts with a focus on resolution and mutual benefit
    """
  end
end
