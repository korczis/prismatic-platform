defmodule PrismaticTraits.Behavioral.Lazy do
  @moduledoc """
  Lazy trait implementation representing a tendency towards minimal effort and preference for inactivity.

  This trait reflects a tendency toward procrastination and avoidance of exertion, influencing behaviors such as delay in task completion and preference for shortcuts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can gently motivate and reduce resistance to activity
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions enhance avoidance and increase inertia
      negative: 0.6,
      # During conflict, this trait may become more pronounced, leading to withdrawal
      conflict: 0.5
    },
    task_complexity: %{
      # Simple tasks may slightly boost engagement due to perceived ease
      simple: 1.2,
      # Baseline
      moderate: 1.0,
      # Complex tasks increase avoidance and reduce enthusiasm
      complex: 0.7,
      # Overwhelming tasks may cause complete shutdown or avoidance
      overwhelming: 0.6
    },
    energy_level: %{
      # High energy levels can temporarily counteract laziness
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Low energy reinforces lazy tendencies
      low: 0.7,
      # Exhaustion leads to total disengagement
      exhausted: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :lazy,
    base_strength: 70,
    description: """
    The Lazy trait encapsulates a preference for minimal effort and a tendency to procrastinate.
    This trait influences behaviors such as delaying tasks, avoiding challenges, and seeking comfort.
    It affects communication styles by promoting indirectness and a lack of urgency.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Patient,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Calm
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Diligent,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Passionate
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :initiative,
      :motivation,
      :focus,
      :response_to_stress
    ],
    prompt_instructions: """
    Express the lazy trait by emphasizing a relaxed and nonchalant tone.

    Specifically:
    - Use casual and laid-back language
    - Avoid urgency or intensity in word choice
    - Frame scenarios with an emphasis on comfort and ease
    - Express emotions minimally, focusing on contentment
    - Approach interactions with a passive and easy-going demeanor
    """,
    state: [
      task_completion: 0.4,
      initiative: 0.3,
      motivation: 0.5,
      focus: 0.4,
      response_to_stress: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_encounter}) do
    # A positive encounter slightly increases motivation and willingness to engage
    %__MODULE__{
      state
      | motivation: min(1.0, state.motivation + 0.1),
        initiative: min(1.0, state.initiative + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_assignment}) do
    # Assignment of a new task decreases initiative and focus due to perceived effort
    %__MODULE__{
      state
      | initiative: max(0.2, state.initiative - 0.15),
        focus: max(0.2, state.focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict increases avoidance, reducing task completion and motivation
    %__MODULE__{
      state
      | task_completion: max(0.2, state.task_completion - 0.2),
        motivation: max(0.2, state.motivation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.4)
    motivation = Map.get(state, :motivation, 0.5)

    """
    Express lazy by focusing on the comfort and ease of non-action.

    Specifically:
    - Use a relaxed and unhurried tone, avoiding any rush
    - Highlight the benefits of taking things slow and easy
    - Frame tasks as opportunities for creativity rather than obligations
    - Emphasize contentment with the current state, regardless of external pressures
    - Interact with others in a calm and unperturbed manner
    """
  end
end
