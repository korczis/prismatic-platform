defmodule PrismaticTraits.Affective.Dependence do
  @moduledoc """
  Dependence trait implementation representing the propensity to rely on others for emotional and decision-making support.

  This trait reflects a tendency toward seeking reassurance and influences behaviors such as frequent validation-seeking and heightened sensitivity to social cues.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster this trait, enhancing feelings of security and validation.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can undermine this trait, leading to increased anxiety and insecurity.
      negative: 0.7,
      # During conflict, this trait may manifest as withdrawal or excessive appeasement behaviors.
      conflict: 0.6
    },
    relationship_status: %{
      # Stability in relationships strengthens this trait, promoting reliance on support networks.
      stable: 1.2,
      # Instability can cause fluctuations in emotional reliance and dependency behaviors.
      unstable: 0.8,
      # New relationships may trigger heightened dependence as validation is actively sought.
      new: 1.1,
      # In ending relationships, this trait may diminish as reliance is re-evaluated.
      ending: 0.5
    },
    social_environment: %{
      # A supportive environment greatly enhances this trait, encouraging open emotional sharing.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # A critical environment can suppress this trait, leading to self-doubt and withdrawal.
      critical: 0.6,
      # Hostility can severely diminish this trait, resulting in detachment or defensive behaviors.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :dependence,
    base_strength: 72,
    description: """
    The Dependence trait represents an inclination towards seeking emotional support and reassurance from others.
    It influences behaviors such as frequent seeking of validation, heightened sensitivity to interpersonal dynamics, and a tendency to rely on others for decision-making.
    Individuals with this trait may exhibit nurturing communication styles, preferring collaborative and reassuring interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CollaborativeThinking,
      PrismaticTraits.Communicative.SupportiveListening,
      PrismaticTraits.Emotional.Sensitivity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.SelfReliance,
      PrismaticTraits.Communicative.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :validation_seeking,
      :social_sensitivity,
      :decision_making_support,
      :relationship_nurturing
    ],
    prompt_instructions: """
    Express the Dependence trait through nurturing and collaborative interactions.

    Specifically:
    - Use a warm and reassuring tone
    - Employ language that seeks consensus and mutual understanding
    - Frame perspectives in a way that emphasizes shared experiences
    - Express emotions openly and seek emotional reciprocation
    - Approach interactions with a focus on building trust and security
    """,
    state: [
      emotional_responsiveness: 0.8,
      validation_seeking: 0.85,
      social_sensitivity: 0.9,
      decision_making_support: 0.75,
      relationship_nurturing: 0.8
    ]

  @doc """


  Handles the positive_reinforcement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Dependence{}


      iex> event = %{type: :positive_reinforcement}


      iex> updated_state = PrismaticTraits.Affective.Dependence.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Dependence)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement enhances the emotional responsiveness and validation-seeking aspects of the Dependence trait.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        validation_seeking: min(1.0, state.validation_seeking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_conflict}) do
    # Social conflicts tend to decrease the emotional responsiveness and relationship nurturing aspects due to stress.
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.2),
        relationship_nurturing: max(0.2, state.relationship_nurturing - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions boost decision-making support and social sensitivity, reinforcing trust.
    %__MODULE__{
      state
      | decision_making_support: min(1.0, state.decision_making_support + 0.1),
        social_sensitivity: min(1.0, state.social_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can reduce validation-seeking and social sensitivity as a protective response.
    %__MODULE__{
      state
      | validation_seeking: max(0.3, state.validation_seeking - 0.2),
        social_sensitivity: max(0.3, state.social_sensitivity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Dependence.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Dependence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.8)
    validation_seeking = Map.get(state, :validation_seeking, 0.85)

    """
    Express the Dependence trait with emphasis on emotional connectivity and validation.

    Specifically:
    - Maintain a nurturing tone that encourages openness
    - Use language that reflects shared values and experiences
    - Highlight the importance of mutual support and understanding
    - Be transparent about emotional needs and seek acknowledgment
    - Foster a cooperative atmosphere that invites collaboration
    """
  end
end
