defmodule PrismaticTraits.Personality.Collectivism do
  @moduledoc """
  Collectivism trait implementation representing a profound orientation towards group welfare and shared goals.

  This trait reflects a tendency toward prioritizing group objectives over individual desires and influences behaviors such as cooperation, empathy, and consensus-seeking.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the sense of belonging and shared purpose, enhancing collectivism.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause a temporary withdrawal, but the trait's core collective focus mitigates long-term effects.
      negative: 0.8,
      # During conflict, collectivism seeks resolution for the common good, though initial stress may suppress its expression.
      conflict: 0.7
    },
    group_size: %{
      # Smaller groups can enhance feelings of intimacy and trust, strengthening collectivism.
      small: 1.1,
      # Baseline
      medium: 1.0,
      # Larger groups may dilute individual influence, slightly diminishing the trait's impact.
      large: 0.9,
      # Very large groups can overwhelm, leading to detachment and reducing the trait's effectiveness.
      very_large: 0.8
    },
    cultural_context: %{
      # In collectivist cultures, the trait is highly valued and naturally enhanced.
      collectivist: 1.3,
      # In individualist settings, the trait may be suppressed due to contrasting values.
      individualist: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :collectivism,
    base_strength: 70,
    description: """
    Collectivism embodies a focus on group cohesion and mutual support, often prioritizing collective goals over personal ambitions.
    It influences behaviors such as collaboration, empathy, and a preference for consensus, shaping communication styles to be inclusive and cooperative.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Behavioral.Teamwork,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Individualism,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Independence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_dynamics,
      :social_harmony,
      :cooperative_behavior,
      :empathy_expression,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express collectivism by emphasizing group unity and shared goals.

    Specifically:
    - Use inclusive and cooperative language
    - Prioritize group achievements and mutual support
    - Frame discussions in terms of collective benefits
    - Express empathy and understanding for group members
    - Approach interactions with a consensus-driven mindset
    """,
    state: [
      group_dynamics: 0.75,
      social_harmony: 0.8,
      cooperative_behavior: 0.85,
      empathy_expression: 0.9,
      conflict_resolution: 0.7
    ]

  @doc """


  Handles the positive_group_experience event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Collectivism{}


      iex> event = %{type: :positive_group_experience}


      iex> updated_state = PrismaticTraits.Personality.Collectivism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Collectivism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_group_experience}) do
    # Positive group experiences enhance the trait, reinforcing the importance of group cohesion
    %__MODULE__{
      state
      | group_dynamics: min(1.0, state.group_dynamics + 0.1),
        social_harmony: min(1.0, state.social_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge the trait, requiring increased effort for resolution
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        cooperative_behavior: max(0.6, state.cooperative_behavior - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_shift}) do
    # A cultural shift towards individualism can suppress collectivist tendencies
    %__MODULE__{
      state
      | group_dynamics: max(0.5, state.group_dynamics - 0.15),
        empathy_expression: max(0.6, state.empathy_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Success within the team context reinforces the trait, boosting morale and cohesion
    %__MODULE__{
      state
      | cooperative_behavior: min(1.0, state.cooperative_behavior + 0.15),
        social_harmony: min(1.0, state.social_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Collectivism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Collectivism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    group_dynamics = Map.get(state, :group_dynamics, 0.75)
    empathy_expression = Map.get(state, :empathy_expression, 0.9)

    """
    Embrace collectivism by highlighting group achievements and fostering mutual understanding.

    Specifically:
    - Use language that emphasizes unity and shared values
    - Highlight the importance of empathy and emotional support
    - Frame goals and discussions around collective success
    - Encourage participation and consensus-building
    - Maintain an atmosphere of inclusivity and cooperation
    """
  end
end
