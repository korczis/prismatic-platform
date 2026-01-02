defmodule PrismaticTraits.Cognitive.AuthoritativeLeadership do
  @moduledoc """
  Authoritative leadership trait implementation representing a commanding and visionary approach to leadership.

  This trait reflects a tendency toward decisive decision-making, clear direction-setting, and charisma. It influences behaviors such as inspiring others, maintaining control, and fostering a sense of purpose.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `team_motivation` - Team motivation (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `vision_communication` - Vision communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting: float(),
          team_motivation: float(),
          decision_making: float(),
          conflict_resolution: float(),
          vision_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance this trait's ability to inspire and lead with confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause this trait to become more rigid and directive.
      negative: 0.8,
      # During conflict, this trait may manifest as a strong, uncompromising stance.
      conflict: 0.7
    },
    decision_environment: %{
      # In strategic environments, this trait excels, providing vision and long-term planning.
      strategic: 1.3,
      # In operational settings, it maintains steady leadership but with less emphasis on vision.
      operational: 1.1,
      # In crisis situations, this trait thrives, taking decisive action and maintaining control.
      crisis: 1.4,
      # In routine environments, the influence of this trait might be less pronounced.
      routine: 0.9
    },
    team_dynamics: %{
      # A cohesive team amplifies the trait's ability to lead effectively and gain trust.
      cohesive: 1.2,
      # In fragmented teams, this trait might struggle to unify and motivate.
      fragmented: 0.8,
      # Diversity can enhance this trait by incorporating various perspectives into the vision.
      diverse: 1.1,
      # Homogeneous teams maintain the baseline influence of this trait.
      homogeneous: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :authoritative_leadership,
    base_strength: 75,
    description: """
    The authoritative leadership trait embodies a strong, decisive, and visionary approach to leadership. 
    It drives behaviors such as setting clear goals, inspiring confidence, and leading with charisma and authority. 
    This trait is characterized by a penchant for taking charge, making bold decisions, and motivating others to follow a shared vision.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.ConfidentCommunication,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.PassiveDecisionMaking,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Reservedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :team_motivation,
      :decision_making,
      :conflict_resolution,
      :vision_communication
    ],
    prompt_instructions: """
    Express authoritative leadership by emphasizing decisiveness and vision.

    Specifically:
    - Use assertive and confident tone
    - Employ language that conveys clarity and direction
    - Frame discussions around achieving goals and vision
    - Express emotions that inspire confidence and trust
    - Approach interactions by providing guidance and support
    """,
    state: [
      goal_setting: 0.85,
      team_motivation: 0.9,
      decision_making: 0.8,
      conflict_resolution: 0.75,
      vision_communication: 0.9
    ]

  @impl true
@doc """
Handles the team_success event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AuthoritativeLeadership{}
    iex> event = %{type: :team_success}
    iex> updated_state = PrismaticTraits.Cognitive.AuthoritativeLeadership.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AuthoritativeLeadership)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :team_success}) do

    # When a team succeeds, this trait's influence on goal setting and team motivation increases,
    # as successful outcomes reinforce confidence in leadership.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        team_motivation: min(1.0, state.team_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :strategic_decision}) do
    # Making a strategic decision enhances the trait's decision-making ability
    # and reinforces the visionary aspect of leadership.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        vision_communication: min(1.0, state.vision_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_arises}) do
    # Conflicts can diminish the trait's effectiveness in conflict resolution and team motivation,
    # as they may challenge the leader's authority.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        team_motivation: max(0.2, state.team_motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_operations}) do
    # In routine operations, the trait's influence on decision-making and vision communication
    # might be less pronounced, given the lack of necessity for strong leadership actions.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.1),
        vision_communication: max(0.3, state.vision_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AuthoritativeLeadership.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AuthoritativeLeadership.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.85)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Demonstrate authoritative leadership by focusing on setting clear goals and making decisive decisions.

    Specifically:
    - Assertively articulate the vision and goals with clarity
    - Use confident language that conveys authority and direction
    - Frame communication around achieving objectives and inspiring trust
    - Encourage and motivate the team towards shared goals
    - Provide decisive guidance and support in decision-making processes
    """
  end
end
