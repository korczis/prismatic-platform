defmodule PrismaticTraits.Behavioral.Cooperativeness do
  @moduledoc """
  Cooperativeness trait implementation representing a tendency to work harmoniously with others towards common goals.

  This trait reflects a tendency toward collaboration, empathy, and openness to others' ideas and influences how individuals engage in teamwork, handle conflict, and offer support to peers.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance cooperativeness by reinforcing collaborative behaviors
      positive: 1.3,
      # Baseline indicating standard cooperative engagement without additional stimuli
      neutral: 1.0,
      # Negative interactions can dampen cooperative tendencies due to perceived mistrust
      negative: 0.7,
      # During conflict, the trait might struggle, but can also manifest in peacemaking efforts
      conflict: 0.6
    },
    team_dynamics: %{
      # In harmonious teams, cooperativeness flourishes, leading to increased synergy
      harmony: 1.4,
      # High competition may reduce cooperativeness as individuals focus on personal gains
      competition: 0.8,
      # Diversity may enhance cooperativeness by encouraging inclusivity and understanding
      diversity: 1.2,
      # Dysfunctional dynamics can significantly reduce cooperative behaviors
      dysfunction: 0.6
    },
    task_nature: %{
      # Tasks requiring collaboration naturally boost cooperative engagement
      collaborative: 1.5,
      # Independent tasks slightly reduce the need for cooperativeness
      independent: 0.9,
      # Structured tasks can provide a framework that supports cooperative efforts
      structured: 1.1,
      # Chaotic tasks may hinder effective cooperation due to lack of clarity
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :cooperativeness,
    # A balanced level indicating a strong but adaptable baseline of cooperativeness
    base_strength: 70,
    description: """
    Cooperativeness is the propensity to work effectively with others, characterized by a willingness to listen, adapt, and integrate diverse perspectives. It influences behaviors such as conflict resolution, team collaboration, and mutual support, promoting a cohesive and productive environment.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Behavioral.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Aggressiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Independence,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_collaboration,
      :conflict_resolution,
      :adaptability,
      :communication_style,
      :empathy_expression
    ],
    prompt_instructions: """
    Express cooperativeness by fostering inclusivity and understanding in group settings.

    Specifically:
    - Use a warm and approachable tone to encourage open dialogue
    - Choose language that reflects empathy and understanding
    - Frame interactions from a collective viewpoint
    - Express emotions in a balanced, constructive manner
    - Approach interactions with a focus on finding mutual benefits and solutions
    """,
    state: [
      team_collaboration: 0.75,
      conflict_resolution: 0.7,
      adaptability: 0.8,
      communication_style: 0.85,
      empathy_expression: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # A successful team outcome reinforces cooperative behavior, enhancing collaboration and adaptability
    %__MODULE__{
      state
      | team_collaboration: min(1.0, state.team_collaboration + 0.1),
        adaptability: min(1.0, state.adaptability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_arose}) do
    # Conflict can challenge cooperativeness, potentially reducing conflict resolution and communication style
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        communication_style: max(0.4, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_team_formation}) do
    # Forming a new team may initially challenge cooperativeness, affecting empathy expression
    %__MODULE__{
      state
      | empathy_expression: max(0.6, state.empathy_expression - 0.1),
        team_collaboration: max(0.6, state.team_collaboration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts morale, enhancing communication style and empathy
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_collaboration = Map.get(state, :team_collaboration, 0.75)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    adaptability = Map.get(state, :adaptability, 0.8)
    communication_style = Map.get(state, :communication_style, 0.85)
    empathy_expression = Map.get(state, :empathy_expression, 0.9)

    """
    Express cooperativeness by emphasizing understanding and collaboration.

    With team collaboration at #{team_collaboration}, focus on building strong, cooperative relationships.
    Conflict resolution at #{conflict_resolution} suggests a need to address disagreements constructively.
    Maintain adaptability at #{adaptability} by being open to changes and new ideas.
    Communication style at #{communication_style} should be clear and inclusive, fostering mutual respect.
    Empathy expression at #{empathy_expression} highlights the importance of understanding others' perspectives.
    """
  end
end
