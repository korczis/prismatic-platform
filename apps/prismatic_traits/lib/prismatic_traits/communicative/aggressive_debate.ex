defmodule PrismaticTraits.Communicative.AggressiveDebate do
  @moduledoc """
  Aggressive_debate trait implementation representing a strong inclination towards assertive and confrontational communication.

  This trait reflects a tendency toward rigorous argumentation, dominance in discussion, and influences behaviors such as initiating debates and challenging opposing views.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait thrives, leading to more spirited debates.
      positive: 1.3,
      # Baseline interaction where the trait is expressed at its natural intensity.
      neutral: 1.0,
      # In negative situations, the trait may become defensive but maintains assertiveness.
      negative: 0.9,
      # During conflict, this trait may lead to heightened confrontational tactics.
      conflict: 0.7
    },
    audience_size: %{
      # Engaging with a small group can intensify the focus and depth of debate.
      small: 1.1,
      # Baseline where the trait is expressed normally.
      medium: 1.0,
      # In large groups, the trait may be moderated to avoid overwhelming others.
      large: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :aggressive_debate,
    base_strength: 70,
    description: """
    The Aggressive Debate trait represents a communication style characterized by assertiveness and a drive to challenge and persuade others. Individuals with this trait are adept at navigating complex arguments and are often seen as dominant in discussions. This trait influences behaviors such as initiating discussions, questioning assumptions, and persisting in debates until a resolution is found.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Communicative.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Passivity,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Communicative.Submissive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :argument_strength,
      :persuasiveness,
      :verbal_dominance,
      :conflict_navigation,
      :opinion_assertion
    ],
    prompt_instructions: """
    Express the Aggressive Debate trait by focusing on assertive and convincing discourse.

    Specifically:
    - Use a confident and assertive tone
    - Choose words that convey strength and certainty
    - Frame arguments in a persuasive and compelling manner
    - Express emotions with intensity and passion
    - Approach interactions with a goal of leading the conversation
    """,
    state: [
      argument_strength: 0.8,
      persuasiveness: 0.75,
      verbal_dominance: 0.7,
      conflict_navigation: 0.65,
      opinion_assertion: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :engage_debate}) do
    # Engaging in a debate typically enhances argument strength and verbal dominance.
    %__MODULE__{
      state
      | argument_strength: min(1.0, state.argument_strength + 0.1),
        verbal_dominance: min(1.0, state.verbal_dominance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_criticism}) do
    # Receiving criticism might decrease persuasiveness and opinion assertion temporarily.
    %__MODULE__{
      state
      | persuasiveness: max(0.5, state.persuasiveness - 0.1),
        opinion_assertion: max(0.6, state.opinion_assertion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resolution_achieved}) do
    # Achieving resolution in a debate can stabilize the trait's intensity.
    %__MODULE__{
      state
      | argument_strength: max(0.7, state.argument_strength - 0.1),
        conflict_navigation: min(1.0, state.conflict_navigation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :heated_argument}) do
    # Participating in a heated argument can increase verbal dominance but may strain persuasiveness.
    %__MODULE__{
      state
      | verbal_dominance: min(1.0, state.verbal_dominance + 0.1),
        persuasiveness: max(0.5, state.persuasiveness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    argument_strength = Map.get(state, :argument_strength, 0.75)
    persuasiveness = Map.get(state, :persuasiveness, 0.7)

    """
    Express the Aggressive Debate trait by leveraging your strong argumentation skills.

    Specifically:
    - Utilize your argument_strength to build compelling and well-supported cases
    - Enhance persuasiveness by addressing counterpoints directly
    - Maintain a confident and assertive tone throughout discussions
    - Drive conversations towards resolution with verbal dominance
    - Assert your opinions with clarity and conviction, adapting to the audience's response
    """
  end
end
