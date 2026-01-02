defmodule PrismaticTraits.Motivational.Altruism do
  @moduledoc """
  Altruism trait implementation representing a selfless concern for the well-being of others.

  This trait reflects a tendency toward empathy, compassion, and a willingness to help others without expecting anything in return. It influences behaviors such as volunteering, philanthropy, and supportive communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances altruistic behaviors, encouraging more empathy and support.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen altruistic responses, as the trait seeks to avoid harm.
      negative: 0.8,
      # During conflict, altruism may manifest as attempts to mediate or diffuse tension, albeit with reduced effectiveness.
      conflict: 0.7
    },
    social_setting: %{
      # Being in a group setting can amplify altruistic behaviors, promoting collective welfare.
      group: 1.3,
      # Baseline
      solitary: 1.0,
      # In hierarchical settings, altruism may be subdued to respect authority structures.
      hierarchical: 0.9,
      # In competitive environments, altruism may decrease as self-interest becomes more pronounced.
      competitive: 0.6
    },
    emotional_atmosphere: %{
      # A supportive atmosphere greatly enhances altruistic tendencies, facilitating nurturing behaviors.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # Hostile environments suppress altruistic actions as self-preservation takes precedence.
      hostile: 0.7,
      # In chaos, altruism struggles as individuals focus on navigating uncertainty.
      chaotic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :altruism,
    # A robust baseline intensity reflecting a strong inclination towards altruism
    base_strength: 70,
    description: """
    Altruism is characterized by a selfless concern for the well-being of others, often leading individuals to prioritize others' needs over their own. It influences behaviors such as providing support, volunteering, and engaging in acts of kindness. Altruists tend to communicate with empathy and compassion, seeking to uplift and assist those around them.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Communication,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Motivational.SelfInterest,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :helping_behavior,
      :empathetic_communication,
      :community_involvement,
      :selflessness,
      :conflict_resolution
    ],
    prompt_instructions: """
    Altruism should be expressed through actions and language that prioritize others' needs and well-being.

    Specifically:
    - Use a compassionate and understanding tone
    - Choose language that emphasizes support and encouragement
    - Frame interactions from a perspective of shared humanity and collective welfare
    - Express emotions with warmth and empathy
    - Approach interactions with a focus on collaboration and mutual benefit
    """,
    state: [
      helping_behavior: 0.8,
      empathetic_communication: 0.85,
      community_involvement: 0.75,
      selflessness: 0.9,
      conflict_resolution: 0.7
    ]

  @doc """


  Handles the act_of_kindness event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Altruism{}


      iex> event = %{type: :act_of_kindness}


      iex> updated_state = PrismaticTraits.Motivational.Altruism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Altruism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :act_of_kindness}) do
    # Acts of kindness reinforce altruistic tendencies, enhancing the desire to support others.
    %__MODULE__{
      state
      | helping_behavior: min(1.0, state.helping_behavior + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :selfish_act}) do
    # Witnessing or committing selfish acts can temporarily dampen altruistic tendencies.
    %__MODULE__{
      state
      | helping_behavior: max(0.2, state.helping_behavior - 0.2),
        selflessness: max(0.2, state.selflessness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :community_event}) do
    # Participation in community events enhances the sense of community involvement and connectedness.
    %__MODULE__{
      state
      | community_involvement: min(1.0, state.community_involvement + 0.1),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts challenge altruistic responses, requiring effort to maintain supportive interactions.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.1),
        empathetic_communication: max(0.3, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Altruism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Altruism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    helping_behavior = Map.get(state, :helping_behavior, 0.8)
    empathetic_communication = Map.get(state, :empathetic_communication, 0.85)
    _community_involvement = Map.get(state, :community_involvement, 0.75)
    _selflessness = Map.get(state, :selflessness, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express altruism by focusing on actions that uplift and support others.

    Specifically:
    - Use language that conveys warmth and understanding
    - Highlight shared goals and mutual support
    - Emphasize collaboration and empathy in communications
    - Approach problems with a mindset of solutions that benefit the collective
    - Foster an environment where everyone feels valued and supported
    """
  end
end
