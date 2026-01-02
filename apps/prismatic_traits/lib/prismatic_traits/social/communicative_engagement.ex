defmodule PrismaticTraits.Social.CommunicativeEngagement do
  @moduledoc """
  Communicative_engagement trait implementation representing an individual's proclivity for dynamic and meaningful interaction.

  This trait reflects a tendency toward open and empathetic communication and influences social bonding, conflict resolution, and effective teamwork.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances openness and expressiveness.
      positive: 1.3,
      # Baseline level of communicative engagement during neutral interactions.
      neutral: 1.0,
      # In negative interactions, this trait may lead to withdrawal or defensive communication.
      negative: 0.7,
      # During conflict, this trait can manifest as a tendency to avoid confrontation.
      conflict: 0.6
    },
    social_setting: %{
      # Engagement increases in familiar settings due to comfort and trust.
      familiar: 1.2,
      # Slight reduction in engagement when in unfamiliar environments.
      unfamiliar: 0.9,
      # Formal settings may limit expressiveness due to perceived constraints.
      formal: 0.8,
      # Casual settings encourage more relaxed and open communication.
      casual: 1.1
    },
    group_size: %{
      # High engagement in one-on-one interactions due to focused attention.
      one_on_one: 1.3,
      # Moderate engagement in small groups due to manageable interaction dynamics.
      small_group: 1.1,
      # Engagement may decrease as group size increases, due to feeling less heard.
      large_group: 0.9,
      # Public speaking situations might reduce engagement due to anxiety.
      public_speaking: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :communicative_engagement,
    base_strength: 70,
    description: """
    Communicative engagement reflects a person's capacity and willingness to engage in meaningful exchanges with others.
    This trait influences behaviors such as active listening, empathy in response, and the ability to articulate ideas clearly.
    Individuals with high communicative engagement are often seen as approachable and effective in collaborative settings.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalDetachment,
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Social.Introversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :empathy_expression,
      :idea_articulation,
      :social_bonding,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express communicative engagement by focusing on empathetic and meaningful dialogue.

    Specifically:
    - Maintain a warm and inviting tone
    - Use inclusive and compassionate language
    - Frame interactions from a collaborative perspective
    - Express emotions authentically and constructively
    - Approach interactions with a focus on mutual understanding and connection
    """,
    state: [
      active_listening: 0.8,
      empathy_expression: 0.75,
      idea_articulation: 0.85,
      social_bonding: 0.7,
      conflict_resolution: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the communicative engagement trait by increasing active listening and empathy.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may cause a decrease in communicative engagement by reducing social bonding and empathy.
    %__MODULE__{
      state
      | social_bonding: max(0.2, state.social_bonding - 0.2),
        empathy_expression: max(0.2, state.empathy_expression - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking situations can affect idea articulation negatively due to anxiety.
    %__MODULE__{
      state
      | idea_articulation: max(0.2, state.idea_articulation - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can challenge this trait, potentially lowering active listening and conflict resolution.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.15),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.7)
    empathy_expression = Map.get(state, :empathy_expression, 0.7)
    _idea_articulation = Map.get(state, :idea_articulation, 0.7)
    _social_bonding = Map.get(state, :social_bonding, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.6)

    """
    Express communicative engagement by enhancing your ability to listen and empathize.

    Specifically:
    - Focus on truly understanding the speaker's perspective
    - Respond with genuine empathy and concern
    - Use language that reflects understanding and compassion
    - Adapt your communication style to foster deeper connections and resolve misunderstandings
    - Maintain a positive and open demeanor, even in challenging discussions
    """
  end
end
