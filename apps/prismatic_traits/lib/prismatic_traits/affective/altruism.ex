defmodule PrismaticTraits.Affective.Altruism do
  @moduledoc """
  Altruism trait implementation representing a profound inclination towards selflessness and concern for the well-being of others.

  This trait reflects a tendency toward empathy, compassion, and generosity, and influences cooperative behaviors, self-sacrifice, and supportive interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance altruistic tendencies, fostering more supportive and generous behavior.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, altruism may be tempered, though the desire to help may still persist.
      negative: 0.8,
      # During conflict, altruistic actions might be more challenging but can defuse tension if expressed.
      conflict: 0.7
    },
    social_context: %{
      # When surrounded by a supportive community, altruism flourishes and inspires others.
      community_support: 1.3,
      # Isolation can dampen altruistic expressions due to lack of engagement opportunities.
      isolation: 0.9,
      # Competitive environments may suppress altruistic tendencies in favor of self-preservation.
      competition: 0.6,
      # Collaborative settings significantly boost altruistic behaviors, promoting teamwork.
      collaboration: 1.4
    },
    emotional_climate: %{
      # A warm emotional climate amplifies altruistic expressions and fosters kindness.
      warmth: 1.5,
      # Indifference may reduce the frequency of altruistic acts but not eliminate them.
      indifference: 0.9,
      # Hostility can suppress altruistic responses, focusing on self-protection.
      hostility: 0.7,
      # High empathy environments encourage and enhance altruistic actions.
      empathy: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :altruism,
    # Reflects a strong baseline intensity of altruistic behavior
    base_strength: 70,
    description: """
    Altruism is characterized by a selfless concern for the well-being of others, often manifesting in acts of kindness and generosity. 
    Individuals with a strong altruistic trait tend to prioritize others' needs, exhibit empathy, and engage in cooperative behaviors.
    This trait influences open communication, supportive interactions, and a willingness to help those in need.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Affective.Compassion,
      PrismaticTraits.Social.Cooperation,
      PrismaticTraits.Moral.Ethics
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfInterest,
      PrismaticTraits.Affective.Apathy,
      PrismaticTraits.Social.Competition,
      PrismaticTraits.Moral.Egoism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :supportive_communication,
      :cooperative_behavior,
      :empathetic_understanding,
      :selfless_decision_making
    ],
    prompt_instructions: """
    Express altruism through actions and words that prioritize the well-being of others.

    Specifically:
    - Use a compassionate and empathetic tone
    - Choose language that conveys warmth and support
    - Frame interactions from a perspective of mutual benefit and understanding
    - Express emotions openly, focusing on shared human experiences
    - Approach interactions with a cooperative and helpful mindset
    """,
    state: [
      emotional_responsiveness: 0.85,
      supportive_communication: 0.9,
      cooperative_behavior: 0.8,
      empathetic_understanding: 0.95,
      selfless_decision_making: 0.88
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Altruism{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.Altruism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Altruism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the trait's expression by increasing empathetic and supportive behaviors.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        supportive_communication: min(1.0, state.supportive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflicts, altruistic tendencies may be challenged, resulting in a reduction of supportive behaviors.
    %__MODULE__{
      state
      | cooperative_behavior: max(0.3, state.cooperative_behavior - 0.2),
        selfless_decision_making: max(0.4, state.selfless_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :community_support}) do
    # A supportive community environment boosts all aspects of altruism, encouraging more selfless actions.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.15),
        cooperative_behavior: min(1.0, state.cooperative_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_environment}) do
    # Competitive environments can suppress altruism, requiring focus on self-interest.
    %__MODULE__{
      state
      | supportive_communication: max(0.3, state.supportive_communication - 0.2),
        empathetic_understanding: max(0.3, state.empathetic_understanding - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Altruism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Altruism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.85)
    cooperative_behavior = Map.get(state, :cooperative_behavior, 0.8)

    """
    Express altruism by embodying compassion and fostering understanding.

    Specifically:
    - Maintain a tone that is both warm and inviting
    - Use supportive language that encourages collaboration
    - Approach situations with an open heart, seeking to understand others' perspectives
    - Share emotions freely, enhancing connection through empathy
    - Promote unity and mutual benefit in all interactions
    """
  end
end
