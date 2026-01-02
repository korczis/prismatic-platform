defmodule PrismaticTraits.Cognitive.AggressiveCommunication do
  @moduledoc """
  Aggressive_communication trait implementation representing a forceful and dominating communication style.

  This trait reflects a tendency toward assertiveness, confrontation, and directness, influencing behaviors such as argumentation, persuasion, and sometimes intimidation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `argumentation_style` - Argumentation style (0.0 to 1.0)
  - `persuasive_ability` - Persuasive ability (0.0 to 1.0)
  - `conflict_resolution_approach` - Conflict resolution approach (0.0 to 1.0)
  - `dominance_in_discussion` - Dominance in discussion (0.0 to 1.0)
  - `defensiveness` - Defensiveness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          argumentation_style: float(),
          persuasive_ability: float(),
          conflict_resolution_approach: float(),
          dominance_in_discussion: float(),
          defensiveness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the aggressive communication is channeled into strong leadership and assertive persuasion.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, the trait can lead to heightened defensiveness and potential escalation.
      negative: 0.9,
      # During conflict, the trait manifests as increased confrontation and reduced compromise.
      conflict: 0.7
    },
    social_setting: %{
      # In public settings, this trait amplifies to command attention and assert dominance.
      public: 1.3,
      # Baseline
      private: 1.0,
      # Presence of authority figures may temper the trait to avoid repercussions.
      authority_figure_present: 0.8,
      # Among peers, the trait can lead to competitive dialogue and persuasive arguments.
      peer_group: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :aggressive_communication,
    # Reflects a strong inclination towards aggressive communication.
    base_strength: 70,
    description: """
    This trait represents a communication style characterized by assertiveness and a tendency to dominate conversations.
    It influences behaviors such as arguing, persuading, and sometimes intimidating others to achieve one's goals.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Persuasiveness,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.PassiveCommunication,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.ConflictAvoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :argumentation_style,
      :persuasive_ability,
      :conflict_resolution_approach,
      :dominance_in_discussion,
      :defensiveness
    ],
    prompt_instructions: """
    Express aggressive communication with strong and direct language.

    Specifically:
    - Use assertive and commanding tone.
    - Choose words that emphasize strength and certainty.
    - Frame discussions from a position of authority and control.
    - Convey emotions with intensity and directness.
    - Approach interactions with a goal-oriented mindset.
    """,
    state: [
      argumentation_style: 0.8,
      persuasive_ability: 0.7,
      conflict_resolution_approach: 0.6,
      dominance_in_discussion: 0.85,
      defensiveness: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AggressiveCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AggressiveCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AggressiveCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback increases confidence, enhancing argumentation style and persuasive ability.
    %__MODULE__{
      state
      | argumentation_style: min(1.0, state.argumentation_style + 0.1),
        persuasive_ability: min(1.0, state.persuasive_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to increased defensiveness, slightly dampening persuasive ability.
    %__MODULE__{
      state
      | defensiveness: min(1.0, state.defensiveness + 0.2),
        persuasive_ability: max(0.5, state.persuasive_ability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, dominance in discussion increases, but conflict resolution approach may decrease.
    %__MODULE__{
      state
      | dominance_in_discussion: min(1.0, state.dominance_in_discussion + 0.15),
        conflict_resolution_approach: max(0.4, state.conflict_resolution_approach - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AggressiveCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AggressiveCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    argumentation_style = Map.get(state, :argumentation_style, 0.8)
    persuasive_ability = Map.get(state, :persuasive_ability, 0.7)
    _conflict_resolution_approach = Map.get(state, :conflict_resolution_approach, 0.6)
    dominance_in_discussion = Map.get(state, :dominance_in_discussion, 0.85)
    _defensiveness = Map.get(state, :defensiveness, 0.65)

    """
    Express aggressive communication by emphasizing your strengths in discussion and persuasion.

    Specifically:
    - Highlight your argumentation skills, ensuring clarity and conviction in your points.
    - Leverage persuasive techniques to sway the audience with confidence.
    - Maintain a dominant presence in discussions, ensuring your voice and opinions are prioritized.
    - Use direct and assertive language to convey your message with impact and authority.
    """
  end
end
