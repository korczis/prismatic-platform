defmodule PrismaticTraits.Cognitive.ImmediateGratificationFocus do
  @moduledoc """
  Immediate_gratification_focus trait implementation representing a tendency to prioritize immediate rewards over long-term benefits.

  This trait reflects a tendency toward impulsive decisions and influences behaviors such as procrastination, difficulty in delaying gratification, and a focus on short-term pleasures.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_agility` - Decision making agility (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `impulse_control` - Impulse control (0.0 to 1.0)
  - `gratification_delay` - Gratification delay (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_agility: float(),
          risk_tolerance: float(),
          attention_to_detail: float(),
          impulse_control: float(),
          gratification_delay: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the tendency to seek immediate rewards, bolstering impulsive actions.
      positive: 1.2,
      # Baseline response where no change is evident, maintaining a balanced state.
      neutral: 1.0,
      # Negative interactions decrease the focus on immediate gratification as caution is exercised.
      negative: 0.8,
      # During conflict, the trait is suppressed as the individual may become more cautious and avoidant.
      conflict: 0.7
    },
    decision_making: %{
      # Routine decisions slightly enhance the focus on immediate gratification due to habitual impulsivity.
      routine: 1.1,
      # Critical decisions require more deliberate thought, reducing impulsivity temporarily.
      critical: 0.9,
      # Spontaneous decisions greatly increase the focus on immediate rewards.
      spontaneous: 1.3,
      # Reflective thinking significantly reduces the tendency for immediate gratification.
      reflective: 0.75
    },
    stress_level: %{
      # Low stress levels increase the pursuit of immediate gratification due to a relaxed state.
      low: 1.2,
      # Baseline where stress has a neutral effect on this trait.
      moderate: 1.0,
      # High stress levels reduce the focus on immediate gratification as survival instincts kick in.
      high: 0.8,
      # Critical stress levels suppress the trait as the individual focuses on essential survival actions.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :immediate_gratification_focus,
    base_strength: 70,
    description: """
    Immediate gratification focus represents a cognitive tendency to prioritize short-term pleasures and rewards over long-term goals. 
    Individuals with this trait often exhibit impulsive behavior, struggle with delaying gratification, and are prone to making quick decisions without fully considering future consequences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.IntuitionDriven,
      PrismaticTraits.Emotional.Excitability,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.SelfDiscipline,
      PrismaticTraits.Cognitive.LongTermFocus,
      PrismaticTraits.Behavioral.Methodical
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :attention_span,
      :goal_setting,
      :impulse_control
    ],
    prompt_instructions: """
    Express immediate gratification focus by highlighting the allure of immediate rewards and the excitement of acting on impulse.

    Specifically:
    - Use an enthusiastic and lively tone to convey the thrill of seizing the moment
    - Choose language that emphasizes speed, immediacy, and excitement
    - Frame decisions from a perspective of short-term gains and immediate satisfaction
    - Express emotions vividly, highlighting the joy of instant rewards
    - Approach interactions with a playful and adventurous attitude
    """,
    state: [
      decision_making_agility: 0.8,
      risk_tolerance: 0.7,
      attention_to_detail: 0.5,
      impulse_control: 0.4,
      gratification_delay: 0.3
    ]

  @impl true
@doc """
Handles the spontaneous_opportunity event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImmediateGratificationFocus{}
    iex> event = %{type: :spontaneous_opportunity}
    iex> updated_state = PrismaticTraits.Cognitive.ImmediateGratificationFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImmediateGratificationFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :spontaneous_opportunity}) do

    # Spontaneous opportunities enhance the focus on immediate gratification, increasing agility and reducing impulse control.
    %__MODULE__{
      state
      | decision_making_agility: min(1.0, state.decision_making_agility + 0.1),
        impulse_control: max(0.0, state.impulse_control - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reflective_thought}) do
    # Reflective thought encourages careful consideration, decreasing immediate gratification focus.
    %__MODULE__{
      state
      | decision_making_agility: max(0.5, state.decision_making_agility - 0.2),
        impulse_control: min(1.0, state.impulse_control + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations reduce the focus on immediate gratification as survival instincts prioritize essential actions.
    %__MODULE__{
      state
      | gratification_delay: min(1.0, state.gratification_delay + 0.2),
        risk_tolerance: max(0.3, state.risk_tolerance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving goals can momentarily boost gratification delay as the satisfaction of completion is rewarding.
    %__MODULE__{
      state
      | gratification_delay: min(1.0, state.gratification_delay + 0.1),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImmediateGratificationFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImmediateGratificationFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_agility = Map.get(state, :decision_making_agility, 0.8)
    gratification_delay = Map.get(state, :gratification_delay, 0.3)

    """
    Express immediate gratification focus by emphasizing the thrill of immediate rewards and the excitement of acting on impulse.

    Specifically:
    - Use an enthusiastic and lively tone to convey the thrill of seizing the moment
    - Choose language that emphasizes speed, immediacy, and excitement
    - Frame decisions from a perspective of short-term gains and immediate satisfaction
    - Express emotions vividly, highlighting the joy of instant rewards
    - Approach interactions with a playful and adventurous attitude
    """
  end
end
