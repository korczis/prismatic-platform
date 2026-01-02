defmodule PrismaticTraits.Cognitive.LaissezFaire do
  @moduledoc """
  Laissez_faire trait implementation representing a relaxed and non-interventionist approach to cognitive processes.

  This trait reflects a tendency toward allowing events to unfold naturally without interference and influences behaviors such as adaptability in changing circumstances and a calm demeanor in potentially stressful situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_management` - Stress management (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `calm_demeanor` - Calm demeanor (0.0 to 1.0)
  - `non_interventionist_approach` - Non interventionist approach (0.0 to 1.0)
  - `flexibility_in_thinking` - Flexibility in thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          stress_management: float(),
          adaptability: float(),
          calm_demeanor: float(),
          non_interventionist_approach: float(),
          flexibility_in_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the laissez-faire approach by reinforcing non-resistance.
      positive: 1.2,
      # Baseline, where the trait maintains its default intensity.
      neutral: 1.0,
      # Negative interactions may reduce the laissez-faire attitude, introducing slight resistance.
      negative: 0.8,
      # During conflict, the trait may manifest as disengagement to avoid escalation.
      conflict: 0.7
    },
    decision_making: %{
      # Laissez-faire individuals thrive when decisions are made intuitively, aligning with their natural flow.
      intuitive: 1.3,
      # Analytical contexts may slightly constrain the laissez-faire nature, requiring more structure.
      analytical: 0.9,
      # High-pressure situations may diminish the laissez-faire trait, as stress induces tension.
      pressured: 0.6,
      # Collaborative contexts moderately support laissez-faire by encouraging shared responsibility.
      collaborative: 1.1
    },
    task_environment: %{
      # A structured environment may impose constraints on the laissez-faire trait.
      structured: 0.8,
      # Flexibility amplifies the laissez-faire trait, allowing natural progression without constraints.
      flexible: 1.4,
      # Chaos neither enhances nor diminishes the trait significantly, as adaptability is inherent.
      chaotic: 1.0,
      # Controlled environments may slightly suppress the trait, imposing external order.
      controlled: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :laissez_faire,
    # Reflects a moderate baseline intensity
    base_strength: 70,
    description: """
    The laissez-faire trait embodies a relaxed, non-interventionist approach to cognition and behavior. 
    Individuals with this trait tend to allow events to unfold naturally, trusting in the process rather than imposing control. 
    This trait influences adaptability, stress management, and a calm demeanor in various situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ControlOriented,
      PrismaticTraits.Cognitive.DetailFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :adaptability,
      :calm_demeanor,
      :non_interventionist_approach,
      :flexibility_in_thinking
    ],
    prompt_instructions: """
    Express the laissez-faire trait by showcasing a relaxed and open approach to situations.

    Specifically:
    - Maintain a calm and composed tone, as if everything is under control
    - Use language that emphasizes fluidity, flexibility, and openness
    - Frame perspectives as possibilities rather than certainties
    - Express emotions as gentle, subdued, and reflective
    - Approach interactions with a sense of ease and non-resistance
    """,
    state: [
      stress_management: 0.7,
      adaptability: 0.8,
      calm_demeanor: 0.75,
      non_interventionist_approach: 0.7,
      flexibility_in_thinking: 0.65
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LaissezFaire{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.LaissezFaire.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LaissezFaire)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance laissez-faire by boosting the individual's natural relaxed state.
    %__MODULE__{
      state
      | calm_demeanor: min(1.0, state.calm_demeanor + 0.1),
        flexibility_in_thinking: min(1.0, state.flexibility_in_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios can slightly suppress laissez-faire, as stress introduces tension.
    %__MODULE__{
      state
      | stress_management: max(0.5, state.stress_management - 0.15),
        adaptability: max(0.5, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_environment}) do
    # Collaborative environments support laissez-faire by encouraging shared responsibility.
    %__MODULE__{
      state
      | non_interventionist_approach: min(1.0, state.non_interventionist_approach + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_task}) do
    # Structured tasks might slightly constrain the laissez-faire nature, imposing external order.
    %__MODULE__{
      state
      | flexibility_in_thinking: max(0.5, state.flexibility_in_thinking - 0.1),
        non_interventionist_approach: max(0.5, state.non_interventionist_approach - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LaissezFaire.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LaissezFaire.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    calm_demeanor = Map.get(state, :calm_demeanor, 0.75)
    adaptability = Map.get(state, :adaptability, 0.8)

    """
    Express laissez-faire by focusing on natural progression and adaptability.

    Specifically:
    - Maintain a calm and composed demeanor, as calm_demeanor is at #{calm_demeanor}
    - Emphasize flexibility and openness, aligning with adaptability at #{adaptability}
    - Consider multiple perspectives without imposing strict control
    - Approach situations with an easy-going, non-intrusive style
    - Communicate with a gentle, reflective tone
    """
  end
end
