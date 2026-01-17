defmodule PrismaticTraits.Communicative.AggressiveDebate do
  @moduledoc """
  Aggressive_debate trait implementation representing a strong inclination towards assertive and confrontational communication.

  This trait reflects a tendency toward rigorous argumentation, dominance in discussion, and influences behaviors such as initiating debates and challenging opposing views.The Aggressive Debate trait represents a communication style characterized by assertiveness and a drive to challenge and persuade others. Individuals with this trait are adept at navigating complex arguments and are often seen as dominant in discussions. This trait influences behaviors such as initiating discussions, questioning assumptions, and persisting in debates until a resolution is found.
  """

  use PrismaticTraits.TraitBehaviour

  @compatible_traits [
    PrismaticTraits.Cognitive.CriticalThinking,
    PrismaticTraits.Emotional.Resilience,
    PrismaticTraits.Communicative.Charismatic
  ]

  @opposing_traits [
    PrismaticTraits.Cognitive.Passivity,
    PrismaticTraits.Emotional.Sensitivity,
    PrismaticTraits.Communicative.Submissive
  ]

  @influence_aspects [
    :argument_strength,
    :persuasiveness,
    :verbal_dominance,
    :conflict_navigation,
    :opinion_assertion
  ]

  @impl true
  def handle_event(state, %{type: :engage_debate}) do
    # Engaging in a debate typically enhances argument strength and verbal dominance.
    %{
      state
      | argument_strength: min(1.0, state.argument_strength + 0.1),
        verbal_dominance: min(1.0, state.verbal_dominance + 0.15)
    }
  end

  def handle_event(state, %{type: :receive_criticism}) do
    # Receiving criticism might decrease persuasiveness and opinion assertion temporarily.
    %{
      state
      | persuasiveness: max(0.5, state.persuasiveness - 0.1),
        opinion_assertion: max(0.6, state.opinion_assertion - 0.1)
    }
  end

  def handle_event(state, %{type: :resolution_achieved}) do
    # Achieving resolution in a debate can stabilize the trait's intensity.
    %{
      state
      | argument_strength: max(0.7, state.argument_strength - 0.1),
        conflict_navigation: min(1.0, state.conflict_navigation + 0.1)
    }
  end

  def handle_event(state, %{type: :heated_argument}) do
    # Participating in a heated argument can increase verbal dominance but may strain persuasiveness.
    %{
      state
      | verbal_dominance: min(1.0, state.verbal_dominance + 0.1),
        persuasiveness: max(0.5, state.persuasiveness - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _argument_strength = Map.get(state, :argument_strength, 0.75)
    _persuasiveness = Map.get(state, :persuasiveness, 0.7)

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
