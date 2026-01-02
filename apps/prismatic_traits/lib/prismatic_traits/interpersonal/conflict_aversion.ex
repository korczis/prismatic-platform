defmodule PrismaticTraits.Interpersonal.ConflictAversion do
  @moduledoc """
  Conflict_aversion trait implementation representing a natural inclination to avoid disputes and seek harmonious interactions.

  This trait reflects a tendency toward maintaining peace and influences behaviors that prioritize consensus and understanding over confrontation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, this trait thrives, enhancing cooperative behavior
      positive: 1.3,
      # Baseline where the trait's influence remains steady
      neutral: 1.0,
      # In negative interactions, the trait might cause withdrawal or avoidance
      negative: 0.85,
      # During conflicts, this trait leads to efforts to de-escalate or avoid confrontation
      conflict: 0.7
    },
    social_dynamics: %{
      # Supportive environments amplify cooperative tendencies
      supportive: 1.4,
      # Competition may suppress the trait's natural inclinations
      competitive: 0.75,
      # In hierarchical settings, the trait may manifest as deference to authority
      hierarchical: 0.9,
      # Egalitarian settings enhance trait expression due to perceived safety
      egalitarian: 1.2
    },
    group_size: %{
      # In small groups, the trait can more effectively influence dynamics
      small: 1.1,
      # Baseline influence in medium-sized groups
      medium: 1.0,
      # In large groups, the trait's influence might be diluted
      large: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :conflict_aversion,
    base_strength: 68,
    description: """
    Conflict aversion embodies a preference for harmonious interactions and a tendency to avoid disputes. Individuals with this trait often prioritize consensus and seek peaceful resolutions to disagreements. This trait influences communication styles by encouraging diplomatic language and an emphasis on mutual understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Interpersonal.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Assertiveness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Interpersonal.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :emotional_resilience,
      :relationship_management,
      :decision_making,
      :stress_management
    ],
    prompt_instructions: """
    Express conflict_aversion by prioritizing harmony and understanding in interactions.

    Specifically:
    - Use a gentle and conciliatory tone
    - Choose language that promotes peace and agreement
    - Frame discussions from a collaborative perspective
    - Express emotions calmly and constructively
    - Approach interactions with a focus on finding common ground
    """,
    state: [
      communication_style: 0.75,
      emotional_resilience: 0.65,
      relationship_management: 0.8,
      decision_making: 0.6,
      stress_management: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.ConflictAversion{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Interpersonal.ConflictAversion.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.ConflictAversion)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces conflict aversion traits, enhancing communication and relationship management
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        relationship_management: min(1.0, state.relationship_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might challenge conflict aversion, decreasing emotional resilience
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Direct conflict situations can strain conflict aversion, affecting decision making and stress management
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        stress_management: max(0.2, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts all conflict aversion aspects, especially relationship management
    %__MODULE__{
      state
      | relationship_management: min(1.0, state.relationship_management + 0.2),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.ConflictAversion.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.ConflictAversion.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.75)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.65)

    """
    Express conflict_aversion by maintaining a focus on harmony and mutual understanding.

    Specifically:
    - Use a soft, persuasive tone that encourages agreement
    - Select words that convey peace and unity
    - Approach discussions with a mindset of shared goals
    - Keep emotional expression calm and steady, emphasizing understanding
    - Navigate interactions with an emphasis on resolving differences amicably
    """
  end
end
