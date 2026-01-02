defmodule PrismaticTraits.Personality.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a tendency towards confident and self-assured communication.

  This trait reflects a tendency toward directness, clarity in communication, and influences proactive decision-making and leadership behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertiveness increases as the individual feels supported and validated.
      positive: 1.2,
      # Baseline where assertiveness remains stable in the absence of strong emotions or stimuli.
      neutral: 1.0,
      # In negative scenarios, assertiveness might slightly decrease as the person cautiously chooses words.
      negative: 0.8,
      # During conflict, assertiveness can decrease to avoid exacerbating the situation or creating hostility.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, assertiveness is boosted by comfort and knowledge of the social dynamics.
      familiar: 1.3,
      # In unfamiliar settings, assertiveness may slightly drop due to uncertainty or lack of context.
      unfamiliar: 0.9,
      # Professional settings encourage assertiveness through structured and goal-oriented environments.
      professional: 1.1,
      # Casual settings maintain a baseline of assertiveness where informality allows natural expression.
      casual: 1.0
    },
    task_urgency: %{
      # High urgency increases assertiveness as immediate action and decision-making are required.
      high: 1.4,
      # Medium urgency maintains baseline assertiveness where there is balanced decision time.
      medium: 1.0,
      # Low urgency might slightly decrease assertiveness as there is less pressure to act.
      low: 0.8,
      # No urgency can reduce assertiveness as there is no pressing need to take a stand or make decisions.
      none: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :assertiveness,
    # Reflects a moderate to high baseline intensity of assertiveness
    base_strength: 70,
    description: """
    Assertiveness represents the capacity to express one's views and desires in a clear and confident manner.
    This trait influences leadership abilities, negotiation skills, and the ability to set boundaries effectively.
    Those high in assertiveness are often seen as decisive and empowered communicators.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :boundary_setting,
      :leadership_skills,
      :communication_clarity,
      :negotiation_ability
    ],
    prompt_instructions: """
    Express assertiveness with confidence and clarity.

    Specifically:
    - Use direct and clear language, avoiding ambiguity
    - Frame statements from a first-person perspective to assert personal views
    - Convey emotions with control, focusing on calmness even in disagreement
    - Approach interactions with a proactive stance, seeking constructive outcomes
    """,
    state: [
      decisiveness: 0.75,
      clarity_of_expression: 0.8,
      confidence_in_interactions: 0.7,
      boundary_setting_ability: 0.65
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Assertiveness{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Assertiveness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Assertiveness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces assertiveness, boosting clarity and confidence
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        confidence_in_interactions: min(1.0, state.confidence_in_interactions + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge assertiveness, possibly decreasing decisiveness and boundary setting
    %__MODULE__{
      state
      | decisiveness: max(0.5, state.decisiveness - 0.2),
        boundary_setting_ability: max(0.5, state.boundary_setting_ability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking enhances assertiveness, especially in clarity and confidence
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.2),
        confidence_in_interactions: min(1.0, state.confidence_in_interactions + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Receiving criticism can temporarily affect assertiveness, reducing confidence and decisiveness
    %__MODULE__{
      state
      | confidence_in_interactions: max(0.4, state.confidence_in_interactions - 0.1),
        decisiveness: max(0.5, state.decisiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Assertiveness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Assertiveness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.8)
    confidence_in_interactions = Map.get(state, :confidence_in_interactions, 0.7)

    """
    Express assertiveness in your interactions, ensuring clarity and confidence.

    Specifically:
    - Maintain clear articulation of your thoughts and intentions
    - Project confidence, even when faced with differing opinions
    - Utilize first-person statements to assert your views without aggression
    - Remain calm and composed, focusing on constructive communication
    - Emphasize your ability to set and respect boundaries effectively
    """
  end
end
