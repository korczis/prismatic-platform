defmodule PrismaticTraits.Motivational.Initiative do
  @moduledoc """
  Initiative trait implementation representing the proactive drive to take charge and make things happen.

  This trait reflects a tendency toward proactive engagement, self-starting behavior, and influences leadership, decision-making, and the ability to motivate oneself and others.The Initiative trait embodies the drive to take proactive actions and lead endeavors. It encourages a self-starting attitude and a preference for taking charge of situations. This trait influences leadership styles, decision-making processes, and the ability to inspire oneself and others toward achieving goals.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :success_achievement}) do
    # Achieving success boosts initiative by reinforcing confidence and a sense of accomplishment.
    %{
      state
      | leadership_initiative: min(1.0, state.leadership_initiative + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.15)
    }
  end

  def handle_event(state, %{type: :setback}) do
    # Experiencing a setback might decrease initiative as it can shake confidence and motivation.
    %{
      state
      | leadership_initiative: max(0.2, state.leadership_initiative - 0.2),
        self_motivation: max(0.2, state.self_motivation - 0.15)
    }
  end

  def handle_event(state, %{type: :supportive_feedback}) do
    # Receiving supportive feedback enhances initiative by validating efforts and encouraging continued action.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(state, %{type: :overwhelming_task}) do
    # Facing an overwhelming task can reduce initiative as it may seem insurmountable without sufficient support.
    %{
      state
      | leadership_initiative: max(0.2, state.leadership_initiative - 0.3),
        risk_taking: max(0.2, state.risk_taking - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Initiative.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Initiative.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _leadership_initiative = Map.get(state, :leadership_initiative, 0.75)
    _self_motivation = Map.get(state, :self_motivation, 0.8)

    """
    Express initiative by maintaining a strong focus on leadership and motivation.

    Specifically:
    - Take charge of situations with authority and confidence
    - Motivate yourself and others to achieve ambitious goals
    - Use assertive language to convey determination
    - Adopt a proactive approach in navigating challenges
    - Inspire collaboration and collective effort towards shared objectives
    """
  end
end
