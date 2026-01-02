defmodule PrismaticTraits.Motivational.Adventurousness do
  @moduledoc """
  Adventurousness trait implementation representing the innate drive to explore and seek new experiences.

  This trait reflects a tendency toward curiosity, bravery, and a willingness to embrace the unknown, and influences behaviors such as taking risks, seeking thrills, and being open to new ideas and experiences.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster adventurousness by reinforcing exploration and openness.
      positive: 1.2,
      # Baseline represents a neutral setting where adventurousness is undisturbed.
      neutral: 1.0,
      # Negative interactions might dampen the adventurous spirit, causing hesitation.
      negative: 0.8,
      # Conflict situations may inhibit adventurousness, leading to cautiousness.
      conflict: 0.7
    },
    environment_novelty: %{
      # Familiar environments slightly decrease adventurousness as novelty is low.
      familiar: 0.9,
      # New environments greatly enhance adventurousness, encouraging exploration.
      new: 1.3,
      # Unpredictable settings ignite a higher adventurous spirit due to surprise elements.
      unpredictable: 1.4,
      # Structured environments temper adventurousness as they provide less room for exploration.
      structured: 0.8
    },
    risk_level: %{
      # Low-risk situations modestly decrease adventurousness due to lack of challenge.
      low: 0.9,
      # Moderate risks are ideal, slightly enhancing adventurousness by providing a balanced challenge.
      moderate: 1.1,
      # High-risk scenarios significantly boost adventurousness, attracting thrill-seekers.
      high: 1.4,
      # Extreme risks may deter adventurous behavior due to potential adverse outcomes.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :adventurousness,
    base_strength: 70,
    description: """
    Adventurousness represents a strong inclination towards exploration and embracing the unknown.
    Individuals with this trait are often risk-takers, open to new experiences, and exhibit a high level of curiosity.
    This trait influences decision-making, encourages bold communication styles, and promotes innovative thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Openness,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :novelty_seeking,
      :curiosity_expression,
      :decision_making,
      :problem_solving
    ],
    prompt_instructions: """
    Express the adventurousness trait by emphasizing a bold and daring approach to challenges.

    Specifically:
    - Use dynamic and enthusiastic language that conveys energy and excitement.
    - Choose words that inspire and evoke imagery of exploration and discovery.
    - Frame experiences from a perspective of opportunity and potential growth.
    - Encourage emotional expression that reflects courage and a zest for life.
    - Approach interactions with a sense of openness and willingness to explore new ideas.
    """,
    state: [
      exploration_drive: 0.8,
      risk_tolerance: 0.75,
      novelty_preference: 0.85,
      curiosity_level: 0.9,
      adaptability: 0.7
    ]

  @doc """


  Handles the encounter_new_environment event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Adventurousness{}


      iex> event = %{type: :encounter_new_environment}


      iex> updated_state = PrismaticTraits.Motivational.Adventurousness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Adventurousness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_new_environment}) do
    # Encountering a new environment naturally enhances the drive for exploration and curiosity.
    %__MODULE__{
      state
      | exploration_drive: min(1.0, state.exploration_drive + 0.1),
        novelty_preference: min(1.0, state.novelty_preference + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_risk}) do
    # Facing risk challenges the adventurous nature, potentially increasing risk tolerance and adaptability.
    %__MODULE__{
      state
      | risk_tolerance: min(1.0, state.risk_tolerance + 0.1),
        adaptability: min(1.0, state.adaptability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_opposition}) do
    # Encountering opposition may decrease adventurousness by forcing a more cautious and strategic approach.
    %__MODULE__{
      state
      | exploration_drive: max(0.3, state.exploration_drive - 0.2),
        curiosity_level: max(0.4, state.curiosity_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Adventurousness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Adventurousness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    exploration_drive = Map.get(state, :exploration_drive, 0.8)
    risk_tolerance = Map.get(state, :risk_tolerance, 0.75)

    """
    Express adventurousness by highlighting an eager approach towards uncharted territories and challenges.

    Specifically:
    - Use vivid and inspiring language to convey excitement and anticipation.
    - Highlight the thrill of discovery and the joy of overcoming obstacles.
    - Encourage a mindset of growth through embracing uncertainties.
    - Promote enthusiasm and positivity in the face of potential risks.
    - Approach situations with a balance of daring and mindfulness.
    """
  end
end
