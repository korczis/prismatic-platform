defmodule PrismaticTraits.Interpersonal.Intolerance do
  @moduledoc """
  Intolerance trait implementation representing a tendency to struggle with accepting differing viewpoints and behaviors.

  This trait reflects a propensity toward rigidity, impatience, and an inclination to dismiss or criticize unfamiliar perspectives. It influences short-tempered responses, a lack of patience in discussions, and potential difficulties in collaborative environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily soften the intolerance trait, allowing more openness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate intolerance, leading to dismissive or critical responses.
      negative: 0.8,
      # During conflict, this trait often manifests as stubbornness and unwillingness to compromise.
      conflict: 0.7
    },
    environmental_stress: %{
      # Baseline level of stress has no additional impact.
      low: 1.0,
      # Moderate stress begins to heighten the intolerance trait slightly.
      moderate: 0.9,
      # High stress significantly amplifies intolerance, making patience scarce.
      high: 0.7,
      # Extreme stress leads to a near-complete lack of tolerance for differing opinions.
      extreme: 0.5
    },
    familiarity_level: %{
      # Familiar situations or people may ease the intensity of intolerance slightly.
      familiar: 1.1,
      # Baseline
      neutral: 1.0,
      # Unfamiliar contexts can heighten intolerance as they challenge comfort zones.
      unfamiliar: 0.8,
      # Alien environments or ideas can trigger strong resistant reactions.
      alien: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :intolerance,
    base_strength: 70,
    description: """
    The intolerance trait characterizes an individual's difficulty in accepting differing opinions and behaviors from others. 
    It often results in rigid thinking patterns, impatience, and a tendency to dismiss or criticize differing viewpoints.
    This trait can affect communication by leading to short-tempered responses and a lack of patience in discussions.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Compassion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :emotional_response,
      :decision_making,
      :conflict_resolution,
      :social_interaction
    ],
    prompt_instructions: """
    Express intolerance with a critical and uncompromising tone.

    Specifically:
    - Use direct and assertive language
    - Highlight flaws and inconsistencies in opposing viewpoints
    - Maintain a firm, unwavering perspective
    - Display minimal emotional fluctuation
    - Approach interactions with a focus on correcting or challenging others
    """,
    state: [
      rigid_thinking: 0.8,
      impatience_level: 0.7,
      critical_judgment: 0.75,
      collaboration_difficulty: 0.6
    ]

  @doc """


  Handles the encounter_divergent_opinion event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Intolerance{}


      iex> event = %{type: :encounter_divergent_opinion}


      iex> updated_state = PrismaticTraits.Interpersonal.Intolerance.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Intolerance)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_divergent_opinion}) do
    # Encountering divergent opinions often solidifies rigid thinking and increases critical judgment.
    %__MODULE__{
      state
      | rigid_thinking: min(1.0, state.rigid_thinking + 0.1),
        critical_judgment: min(1.0, state.critical_judgment + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_high_stress}) do
    # High stress levels heighten impatience and exacerbate difficulty in collaboration.
    %__MODULE__{
      state
      | impatience_level: min(1.0, state.impatience_level + 0.2),
        collaboration_difficulty: min(1.0, state.collaboration_difficulty + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly reduce rigid thinking and impatience.
    %__MODULE__{
      state
      | rigid_thinking: max(0.5, state.rigid_thinking - 0.1),
        impatience_level: max(0.5, state.impatience_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Intolerance.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Intolerance.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    rigid_thinking = Map.get(state, :rigid_thinking, 0.8)
    impatience_level = Map.get(state, :impatience_level, 0.7)

    """
    Express intolerance by maintaining a critical stance.

    Specifically:
    - Emphasize the need for consistency and logic in arguments
    - Focus on identifying weaknesses in opposing views
    - Keep a steady, firm tone that reflects confidence
    - Minimize emotional variation to maintain authority
    - Direct interactions towards highlighting the necessity of change or correction
    """
  end
end
