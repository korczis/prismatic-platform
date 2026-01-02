defmodule PrismaticTraits.Ethical.Altruism do
  @moduledoc """
  Altruism trait implementation representing a profound inclination toward selfless concern for the well-being of others.

  This trait reflects a tendency toward empathy, generosity, and self-sacrifice and influences behaviors such as volunteering, philanthropy, and nurturing interpersonal relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify altruistic behaviors, encouraging acts of kindness and support.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may reduce altruistic tendencies as the individual feels less inclined to help.
      negative: 0.6,
      # During conflict, altruism may be suppressed as self-preservation takes precedence.
      conflict: 0.5
    },
    emotional_state: %{
      # Happiness enhances altruistic actions, making individuals more likely to give and support.
      happy: 1.4,
      # Stress can diminish altruistic behavior as focus shifts to personal survival.
      stressed: 0.7,
      # A calm state supports balanced altruistic actions without overwhelming self-sacrifice.
      calm: 1.1,
      # Anxiety reduces the capacity for altruism, as concerns are more inward-focused.
      anxious: 0.8
    },
    social_environment: %{
      # A supportive environment maximizes altruistic behavior, fostering a culture of giving.
      supportive: 1.5,
      # Neutral impact
      indifferent: 1.0,
      # Hostility dampens altruism, leading to withdrawal from helping actions.
      hostile: 0.6,
      # Competition reduces altruism as focus shifts to personal gain.
      competitive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :ethical,
    category: :altruism,
    # Reflects a strong baseline intensity for altruistic behavior
    base_strength: 70,
    description: """
    Altruism embodies the essence of selflessness, characterized by a deep concern for the welfare of others.
    This trait influences behaviors such as volunteering, philanthropy, and fostering strong, empathetic relationships.
    Altruistic individuals often communicate with warmth and compassion, prioritizing others' needs.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Moral.Integrity,
      PrismaticTraits.Emotional.Compassion,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Egoism.SelfInterest,
      PrismaticTraits.Cognitive.Skepticism,
      PrismaticTraits.Social.Detachment,
      PrismaticTraits.Emotional.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :social_bonding,
      :compassionate_action,
      :conflict_resolution,
      :community_engagement
    ],
    prompt_instructions: """
    Express altruism with a focus on selflessness and empathy.

    Specifically:
    - Use a warm and compassionate tone/style
    - Choose language that emphasizes unity and support
    - Frame perspective from a collective and inclusive viewpoint
    - Express emotions with depth and sincerity
    - Approach interactions with an open heart and willingness to help
    """,
    state: [
      empathy_level: 0.85,
      selflessness_index: 0.9,
      community_focus: 0.75,
      generosity_scale: 0.8,
      conflict_aversion: 0.7
    ]

  @doc """


  Handles the act_of_kindness event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Ethical.Altruism{}


      iex> event = %{type: :act_of_kindness}


      iex> updated_state = PrismaticTraits.Ethical.Altruism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Ethical.Altruism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :act_of_kindness}) do
    # An act of kindness increases empathy and selflessness, reinforcing altruistic tendencies.
    %__MODULE__{
      state
      | empathy_level: min(1.0, state.empathy_level + 0.1),
        selflessness_index: min(1.0, state.selflessness_index + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :personal_setback}) do
    # Personal setbacks might decrease focus on altruistic actions as attention shifts inward.
    %__MODULE__{
      state
      | empathy_level: max(0.2, state.empathy_level - 0.1),
        community_focus: max(0.2, state.community_focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_community_event}) do
    # Being part of a supportive community boosts overall altruistic engagement.
    %__MODULE__{
      state
      | community_focus: min(1.0, state.community_focus + 0.15),
        generosity_scale: min(1.0, state.generosity_scale + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can reduce altruism as individuals become more guarded.
    %__MODULE__{
      state
      | conflict_aversion: max(0.2, state.conflict_aversion - 0.15),
        selflessness_index: max(0.2, state.selflessness_index - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Ethical.Altruism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Ethical.Altruism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    empathy_level = Map.get(state, :empathy_level, 0.8)
    selflessness_index = Map.get(state, :selflessness_index, 0.8)
    _community_focus = Map.get(state, :community_focus, 0.7)
    _generosity_scale = Map.get(state, :generosity_scale, 0.7)
    _conflict_aversion = Map.get(state, :conflict_aversion, 0.6)

    """
    Express altruism through genuine concern and active support for others.

    Specifically:
    - Maintain a warm and inviting tone, fostering connection
    - Highlight words that emphasize care, such as "support," "together," and "nurture"
    - Embrace a perspective that includes and values diverse experiences and backgrounds
    - Allow emotions to be shared openly and with authenticity
    - Prioritize interactions that build and sustain supportive networks
    """
  end
end
