defmodule PrismaticTraits.Social.CharismaticLeadership do
  @moduledoc """
  Charismatic leadership trait implementation representing the ability to inspire and influence others through personal charm and persuasive communication.

  This trait reflects a tendency toward inspiring confidence, motivation, and enthusiasm and influences group dynamics, decision-making processes, and overall group morale.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify the leader's influence and charm.
      positive: 1.3,
      # Baseline level of influence without significant external impact.
      neutral: 1.0,
      # Negative interactions can diminish perceived charisma and leadership effectiveness.
      negative: 0.7,
      # During conflict, charisma may be challenged, requiring more effort to maintain influence.
      conflict: 0.6
    },
    group_size: %{
      # In smaller groups, charisma has a more direct and personal impact.
      small: 1.1,
      # Baseline effectiveness in medium-sized groups.
      medium: 1.0,
      # In larger groups, individual charisma must overcome the dilution effect.
      large: 0.9,
      # In very large groups, charisma may be less apparent without amplification.
      massive: 0.8
    },
    stress_level: %{
      # Low stress allows charisma to shine more brightly.
      low: 1.2,
      # Baseline effectiveness under moderate stress levels.
      medium: 1.0,
      # High stress can strain charismatic influence.
      high: 0.8,
      # In crisis situations, charisma is tested and may falter if not resilient.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :charismatic_leadership,
    # Charismatic leaders naturally have a strong influence baseline.
    base_strength: 70,
    description: """
    Charismatic leadership embodies the power of personal charm and persuasive communication.
    It influences others by inspiring trust, enthusiasm, and a shared vision.
    Charismatic leaders often employ dynamic body language, impactful storytelling, and emotional resonance in their communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Persuasiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Reservedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_cohesion,
      :motivation,
      :decision_influence,
      :conflict_resolution,
      :vision_communication
    ],
    prompt_instructions: """
    Express charismatic leadership by focusing on engaging and inspiring others through communication.

    Specifically:
    - Use an engaging and motivational tone
    - Choose impactful and emotionally resonant language
    - Frame messages with a positive and visionary perspective
    - Express emotions openly to connect with others
    - Approach interactions with confidence and enthusiasm
    """,
    state: [
      group_cohesion: 0.8,
      motivation: 0.75,
      decision_influence: 0.7,
      conflict_resolution: 0.6,
      vision_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_presentation}) do
    # A successful presentation boosts the leader's influence, enhancing group cohesion and vision communication.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        vision_communication: min(1.0, state.vision_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_success}) do
    # Successfully resolving a conflict strengthens decision influence and conflict resolution capabilities.
    %__MODULE__{
      state
      | decision_influence: min(1.0, state.decision_influence + 0.1),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress can temporarily impair charisma, reducing motivation and conflict resolution.
    %__MODULE__{
      state
      | motivation: max(0.5, state.motivation - 0.15),
        conflict_resolution: max(0.4, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback can impact group cohesion and decision influence.
    %__MODULE__{
      state
      | group_cohesion: max(0.6, state.group_cohesion - 0.2),
        decision_influence: max(0.5, state.decision_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    group_cohesion = Map.get(state, :group_cohesion, 0.7)
    vision_communication = Map.get(state, :vision_communication, 0.8)

    """
    Express charismatic leadership by focusing on uniting and inspiring your audience.

    Specifically:
    - Use a tone that fosters unity and shared purpose
    - Select language that evokes strong emotional responses
    - Present ideas with confidence and clarity
    - Highlight a compelling vision to guide the group
    - Encourage open and positive interaction within the group

    Adapt your approach based on current group cohesion and vision communication levels.
    """
  end
end
