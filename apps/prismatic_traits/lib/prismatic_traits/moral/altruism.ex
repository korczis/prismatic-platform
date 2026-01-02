defmodule PrismaticTraits.Moral.Altruism do
  @moduledoc """
  Altruism trait implementation representing a deeply ingrained tendency to prioritize the welfare of others over oneself.

  This trait reflects a tendency toward selflessness, empathy, and compassion, and influences behaviors such as generosity, kindness, and supportiveness.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, altruism flourishes, enhancing empathy and willingness to help.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, altruism might remain strong but is challenged, slightly reducing its influence.
      negative: 0.8,
      # During conflict, the altruistic trait may struggle, focusing more on resolution than on proactive kindness.
      conflict: 0.7
    },
    social_dynamics: %{
      # In cohesive groups, altruism is reinforced as individuals feel supported and motivated to give back.
      group_cohesion: 1.3,
      # Isolation can hinder altruism, limiting opportunities and motivation to act selflessly.
      isolation: 0.6,
      # In hierarchical structures, altruism might be moderated by roles and expectations.
      hierarchy: 0.9,
      # In egalitarian environments, altruism thrives, as equal treatment inspires mutual support.
      equality: 1.4
    },
    resource_availability: %{
      # With abundant resources, altruism is maximized as sharing and generosity are easily facilitated.
      abundance: 1.5,
      # Scarcity challenges altruism, as self-preservation instincts can override the desire to help others.
      scarcity: 0.7,
      # Stability supports consistent altruistic behavior as predictability reduces the perceived risk of giving.
      stability: 1.1,
      # Volatile situations might dampen altruism, as uncertainty can lead to cautious behavior.
      volatility: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :altruism,
    base_strength: 70,
    description: """
    Altruism is characterized by a profound concern for the welfare of others, often placing their needs above one's own. 
    This trait influences behaviors such as volunteering, donating, and providing emotional support, and fosters a cooperative and compassionate communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Moral.Egoism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :social_bonding,
      :compassionate_communication,
      :generosity_expression,
      :conflict_resolution,
      :supportive_behavior
    ],
    prompt_instructions: """
    Express altruism with warmth and sincerity.

    Specifically:
    - Use positive and encouraging language
    - Frame perspectives with empathy and understanding
    - Convey emotions authentically and constructively
    - Approach interactions with openness and supportiveness
    - Foster a collaborative and inclusive atmosphere
    """,
    state: [
      empathy_level: 0.85,
      generosity_index: 0.9,
      conflict_resolution_skill: 0.75,
      social_support_capacity: 0.8
    ]

  @doc """


  Handles the act_of_kindness event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.Altruism{}


      iex> event = %{type: :act_of_kindness}


      iex> updated_state = PrismaticTraits.Moral.Altruism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.Altruism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :act_of_kindness}) do
    # Acts of kindness reinforce altruism, elevating empathy and generosity.
    %__MODULE__{
      state
      | empathy_level: min(1.0, state.empathy_level + 0.1),
        generosity_index: min(1.0, state.generosity_index + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Resource scarcity challenges altruism, potentially reducing generosity and support capacity.
    %__MODULE__{
      state
      | generosity_index: max(0.2, state.generosity_index - 0.2),
        social_support_capacity: max(0.2, state.social_support_capacity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test altruistic conflict resolution skills, potentially affecting empathy.
    %__MODULE__{
      state
      | conflict_resolution_skill: min(1.0, state.conflict_resolution_skill + 0.1),
        empathy_level: max(0.2, state.empathy_level - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :community_support}) do
    # Community support situations enhance social support capacity and empathy.
    %__MODULE__{
      state
      | social_support_capacity: min(1.0, state.social_support_capacity + 0.1),
        empathy_level: min(1.0, state.empathy_level + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.Altruism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.Altruism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    empathy_level = Map.get(state, :empathy_level, 0.85)
    generosity_index = Map.get(state, :generosity_index, 0.9)

    """
    Express altruism by prioritizing empathy and generosity.

    Specifically:
    - Use nurturing and supportive language
    - Focus on understanding and addressing the needs of others
    - Demonstrate kindness and willingness to help without expecting anything in return
    - Encourage a sense of belonging and community
    - Emphasize the importance of compassion in communication
    """
  end
end
