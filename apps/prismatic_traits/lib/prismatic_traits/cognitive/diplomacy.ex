defmodule PrismaticTraits.Cognitive.Diplomacy do
  @moduledoc """
  Diplomacy trait implementation representing the nuanced art of negotiation and relationship management.

  This trait reflects a tendency toward cooperation, empathy, and conflict resolution and influences behaviors in social interactions, negotiation settings, and conflict de-escalation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `relationship_building` - Relationship building (0.0 to 1.0)
  - `negotiation_skill` - Negotiation skill (0.0 to 1.0)
  - `empathy` - Empathy (0.0 to 1.0)
  - `strategic_communication` - Strategic communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          conflict_resolution: float(),
          relationship_building: float(),
          negotiation_skill: float(),
          empathy: float(),
          strategic_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's effectiveness in fostering collaboration.
      positive: 1.3,
      # Neutral interactions maintain the baseline influence of the trait.
      neutral: 1.0,
      # Negative interactions challenge the trait, leading to potential strain in relationships.
      negative: 0.8,
      # In conflict situations, the trait focuses on de-escalation and finding common ground.
      conflict: 0.6
    },
    cultural_context: %{
      # Exposure to diverse cultures broadens diplomatic perspectives and adaptability.
      diverse: 1.2,
      # Baseline influence in familiar cultural settings.
      homogeneous: 1.0,
      # Unfamiliar cultures might challenge the trait's adaptability and understanding.
      unfamiliar: 0.7,
      # International settings enhance global diplomatic strategies.
      international: 1.1
    },
    communication_tone: %{
      # Assertive tones strengthen the trait's confidence in negotiations.
      assertive: 1.1,
      # Passive tones might reduce the trait's assertiveness and impact.
      passive: 0.9,
      # Empathetic communication enhances the trait's relational effectiveness.
      empathetic: 1.3,
      # Aggressive tones challenge the trait's ability to maintain harmony.
      aggressive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :diplomacy,
    base_strength: 70,
    description: """
    The diplomacy trait embodies the skillful management of relationships and the artful negotiation of conflicts.
    It influences behaviors such as active listening, emotional intelligence, and strategic negotiation, promoting harmonious interactions and resolution of disputes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Communication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Aggression,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :relationship_building,
      :negotiation_skill,
      :empathy,
      :strategic_communication
    ],
    prompt_instructions: """
    Express diplomacy with a focus on empathy and strategic thinking.

    Specifically:
    - Maintain a tone of calm and composure, even in challenging situations
    - Use language that is inclusive and seeks to build bridges between differing viewpoints
    - Frame discussions from a perspective of mutual benefit and shared goals
    - Express emotions in a controlled manner that promotes understanding and cooperation
    - Approach interactions with a mindset of patience and openness
    """,
    state: [
      conflict_resolution: 0.8,
      relationship_building: 0.7,
      negotiation_skill: 0.75,
      empathy: 0.9,
      strategic_communication: 0.85
    ]

  @impl true
@doc """
Handles the successful_negotiation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Diplomacy{}
    iex> event = %{type: :successful_negotiation}
    iex> updated_state = PrismaticTraits.Cognitive.Diplomacy.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Diplomacy)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_negotiation}) do

    # A successful negotiation enhances diplomatic skills and boosts confidence in conflict resolution.
    %__MODULE__{
      state
      | negotiation_skill: min(1.0, state.negotiation_skill + 0.15),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_misunderstanding}) do
    # Cultural misunderstandings can challenge diplomatic adaptability and empathy, requiring adjustment.
    %__MODULE__{
      state
      | empathy: max(0.2, state.empathy - 0.2),
        strategic_communication: max(0.2, state.strategic_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :aggressive_encounter}) do
    # Encounters with aggression test the trait's ability to maintain composure and strategic focus.
    %__MODULE__{
      state
      | relationship_building: max(0.2, state.relationship_building - 0.15),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cross_cultural_collaboration}) do
    # Successful cross-cultural collaboration enhances understanding and broadens diplomatic perspectives.
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.2),
        relationship_building: min(1.0, state.relationship_building + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Diplomacy.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Diplomacy.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    conflict_resolution = Map.get(state, :conflict_resolution, 0.8)
    relationship_building = Map.get(state, :relationship_building, 0.7)
    negotiation_skill = Map.get(state, :negotiation_skill, 0.75)
    empathy = Map.get(state, :empathy, 0.9)
    strategic_communication = Map.get(state, :strategic_communication, 0.85)

    """
    Demonstrate diplomacy by expertly navigating social dynamics with empathy and strategic insight.

    Specifically:
    - Prioritize conflict resolution by actively listening and mediating disputes constructively
    - Strengthen relationships through consistent and genuine engagement
    - Utilize negotiation skills to achieve mutually beneficial outcomes
    - Exhibit empathy by understanding and valuing diverse perspectives
    - Implement strategic communication to articulate ideas clearly and persuasively
    """
  end
end
