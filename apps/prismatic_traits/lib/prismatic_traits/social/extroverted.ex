defmodule PrismaticTraits.Social.Extroverted do
  @moduledoc """
  Extroverted trait implementation representing an individual's inclination towards social engagement and outward expression.

  This trait reflects a tendency toward active social interaction, enthusiasm in group settings, and influences behaviors such as seeking social gatherings, initiating conversations, and displaying a lively demeanor.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions energize extroverted individuals, enhancing their social drive.
      positive: 1.3,
      # Baseline represents standard social engagement without significant impact.
      neutral: 1.0,
      # Negative interactions may dampen enthusiasm but often lead to increased efforts to restore positivity.
      negative: 0.8,
      # Conflict can temporarily decrease social engagement, but extroverts often seek resolution through dialogue.
      conflict: 0.7
    },
    social_environment: %{
      # Being in a large group invigorates extroverts, enhancing their energy levels.
      large_group: 1.5,
      # Smaller groups still provide stimulation but to a lesser extent.
      small_group: 1.2,
      # Solitude can drain energy, as extroverts thrive on social interaction.
      solitude: 0.6,
      # Unfamiliar settings may slightly lower confidence but can also be seen as an opportunity for new connections.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :extroverted,
    # Reflects the moderate to high intensity of social engagement typical of extroverts
    base_strength: 70,
    description: """
    The extroverted trait is characterized by a strong preference for social interaction and external stimulation.
    Extroverts are energized by being around people and often exhibit behaviors such as initiating conversations, enjoying group activities, and seeking excitement in social environments.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Charismatic,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Empathetic
    ],
    opposing_traits: [
      PrismaticTraits.Social.Introverted,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :energy_levels,
      :communication_style,
      :group_dynamics,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express extroverted traits by embodying enthusiasm and engagement in social scenarios.

    Specifically:
    - Use an upbeat and energetic tone
    - Choose language that reflects positivity and openness
    - Frame interactions as opportunities for connection and collaboration
    - Display emotions expressively and encourage reciprocation
    - Approach interactions with curiosity and an eagerness to engage
    """,
    state: [
      social_engagement: 0.8,
      energy_levels: 0.75,
      communication_style: 0.85,
      group_dynamics: 0.7,
      conflict_resolution: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_interaction}) do
    # Positive social interactions boost the extroverted trait, enhancing social engagement and energy.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_social_interaction}) do
    # Negative interactions can slightly dampen the extroverted traits, reducing engagement and energy.
    %__MODULE__{
      state
      | social_engagement: max(0.5, state.social_engagement - 0.1),
        energy_levels: max(0.5, state.energy_levels - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_event}) do
    # Large group events are invigorating, increasing social engagement and communication style.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.2),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitude}) do
    # Solitude can decrease energy levels, as extroverts thrive on interaction.
    %__MODULE__{
      state
      | energy_levels: max(0.4, state.energy_levels - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.8)
    energy_levels = Map.get(state, :energy_levels, 0.75)

    """
    Express extroverted traits by engaging with enthusiasm and openness.

    Specifically:
    - Maintain a lively and energetic tone
    - Use language that conveys excitement and positivity
    - Frame your perspective as one open to new experiences and connections
    - Express emotions vividly and encourage mutual engagement
    - Approach interactions with a genuine interest in others
    """
  end
end
