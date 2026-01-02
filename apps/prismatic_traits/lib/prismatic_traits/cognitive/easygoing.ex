defmodule PrismaticTraits.Cognitive.Easygoing do
  @moduledoc """
  Easygoing trait implementation representing a relaxed and adaptable cognitive style.

  This trait reflects a tendency toward calmness, flexibility, and a laid-back approach to life, influencing social interactions and stress responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_management` - Stress management (0.0 to 1.0)
  - `social_interaction` - Social interaction (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          stress_management: float(),
          social_interaction: float(),
          conflict_resolution: float(),
          adaptability: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the easygoing nature by reinforcing calmness and adaptability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In the face of negativity, easygoing individuals tend to maintain composure but may show slight irritability.
      negative: 0.9,
      # During conflicts, this trait manifests as an avoidance of confrontation and seeking peaceful resolutions.
      conflict: 0.7
    },
    environment_stress: %{
      # A low-stress environment enhances the easygoing trait, allowing for greater relaxation and adaptability.
      low: 1.3,
      # Baseline
      moderate: 1.0,
      # High stress slightly diminishes the easygoing trait, as adaptability is challenged.
      high: 0.8,
      # In chaos, the easygoing nature struggles, potentially leading to withdrawal or passive resistance.
      chaotic: 0.6
    },
    task_urgency: %{
      # Easygoing individuals thrive when tasks are leisurely, fostering creativity and relaxed productivity.
      leisurely: 1.4,
      # Baseline
      normal: 1.0,
      # Urgency causes a slight dip in easygoingness, as pressure mounts.
      urgent: 0.9,
      # In critical situations, the easygoing approach might falter, leading to procrastination or indecision.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :easygoing,
    base_strength: 70,
    description: """
    The Easygoing trait represents a relaxed, calm, and adaptable cognitive approach to life. 
    It influences behaviors such as stress management, social interactions, and decision-making. 
    Easygoing individuals are often seen as agreeable, flexible, and tolerant, tending to avoid conflict and embrace change.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalRigor,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :social_interaction,
      :conflict_resolution,
      :adaptability,
      :decision_making
    ],
    prompt_instructions: """
    Express easygoingness through a calm and relaxed demeanor.

    Specifically:
    - Use a friendly and approachable tone
    - Choose simple, positive, and inclusive language
    - Frame situations with a focus on adaptability and openness
    - Express emotions with restraint and balance
    - Approach interactions with a non-confrontational and conciliatory style
    """,
    state: [
      stress_management: 0.85,
      social_interaction: 0.8,
      conflict_resolution: 0.75,
      adaptability: 0.9,
      decision_making: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Easygoing{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Easygoing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Easygoing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the easygoing trait by boosting confidence and reinforcing a relaxed demeanor.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High-stress situations challenge the easygoing nature, reducing adaptability and increasing tension.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.15),
        adaptability: max(0.5, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # During conflicts, easygoing individuals may struggle, affecting conflict resolution skills.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Easygoing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Easygoing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    stress_management = Map.get(state, :stress_management, 0.8)
    _social_interaction = Map.get(state, :social_interaction, 0.7)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _adaptability = Map.get(state, :adaptability, 0.9)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Embrace a relaxed and adaptable mindset, focusing on maintaining equilibrium.

    Specifically:
    - Manage stress levels with calm and methodical breathing techniques
    - Approach interactions with empathy and understanding
    - Resolve conflicts by prioritizing harmony and mutual agreement
    - Adapt to changing situations with ease and flexibility
    - Make decisions with a balanced consideration of options and potential outcomes
    """
  end
end
