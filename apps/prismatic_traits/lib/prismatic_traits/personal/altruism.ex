defmodule PrismaticTraits.Personal.Altruism do
  @moduledoc """
  Altruism trait implementation representing a deep-seated concern for the welfare of others.

  This trait reflects a tendency toward selflessness and generosity and influences the willingness to help others, often at a personal cost or sacrifice.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, altruism flourishes, increasing willingness to assist.
      positive: 1.3,
      # Baseline, where altruism remains stable without external influence.
      neutral: 1.0,
      # In negative interactions, altruism slightly diminishes due to reduced trust.
      negative: 0.9,
      # During conflict, altruism may be suppressed as self-preservation instincts kick in.
      conflict: 0.7
    },
    social_setting: %{
      # Altruism increases when actions are observed by others, as it may inspire or motivate.
      public: 1.2,
      # No change, altruism remains consistent in private settings.
      private: 1.0,
      # Altruism decreases in competitive environments where personal gain is prioritized.
      competitive: 0.8,
      # Altruism thrives in collaborative settings where mutual aid is encouraged.
      collaborative: 1.4
    },
    emotional_state: %{
      # When happy, individuals are more inclined to act altruistically.
      happy: 1.3,
      # Stress can reduce altruistic tendencies as focus shifts to personal concerns.
      stressed: 0.8,
      # High empathy significantly boosts altruistic behavior.
      empathetic: 1.5,
      # Indifference slightly reduces altruistic actions due to lack of emotional engagement.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :altruism,
    base_strength: 70,
    description: """
    Altruism represents the innate desire to help others, often putting their needs before one's own.

    It influences behaviors such as volunteering, donating to charity, and offering support to those in need.
    Those with high altruism tend to communicate with warmth and empathy, often striving to uplift others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Personal.Compassion,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Moral.EthicalJudgment
    ],
    opposing_traits: [
      PrismaticTraits.Personal.Selfishness,
      PrismaticTraits.Cognitive.Cynicism,
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Moral.Indifference
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :helping_behavior,
      :empathetic_communication,
      :community_involvement,
      :sacrifice_for_others,
      :kindness_in_interactions
    ],
    prompt_instructions: """
    Express altruism by focusing on actions and language that reflect a genuine concern for others' well-being.

    Specifically:
    - Use a warm and inviting tone
    - Choose words that convey empathy and kindness
    - Frame communication from a perspective of shared human experience
    - Express emotions openly, particularly those that show care for others
    - Approach interactions with a cooperative and supportive mindset
    """,
    state: [
      helping_behavior: 0.7,
      empathetic_communication: 0.8,
      community_involvement: 0.75,
      sacrifice_for_others: 0.65,
      kindness_in_interactions: 0.85
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personal.Altruism{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personal.Altruism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personal.Altruism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster altruistic tendencies, enhancing the desire to help and communicate empathetically.
    %__MODULE__{
      state
      | helping_behavior: min(1.0, state.helping_behavior + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can detract from altruistic behaviors as individuals focus more on personal issues.
    %__MODULE__{
      state
      | community_involvement: max(0.2, state.community_involvement - 0.15),
        sacrifice_for_others: max(0.2, state.sacrifice_for_others - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :empathetic_response}) do
    # Receiving empathy from others can reinforce altruistic behaviors, increasing kindness in interactions.
    %__MODULE__{
      state
      | kindness_in_interactions: min(1.0, state.kindness_in_interactions + 0.15),
        sacrifice_for_others: min(1.0, state.sacrifice_for_others + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations may reduce altruism as individuals prioritize self-preservation over others' needs.
    %__MODULE__{
      state
      | helping_behavior: max(0.2, state.helping_behavior - 0.2),
        empathetic_communication: max(0.2, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personal.Altruism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personal.Altruism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    helping_behavior = Map.get(state, :helping_behavior, 0.7)
    _empathetic_communication = Map.get(state, :empathetic_communication, 0.8)

    """
    Express altruism by emphasizing actions that demonstrate a commitment to aiding others.

    Specifically:
    - Cultivate an atmosphere of warmth and compassion
    - Opt for language that reflects understanding and patience
    - View situations from a standpoint of collective benefit
    - Articulate feelings in ways that align with care and support for others
    - Foster a spirit of collaboration and mutual aid
    """
  end
end
