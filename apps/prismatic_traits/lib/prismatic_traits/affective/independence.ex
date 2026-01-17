defmodule PrismaticTraits.Affective.Independence do
  @moduledoc """
  Independence trait implementation representing a strong preference for self-reliance and autonomy.

  This trait reflects a tendency toward self-directed action and decision-making and influences behaviors such as problem-solving, leadership, and the prioritization of personal goals.The Independence trait is characterized by a preference for autonomy and self-direction. Individuals with this trait tend to thrive when given freedom and control over their decisions and actions. This trait influences behaviors such as leadership, innovation, and a proactive approach to challenges.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :received_positive_feedback}) do
    # Positive feedback reinforces the trait of independence, enhancing confidence in decision-making and problem-solving.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :faced_with_conflict}) do
    # Conflict may cause a slight decrease in independent behaviors as it might require collaboration to resolve.
    %{
      state
      | leadership_style: max(0.3, state.leadership_style - 0.2),
        risk_taking_behavior: max(0.3, state.risk_taking_behavior - 0.15)
    }
  end

  def handle_event(state, %{type: :assigned_creative_task}) do
    # A creative task boosts independence traits, encouraging innovative problem-solving and personal goal setting.
    %{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        personal_goal_setting: min(1.0, state.personal_goal_setting + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Independence.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Independence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _decision_making = Map.get(state, :decision_making, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.8)
    _leadership_style = Map.get(state, :leadership_style, 0.7)

    """
    Express independence by focusing on personal empowerment and self-directed actions.

    Specifically:
    - Use language that emphasizes self-reliance and innovation
    - Highlight personal strengths in decision-making and problem-solving
    - Communicate from a perspective of leadership and initiative
    - Express emotions through the lens of individual achievement and growth
    - Approach challenges with a confident and proactive stance
    """
  end
end
