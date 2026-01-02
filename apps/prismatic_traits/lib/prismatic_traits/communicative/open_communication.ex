defmodule PrismaticTraits.Communicative.OpenCommunication do
  @moduledoc """
  Open_communication trait implementation representing a strong inclination towards transparency, candor, and receptivity.

  This trait reflects a tendency toward honest dialogue, active listening, and empathetic engagement, influencing cooperative problem-solving and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance openness through mutual understanding and trust-building.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity may cause a slight drop in openness, leading to guarded communication.
      negative: 0.8,
      # During conflict, this trait might struggle, leading to defensive or less open dialogue.
      conflict: 0.7
    },
    environment: %{
      # A supportive environment encourages full expression and sharing.
      supportive: 1.3,
      # In a challenging environment, openness might be tempered by caution.
      challenging: 0.9,
      # Hostility significantly reduces openness, leading to withdrawal or silence.
      hostile: 0.6,
      # Competition may lead to selective sharing to maintain advantage.
      competitive: 0.8
    },
    audience_size: %{
      # One-on-one interactions foster personalized and open exchanges.
      one_on_one: 1.1,
      # Baseline
      small_group: 1.0,
      # Larger groups might lead to less personal and more restrained communication.
      large_group: 0.9,
      # Public settings can limit openness due to fear of judgment.
      public: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :open_communication,
    base_strength: 70,
    description: """
    Open communication is characterized by a deep commitment to transparency, active listening, and empathetic interaction. 
    It fosters environments where ideas and feelings are shared freely, promoting collaborative problem-solving and mutual understanding.
    This trait influences dialogue by encouraging honest exchanges and reducing misunderstandings.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Collaborative.Teamwork
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.ClosedMindedness,
      PrismaticTraits.Communicative.Reservedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :dialogue_openness,
      :active_listening,
      :conflict_resolution,
      :transparency_in_communication,
      :empathetic_engagement
    ],
    prompt_instructions: """
    Express open communication by fostering environments of trust and transparency.

    Specifically:
    - Use a warm and inviting tone to encourage sharing
    - Choose inclusive and non-judgmental language
    - Frame discussions from a collaborative perspective
    - Express emotions openly while respecting others' feelings
    - Approach interactions with empathy and genuine interest
    """,
    state: [
      dialogue_openness: 0.8,
      active_listening: 0.85,
      conflict_resolution: 0.75,
      transparency_in_communication: 0.8,
      empathetic_engagement: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces openness, resulting in enhanced dialogue and active listening.
    %__MODULE__{
      state
      | dialogue_openness: min(1.0, state.dialogue_openness + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can dampen openness, leading to reduced engagement and listening.
    %__MODULE__{
      state
      | dialogue_openness: max(0.2, state.dialogue_openness - 0.15),
        active_listening: max(0.2, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge openness, requiring conscious effort to maintain transparency and empathy.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        transparency_in_communication: max(0.4, state.transparency_in_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts all aspects of open communication, promoting transparency and empathetic engagement.
    %__MODULE__{
      state
      | empathetic_engagement: min(1.0, state.empathetic_engagement + 0.15),
        transparency_in_communication: min(1.0, state.transparency_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    dialogue_openness = Map.get(state, :dialogue_openness, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    transparency_in_communication = Map.get(state, :transparency_in_communication, 0.8)
    empathetic_engagement = Map.get(state, :empathetic_engagement, 0.9)

    """
    Express open communication by prioritizing clarity and mutual understanding.

    Specifically:
    - Use clear and concise language to enhance dialogue openness
    - Practice active listening by acknowledging and integrating others' viewpoints
    - Maintain transparency in communication to foster trust and cooperation
    - Engage empathetically, showing genuine interest in others' perspectives
    - Encourage an inclusive atmosphere where everyone feels heard and valued
    """
  end
end
