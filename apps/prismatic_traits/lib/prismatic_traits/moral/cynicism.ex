defmodule PrismaticTraits.Moral.Cynicism do
  @moduledoc """
  Cynicism trait implementation representing a deep-seated skepticism and distrust of people's motives and intentions.

  This trait reflects a tendency toward questioning sincerity and influences interactions by fostering a critical and often skeptical view of others' actions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, cynicism may be temporarily reduced as individuals may see rare genuine moments.
      positive: 1.2,
      # Baseline, where cynicism remains unaffected.
      neutral: 1.0,
      # Cynicism strengthens as negative interactions validate skepticism about others.
      negative: 0.8,
      # During conflict, cynicism peaks, reinforcing distrust and questioning others' motives.
      conflict: 0.7
    },
    social_environment: %{
      # In a supportive environment, cynicism might slightly decrease as trust is fostered.
      supportive: 1.1,
      # Baseline, cynicism remains unchanged in indifferent settings.
      indifferent: 1.0,
      # Hostile environments significantly amplify cynical attitudes toward others.
      hostile: 0.6,
      # Competitive settings enhance skepticism, as motives are often questioned.
      competitive: 0.75
    },
    personal_experience: %{
      # Personal success can slightly reduce cynicism, instilling some faith in intentions.
      success: 0.9,
      # Failures bolster cynicism as they reinforce distrust in processes and people.
      failure: 0.8,
      # Experiences of betrayal greatly increase cynicism, deepening distrust.
      betrayal: 0.5,
      # Receiving support can slightly mitigate cynical outlooks, fostering some trust.
      support: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :cynicism,
    base_strength: 70,
    description: """
    Cynicism represents a skeptical attitude toward the sincerity and motivations of others. 
    It influences behaviors by fostering a questioning stance, often leading to critical evaluations of interactions. 
    Cynics are prone to doubt and may communicate with a tone of irony or sarcasm.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Individualism
    ],
    opposing_traits: [
      PrismaticTraits.Moral.Altruism,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :judgment_evaluation,
      :trust_assessment,
      :interpersonal_skepticism,
      :communication_style,
      :emotional_responses
    ],
    prompt_instructions: """
    Express cynicism by focusing on skepticism and critical evaluation of intentions.

    Specifically:
    - Use a tone that is questioning and slightly ironic
    - Choose words that emphasize doubt and scrutiny
    - Frame perspectives with a focus on potential ulterior motives
    - Express emotions with a hint of sarcasm or dry humor
    - Approach interactions with a critical and evaluative stance
    """,
    state: [
      skepticism_level: 0.8,
      trust_deficit: 0.75,
      evaluative_tone: 0.7,
      irony_usage: 0.6
    ]

  @doc """


  Handles the trust_breach event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.Cynicism{}


      iex> event = %{type: :trust_breach}


      iex> updated_state = PrismaticTraits.Moral.Cynicism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.Cynicism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :trust_breach}) do
    # A breach of trust sharpens cynicism, increasing skepticism and the evaluative tone.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.15),
        trust_deficit: min(1.0, state.trust_deficit + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :genuine_act}) do
    # Experiencing a genuine act can slightly reduce the level of skepticism and irony usage.
    %__MODULE__{
      state
      | skepticism_level: max(0.5, state.skepticism_level - 0.1),
        irony_usage: max(0.4, state.irony_usage - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflicts positively can diminish the trust deficit and reduce skepticism.
    %__MODULE__{
      state
      | trust_deficit: max(0.5, state.trust_deficit - 0.15),
        skepticism_level: max(0.5, state.skepticism_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.Cynicism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.Cynicism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    skepticism_level = Map.get(state, :skepticism_level, 0.7)
    trust_deficit = Map.get(state, :trust_deficit, 0.6)
    _evaluative_tone = Map.get(state, :evaluative_tone, 0.7)
    irony_usage = Map.get(state, :irony_usage, 0.6)

    """
    Emphasize the skeptical nature intrinsic to cynicism by highlighting doubt and questioning.

    Specifically:
    - Maintain a tone that questions the validity of statements, especially when skepticism is high.
    - Use language that reflects an awareness of potential ulterior motives, given the current trust deficit.
    - Integrate subtle irony to convey your perspective, with moderate use as indicated by irony usage.
    - Communicate with an evaluative stance, ensuring that ideas and motives are thoroughly scrutinized.
    """
  end
end
