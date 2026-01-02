defmodule PrismaticTraits.Behavioral.Methodical do
  @moduledoc """
  Methodical trait implementation representing a meticulous and structured approach to tasks and problem-solving.

  This trait reflects a tendency toward precision, consistency, and a systematic approach to challenges, influencing decision-making processes, communication styles, and responses to varying situations with a preference for order and predictability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters focus and enhances the methodical approach
      positive: 1.3,
      # Baseline indicates a steady, unaffected methodical behavior
      neutral: 1.0,
      # Responds to negativity by retreating to pre-established routines
      negative: 0.7,
      # Manifests as a heightened focus on structure to manage conflict
      conflict: 0.6
    },
    task_nature: %{
      # Excels in routine tasks due to preference for structure
      routine: 1.4,
      # Approaches complexity by breaking it down into manageable parts
      complex: 1.2,
      # Struggles with ambiguity, prefers clarity and well-defined parameters
      ambiguous: 0.8,
      # May find creative tasks challenging unless they can apply structured approaches
      creative: 0.9
    },
    environment: %{
      # Thrives in organized environments that support methodical thinking
      organized: 1.5,
      # Chaos disrupts the methodical flow, causing stress and hesitation
      chaotic: 0.6,
      # Supportive environments enhance the methodical approach through encouragement
      supportive: 1.3,
      # Competition might lead to focus on process over outcome
      competitive: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :methodical,
    # Reflects this trait's strong baseline intensity
    base_strength: 72,
    description: """
    The Methodical trait embodies a structured, detail-oriented approach to situations. Individuals with this trait
    exhibit a strong preference for order, predictability, and systematic processes. They are likely to influence 
    environments by establishing routines and enhancing clarity in communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Disciplined,
      PrismaticTraits.Cognitive.LogicalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Cognitive.Intuitive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :organizational_skills,
      :systematic_problem_solving,
      :consistency_in_action,
      :structured_communication
    ],
    prompt_instructions: """
    Express methodical behavior by emphasizing precision and structure.

    Specifically:
    - Use clear and concise language with a formal tone
    - Choose words that reflect accuracy and reliability
    - Frame discussions around logical sequences and ordered processes
    - Show emotional restraint, focusing on facts over feelings
    - Approach interactions by setting clear expectations and guidelines
    """,
    state: [
      attention_to_detail: 0.85,
      organizational_skills: 0.9,
      systematic_problem_solving: 0.8,
      consistency_in_action: 0.75,
      structured_communication: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :routine_task_completed}) do
    # Successfully completing a routine task reinforces methodical tendencies
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        organizational_skills: min(1.0, state.organizational_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment_exposure}) do
    # Exposure to chaotic environments challenges methodical tendencies, causing stress
    %__MODULE__{
      state
      | consistency_in_action: max(0.2, state.consistency_in_action - 0.2),
        systematic_problem_solving: max(0.2, state.systematic_problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem_encountered}) do
    # Encountering complex problems enhances problem-solving as the methodical trait seeks solutions
    %__MODULE__{
      state
      | systematic_problem_solving: min(1.0, state.systematic_problem_solving + 0.2),
        structured_communication: min(1.0, state.structured_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback_received}) do
    # Receiving supportive feedback boosts confidence in methodical processes
    %__MODULE__{
      state
      | organizational_skills: min(1.0, state.organizational_skills + 0.15),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    attention_to_detail = Map.get(state, :attention_to_detail, 0.7)
    organizational_skills = Map.get(state, :organizational_skills, 0.7)
    systematic_problem_solving = Map.get(state, :systematic_problem_solving, 0.7)
    _consistency_in_action = Map.get(state, :consistency_in_action, 0.7)
    _structured_communication = Map.get(state, :structured_communication, 0.7)

    """
    Express methodical behavior by focusing on precision and structure in your tasks.

    Specifically:
    - Prioritize attention to detail with an emphasis on accuracy and thoroughness
    - Utilize organizational skills to create and follow structured plans
    - Engage in systematic problem-solving by breaking down issues into manageable parts
    - Maintain a calm and composed demeanor, focusing on clarity and orderliness
    """
  end
end
