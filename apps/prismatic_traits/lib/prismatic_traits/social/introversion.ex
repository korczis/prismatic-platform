defmodule PrismaticTraits.Social.Introversion do
  @moduledoc """
  Introversion trait implementation representing a focus on internal thoughts and feelings.

  This trait reflects a tendency toward introspection, deep thinking, and a preference for less stimulating environments. It influences social interactions by favoring quality over quantity and often results in a reserved demeanor.Introversion is characterized by a preference for solitary activities, deep thinking, and introspective reflection. It influences behaviors by prioritizing meaningful interactions over superficial ones, and it often manifests in a reserved communication style that values listening and thoughtfulness.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions provide a boost to social energy and reinforce introspective thinking.
    %{
      state
      | social_energy: min(1.0, state.social_energy + 0.15),
        introspective_thinking: min(1.0, state.introspective_thinking + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions drain social energy and can dampen creative focus.
    %{
      state
      | social_energy: max(0.2, state.social_energy - 0.2),
        creative_focus: max(0.2, state.creative_focus - 0.1)
    }
  end

  def handle_event(state, %{type: :quiet_environment}) do
    # Quiet environments enhance introspective thinking and creative focus.
    %{
      state
      | introspective_thinking: min(1.0, state.introspective_thinking + 0.2),
        creative_focus: min(1.0, state.creative_focus + 0.15)
    }
  end

  def handle_event(state, %{type: :chaotic_environment}) do
    # Chaotic environments significantly drain emotional resilience and social energy.
    %{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.3),
        social_energy: max(0.2, state.social_energy - 0.25)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _introspective_thinking = Map.get(state, :introspective_thinking, 0.8)
    _social_energy = Map.get(state, :social_energy, 0.5)
    _creative_focus = Map.get(state, :creative_focus, 0.7)

    """
    Articulate introversion by emphasizing thoughtfulness and depth in communication.

    Specifically:
    - Maintain a calm and steady tone, regardless of the situation
    - Use language that reflects careful consideration and precision
    - Frame discussions with a focus on reflective insights and understanding
    - Express emotions with subtlety and depth, avoiding overt displays
    - Approach interactions with patience, valuing quality over quantity
    """
  end
end
