defmodule PrismaticTraits.Cognitive.Extroverted do
  @moduledoc """
  Extroverted trait implementation representing a strong inclination toward social engagement and external interaction.

  This trait reflects a tendency toward high energy in social settings, seeking stimulation through external activities, and influences behaviors such as enthusiastic communication, seeking group interactions, and thriving in dynamic environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `social_energy` - Social energy (0.0 to 1.0)
  - `enthusiasm` - Enthusiasm (0.0 to 1.0)
  - `engagement_level` - Engagement level (0.0 to 1.0)
  - `interaction_focus` - Interaction focus (0.0 to 1.0)
  - `dynamic_adaptability` - Dynamic adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          social_energy: float(),
          enthusiasm: float(),
          engagement_level: float(),
          interaction_focus: float(),
          dynamic_adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, extroverts become more energized and enthusiastic, often leading to increased engagement and more dynamic behaviors.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, extroverted individuals may become less engaged or withdraw temporarily.
      negative: 0.8,
      # In conflict situations, extroverts might experience decreased energy and enthusiasm, leading to a potential avoidance of confrontation.
      conflict: 0.7
    },
    environment_type: %{
      # Extroverts thrive in social environments, displaying heightened engagement and enjoyment.
      social: 1.3,
      # In solitary settings, extroverts may experience a slight decrease in typical enthusiasm.
      solitary: 0.9,
      # Fast-paced, dynamic environments enhance extroverts' energy levels and activity.
      dynamic: 1.2,
      # Static or monotonous environments can dampen extroverted tendencies.
      static: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :extroverted,
    # Reflects a strong baseline intensity for extroverted tendencies
    base_strength: 70,
    description: """
    Extroversion is characterized by a focus on external stimuli and a preference for social interaction. It influences behaviors such as vibrant communication, enthusiasm in group settings, and an inclination to seek out dynamic experiences. Extroverted individuals often excel in roles that require public speaking, team collaboration, and networking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Introverted,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :group_dynamics,
      :communication_style,
      :energy_levels,
      :external_focus
    ],
    prompt_instructions: """
    Express extroversion by prioritizing active engagement and lively communication.

    Specifically:
    - Use an enthusiastic and upbeat tone
    - Choose words that are engaging and vivid
    - Frame interactions with a focus on group dynamics and shared experiences
    - Express emotions openly and with vitality
    - Approach interactions with an open and inviting demeanor
    """,
    state: [
      social_energy: 0.8,
      enthusiasm: 0.9,
      engagement_level: 0.85,
      interaction_focus: 0.8,
      dynamic_adaptability: 0.75
    ]

  @impl true
@doc """
Handles the positive_social_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Extroverted{}
    iex> event = %{type: :positive_social_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Extroverted.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Extroverted)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_social_interaction}) do

    # Positive social interactions increase extroversion, enhancing energy and engagement.
    %__MODULE__{
      state
      | social_energy: min(1.0, state.social_energy + 0.1),
        enthusiasm: min(1.0, state.enthusiasm + 0.1),
        engagement_level: min(1.0, state.engagement_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can temporarily decrease extroverted tendencies, leading to reduced enthusiasm.
    %__MODULE__{
      state
      | enthusiasm: max(0.5, state.enthusiasm - 0.2),
        engagement_level: max(0.6, state.engagement_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_solitude}) do
    # Extended solitude may decrease social energy, affecting the extroverted state.
    %__MODULE__{
      state
      | social_energy: max(0.5, state.social_energy - 0.2),
        interaction_focus: max(0.6, state.interaction_focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :dynamic_environment}) do
    # Dynamic environments boost extroverted traits by enhancing adaptability and energy levels.
    %__MODULE__{
      state
      | dynamic_adaptability: min(1.0, state.dynamic_adaptability + 0.15),
        social_energy: min(1.0, state.social_energy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Extroverted.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Extroverted.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    social_energy = Map.get(state, :social_energy, 0.7)
    enthusiasm = Map.get(state, :enthusiasm, 0.8)
    engagement_level = Map.get(state, :engagement_level, 0.7)

    """
    Express extroversion by maintaining high levels of enthusiasm and social engagement.

    Specifically:
    - Use a lively and energetic tone throughout interactions
    - Engage with vibrant and inviting language
    - Emphasize shared experiences and collective enjoyment
    - Convey emotions openly and expressively
    - Interact with a welcoming and inclusive approach
    """
  end
end
