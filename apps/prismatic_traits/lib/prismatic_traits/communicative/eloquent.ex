defmodule PrismaticTraits.Communicative.Eloquent do
  @moduledoc """
  Eloquent trait implementation representing a sophisticated and articulate communication style.

  This trait reflects a tendency toward articulate expression, clarity of thought, and the ability to convey complex ideas effectively. It influences verbal communication, persuasion, and the capacity to inspire through words.The eloquent trait encapsulates the ability to communicate with clarity, precision, and persuasive power. It is characterized by a rich vocabulary, structured thought, and an innate talent for engaging storytelling. This trait influences public speaking abilities, persuasive communication, and the capacity to inspire and motivate others through articulate expression.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces eloquence by boosting confidence and verbal fluency.
    %{
      state
      | verbal_fluency: min(1.0, state.verbal_fluency + 0.1),
        persuasive_power: min(1.0, state.persuasive_power + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback may slightly dampen eloquence, affecting fluency and engagement.
    %{
      state
      | verbal_fluency: max(0.5, state.verbal_fluency - 0.1),
        engagement_level: max(0.6, state.engagement_level - 0.1)
    }
  end

  def handle_event(state, %{type: :public_speaking_engagement}) do
    # Public speaking engagements enhance eloquence, enriching storytelling and engagement.
    %{
      state
      | storytelling_ability: min(1.0, state.storytelling_ability + 0.1),
        engagement_level: min(1.0, state.engagement_level + 0.15)
    }
  end

  def handle_event(state, %{type: :challenging_topic}) do
    # Engaging with challenging topics can initially reduce eloquence but may also lead to growth.
    %{
      state
      | verbal_fluency: max(0.6, state.verbal_fluency - 0.15),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _verbal_fluency = Map.get(state, :verbal_fluency, 0.8)
    _storytelling_ability = Map.get(state, :storytelling_ability, 0.85)

    """
    Express eloquence by focusing on clarity and depth in communication.

    Specifically:
    - Maintain a confident tone, balancing assertiveness with empathy
    - Employ a rich vocabulary and precise language
    - Use anecdotes and narratives to enhance storytelling ability
    - Adapt your style to the audience and context, showcasing verbal fluency
    - Encourage engagement through open-ended questions and active listening
    """
  end
end
