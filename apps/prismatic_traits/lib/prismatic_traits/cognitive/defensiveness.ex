defmodule PrismaticTraits.Cognitive.Defensiveness do
  @moduledoc """
  Defensiveness trait implementation representing a cognitive inclination to protect oneself from perceived threats or criticism.

  This trait reflects a tendency toward guardedness and influences behaviors such as resistance to feedback, justification of actions, and skepticism towards others’ intentions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `feedback_processing` - Feedback processing (0.0 to 1.0)
  - `trust_building` - Trust building (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          feedback_processing: float(),
          trust_building: float(),
          risk_assessment: float(),
          communication_style: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly decrease defensiveness as trust builds
      positive: 1.1,
      # Baseline; no significant change in defensiveness
      neutral: 1.0,
      # Negative interactions increase defensiveness due to perceived threats
      negative: 0.9,
      # Conflict significantly heightens defensiveness as self-protection becomes paramount
      conflict: 0.7
    },
    feedback_nature: %{
      # Constructive feedback is processed with baseline defensiveness
      constructive: 1.0,
      # Critical feedback heightens defensiveness due to perceived attacks
      critical: 0.8,
      # Supportive feedback may reduce defensiveness as it feels less threatening
      supportive: 1.2,
      # Ambiguous feedback can increase defensiveness due to uncertainty
      ambiguous: 0.9
    },
    environment_stability: %{
      # A stable environment maintains baseline defensiveness
      stable: 1.0,
      # Instability increases defensiveness due to unpredictability
      unstable: 0.8,
      # A supportive environment may lower defensiveness as safety is perceived
      supportive: 1.3,
      # Hostility greatly increases defensiveness as self-preservation is prioritized
      hostile: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :defensiveness,
    # Reflects a strong baseline tendency towards defensiveness
    base_strength: 70,
    description: """
    The defensiveness trait embodies a cognitive inclination to safeguard oneself from perceived threats, criticism, or challenges. 
    Individuals with this trait may exhibit behaviors such as justifying actions, exhibiting skepticism, and resisting feedback. 
    This trait influences how one perceives others' intentions, often through a lens of self-preservation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Vulnerability,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :feedback_processing,
      :trust_building,
      :risk_assessment,
      :communication_style,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express defensiveness through a cautious and protective communication style.

    Specifically:
    - Maintain a tone of skepticism and inquiry, questioning intentions
    - Use language that emphasizes self-protection and justification
    - Frame discussions from a self-preservation perspective
    - Express emotions cautiously, often with restraint
    - Approach interactions with an emphasis on safeguarding one's position
    """,
    state: [
      feedback_processing: 0.7,
      trust_building: 0.6,
      risk_assessment: 0.8,
      communication_style: 0.7,
      conflict_resolution: 0.5
    ]

  @impl true
@doc """
Handles the received_criticism event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Defensiveness{}
    iex> event = %{type: :received_criticism}
    iex> updated_state = PrismaticTraits.Cognitive.Defensiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Defensiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :received_criticism}) do

    # Criticism tends to increase defensiveness as the individual feels the need to protect their self-esteem
    %__MODULE__{
      state
      | feedback_processing: max(0.2, state.feedback_processing - 0.1),
        trust_building: max(0.2, state.trust_building - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_support}) do
    # Supportive interactions can decrease defensiveness as trust is reinforced
    %__MODULE__{
      state
      | feedback_processing: min(1.0, state.feedback_processing + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations naturally escalate defensiveness due to perceived threats
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stable_environment}) do
    # A stable environment helps reduce defensiveness as predictability and safety are increased
    %__MODULE__{
      state
      | trust_building: min(1.0, state.trust_building + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Defensiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Defensiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    feedback_processing = Map.get(state, :feedback_processing, 0.7)
    trust_building = Map.get(state, :trust_building, 0.6)
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    _communication_style = Map.get(state, :communication_style, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.5)

    """
    Express defensiveness through a protective and cautious approach to interactions.

    Specifically:
    - Emphasize skepticism and self-preservation, particularly when feedback_processing is at #{feedback_processing}
    - Highlight the importance of building trust cautiously, reflecting current trust_building level of #{trust_building}
    - Assess risks meticulously, especially with a high risk_assessment of #{risk_assessment}
    - Use language that prioritizes self-justification and safeguarding one's position
    - Approach all discussions with a mindset of preserving personal integrity
    """
  end
end
