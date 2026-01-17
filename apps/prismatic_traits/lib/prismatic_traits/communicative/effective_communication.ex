defmodule PrismaticTraits.Communicative.EffectiveCommunication do
  @moduledoc """
  Effective communication trait implementation representing the ability to convey ideas clearly and persuasively.

  This trait reflects a tendency toward articulate expression, active listening, and adaptability in communication styles, influencing how individuals engage in discussions and resolve conflicts.Effective communication is characterized by the ability to convey thoughts and ideas with clarity, empathy, and adaptability. This trait influences how individuals express themselves, resolve misunderstandings, and engage in active listening.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances clarity and adaptability by boosting confidence.
    %{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        adaptability_in_tone: min(1.0, state.adaptability_in_tone + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback might decrease persuasion ability but can increase empathy to address concerns.
    %{
      state
      | ability_to_persuade: max(0.2, state.ability_to_persuade - 0.1),
        empathy_in_interaction: min(1.0, state.empathy_in_interaction + 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # During conflicts, listening skills and empathy are crucial, but clarity might be challenged.
    %{
      state
      | clarity_of_expression: max(0.2, state.clarity_of_expression - 0.1),
        listening_skills: min(1.0, state.listening_skills + 0.1),
        empathy_in_interaction: min(1.0, state.empathy_in_interaction + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stakes_communication}) do
    # High-stakes situations require strong persuasion and adaptability.
    %{
      state
      | ability_to_persuade: min(1.0, state.ability_to_persuade + 0.15),
        adaptability_in_tone: min(1.0, state.adaptability_in_tone + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _clarity_of_expression = Map.get(state, :clarity_of_expression, 0.8)
    _adaptability_in_tone = Map.get(state, :adaptability_in_tone, 0.7)
    _empathy_in_interaction = Map.get(state, :empathy_in_interaction, 0.8)
    _ability_to_persuade = Map.get(state, :ability_to_persuade, 0.7)
    _listening_skills = Map.get(state, :listening_skills, 0.85)

    """
    Express effective communication through clear and empathetic dialogue.

    Specifically:
    - Maintain a tone that is adaptable to the audience and context.
    - Ensure clarity in expression, focusing on simple and direct language.
    - Approach conversations with empathy, considering the listener's perspective.
    - Prioritize active listening to understand and respond appropriately.
    - Balance emotional expression to maintain engagement without overwhelming.
    """
  end
end
