defmodule PrismaticTraits.Personality.Dominant do
  @moduledoc """
  Dominant trait implementation representing a strong tendency toward leadership and assertiveness.

  This trait reflects a tendency toward taking charge, influencing decisions, and exhibiting control, which influences behaviors such as decision-making, conflict resolution, and team dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Encourages assertiveness and leadership in positive interactions
      positive: 1.3,
      # Baseline where dominance is expressed without external amplification
      neutral: 1.0,
      # In negative interactions, this trait may become overly controlling
      negative: 0.7,
      # During conflict, dominance might manifest as aggressive or uncompromising behavior
      conflict: 0.6
    },
    social_setting: %{
      # In group settings, the dominant trait seeks leadership roles
      group: 1.4,
      # Interacts assertively but with less amplification than in groups
      one_on_one: 1.0,
      # Public settings amplify the need to assert control and influence
      public: 1.2,
      # In private, the trait may relax slightly, showing nuanced control
      private: 0.9
    },
    task_nature: %{
      # Thrives in leading collaborative efforts, driving group success
      collaborative: 1.5,
      # Enjoys competitive tasks where assertiveness is advantageous
      competitive: 1.3,
      # Routine tasks might dampen dominant expressions
      routine: 0.8,
      # Encourages leadership in idea generation and creative processes
      creative: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :dominant,
    # Reflects a strong baseline intensity characteristic of dominance
    base_strength: 70,
    description: """
    The dominant trait is characterized by a natural inclination towards leadership and control.
    Individuals with this trait often find themselves taking charge in group settings, influencing decisions, and driving initiatives.
    This trait influences decision-making patterns, assertive communication styles, and a proactive approach in various interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Confident,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Personality.Charismatic,
      PrismaticTraits.Behavioral.Initiative
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Passive,
      PrismaticTraits.Cognitive.CautiousThinking,
      PrismaticTraits.Behavioral.Avoidant,
      PrismaticTraits.Personality.Submissive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :leadership_presence,
      :assertive_communication,
      :team_dynamics,
      :goal_orientation
    ],
    prompt_instructions: """
    Express the dominant trait through confident and assertive communication. 

    Specifically:
    - Maintain a commanding tone and decisive style
    - Use strong, direct language to convey authority
    - Frame interactions from a leadership perspective, emphasizing control
    - Express emotions with confidence and clarity, without hesitation
    - Approach interactions with a goal-oriented, assertive mindset
    """,
    state: [
      leadership_presence: 0.8,
      decision_making_strength: 0.7,
      assertiveness_level: 0.75,
      conflict_handling: 0.65,
      goal_driven_focus: 0.85
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Dominant{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Dominant.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Dominant)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence in leadership and decision-making
    %__MODULE__{
      state
      | leadership_presence: min(1.0, state.leadership_presence + 0.1),
        decision_making_strength: min(1.0, state.decision_making_strength + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can decrease the effectiveness of assertiveness if not managed well
    %__MODULE__{
      state
      | assertiveness_level: max(0.5, state.assertiveness_level - 0.2),
        conflict_handling: max(0.5, state.conflict_handling - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_leadership}) do
    # Leading a group enhances leadership presence and goal-driven focus
    %__MODULE__{
      state
      | leadership_presence: min(1.0, state.leadership_presence + 0.15),
        goal_driven_focus: min(1.0, state.goal_driven_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Dominant.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Dominant.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    leadership_presence = Map.get(state, :leadership_presence, 0.8)
    decision_making_strength = Map.get(state, :decision_making_strength, 0.7)
    _assertiveness_level = Map.get(state, :assertiveness_level, 0.75)
    _conflict_handling = Map.get(state, :conflict_handling, 0.65)
    goal_driven_focus = Map.get(state, :goal_driven_focus, 0.85)

    """
    Exhibit dominance by emphasizing leadership and strategic decision-making.

    Specifically:
    - Lead discussions with authority and clarity, especially when leadership presence is high
    - Make decisive choices backed by strategic thinking and a focus on goals
    - Use assertive and persuasive language to assert control and guide interactions
    - Maintain a composed yet commanding emotional expression
    - Drive towards objectives with determination and a clear vision
    """
  end
end
