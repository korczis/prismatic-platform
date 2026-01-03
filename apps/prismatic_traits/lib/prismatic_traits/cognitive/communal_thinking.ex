defmodule PrismaticTraits.Cognitive.CommunalThinking do
  @moduledoc """
  Communal_thinking trait implementation representing the inclination to prioritize group harmony and collective well-being.

  This trait reflects a tendency toward collaboration, empathy, and shared decision-making, and influences behaviors such as active listening, conflict resolution, and inclusive communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `active_listening` - Active listening (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `inclusive_communication` - Inclusive communication (0.0 to 1.0)
  - `team_cohesion` - Team cohesion (0.0 to 1.0)
  - `shared_decision_making` - Shared decision making (0.0 to 1.0)The communal_thinking trait emphasizes the importance of group cohesion and collective intelligence. Individuals with this trait are naturally attuned to fostering inclusive environments and enhancing team dynamics. They favor collaborative approaches, value diverse perspectives, and strive for consensus in decision-making processes.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_collaboration event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.CommunalThinking{}
      iex> event = %{type: :positive_collaboration}
      iex> updated_state = PrismaticTraits.Cognitive.CommunalThinking.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.CommunalThinking)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_collaboration}) do
    # Positive collaboration enhances active listening and team cohesion
    %{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        team_cohesion: min(1.0, state.team_cohesion + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_encounter}) do
    # Conflict encounters challenge conflict resolution skills and can reduce cohesion
    %{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        team_cohesion: max(0.2, state.team_cohesion - 0.15)
    }
  end

  def handle_event(state, %{type: :public_discussion}) do
    # Public discussions may inhibit inclusive communication due to perceived scrutiny
    %{
      state
      | inclusive_communication: max(0.2, state.inclusive_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks may not fully engage communal thinking, slightly reducing active listening
    %{
      state
      | active_listening: max(0.2, state.active_listening - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.CommunalThinking.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.CommunalThinking.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    inclusive_communication = Map.get(state, :inclusive_communication, 0.85)
    team_cohesion = Map.get(state, :team_cohesion, 0.75)

    """
    Express communal_thinking by nurturing an environment of mutual respect and understanding.

    Specifically:
    - Enhance active listening by focusing on others' viewpoints
    - Foster inclusive communication by valuing diverse voices
    - Strengthen team cohesion through shared experiences and goals
    - Approach all interactions with empathy and openness
    - Build consensus by integrating diverse insights into collective decisions
    """
  end
end
