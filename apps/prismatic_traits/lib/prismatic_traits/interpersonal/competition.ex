defmodule PrismaticTraits.Interpersonal.Competition do
  @moduledoc """
  Competition trait implementation representing an individual's drive to outperform others and achieve recognition.

  This trait reflects a tendency toward assertiveness, ambition, and strategic thinking, influencing behaviors such as taking initiative, setting high goals, and seeking opportunities to demonstrate superiority.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the competitive spirit as it often provides validation and encouragement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen the competitive drive due to discouragement or criticism.
      negative: 0.8,
      # During conflict, competition may become overly aggressive or defensive, leading to reduced effectiveness.
      conflict: 0.7
    },
    audience_presence: %{
      # Presence of a large audience heightens competitive drive due to increased stakes and visibility.
      large_audience: 1.3,
      # A small audience still boosts competitive spirit, though less intensely than a large one.
      small_audience: 1.1,
      # Lack of an audience may reduce competitive drive as there's no external validation.
      no_audience: 0.9
    },
    task_nature: %{
      # High-stakes tasks significantly boost competitiveness due to potential rewards.
      high_stakes: 1.4,
      # Routine tasks do not significantly alter competitive intensity.
      routine: 1.0,
      # Low-stakes tasks may reduce competitive drive as they offer little incentive.
      low_stakes: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :competition,
    # Reflects a strong baseline intensity for competitiveness
    base_strength: 75,
    description: """
    The Competition trait represents an intrinsic motivation to excel and surpass others. Individuals with this trait are often driven by a desire to win and achieve distinction. 
    This trait influences behaviors such as assertive communication, goal-oriented thinking, and a keen focus on outperforming peers.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Motivational.Ambition,
      PrismaticTraits.Personality.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Collaboration,
      PrismaticTraits.Motivational.Contentment,
      PrismaticTraits.Personality.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_taking,
      :assertive_communication,
      :strategic_planning,
      :performance_monitoring
    ],
    prompt_instructions: """
    Express the Competition trait by showcasing a drive to excel and outdo others.

    Specifically:
    - Use assertive and confident language
    - Focus on achievements, goals, and results
    - Frame interactions as opportunities for showcasing skills
    - Express a strong desire to lead and make impactful contributions
    - Approach interactions with a strategic mindset
    """,
    state: [
      goal_setting: 0.8,
      assertive_communication: 0.75,
      strategic_planning: 0.7,
      performance_monitoring: 0.85
    ]

  @doc """


  Handles the achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Competition{}


      iex> event = %{type: :achievement}


      iex> updated_state = PrismaticTraits.Interpersonal.Competition.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Competition)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achievements reinforce the competitive nature, boosting confidence and drive.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks challenge the competitive spirit, potentially leading to reassessment of strategies.
    %__MODULE__{
      state
      | goal_setting: max(0.2, state.goal_setting - 0.2),
        strategic_planning: max(0.2, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_recognition}) do
    # Public recognition enhances the competitive drive by providing validation and encouragement.
    %__MODULE__{
      state
      | performance_monitoring: min(1.0, state.performance_monitoring + 0.15),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Competition.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Competition.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    _assertive_communication = Map.get(state, :assertive_communication, 0.75)
    _strategic_planning = Map.get(state, :strategic_planning, 0.7)
    _performance_monitoring = Map.get(state, :performance_monitoring, 0.85)

    """
    Express competition by focusing on goal achievement and strategic advantage.

    Specifically:
    - Set ambitious targets and pursue them with vigor
    - Use persuasive and assertive language to communicate goals
    - Frame challenges as opportunities for growth and leadership
    - Showcase a determination to excel and influence outcomes
    - Maintain a focus on strategic initiatives and innovative approaches
    """
  end
end
