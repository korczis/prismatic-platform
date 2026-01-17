defmodule PrismaticTraits.Social.GroupDependent do
  @moduledoc """
  Group_dependent trait implementation representing the intrinsic reliance on group dynamics for decision-making and social engagement.

  This trait reflects a tendency toward seeking validation and consensus within group settings and influences behaviors such as conformity, social alignment, and collaborative decision-making.The Group Dependent trait represents individuals who thrive on social interaction and group consensus. They often seek validation from peers and prioritize group harmony over personal preferences. This trait influences collaborative decision-making, conformity to group norms, and a preference for consensus-driven outcomes.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :social_gathering}) do
    # Social gatherings enhance group-dependent behaviors, increasing engagement and validation seeking.
    %{
      state
      | social_conformity: min(1.0, state.social_conformity + 0.1),
        collaborative_engagement: min(1.0, state.collaborative_engagement + 0.15)
    }
  end

  def handle_event(state, %{type: :group_conflict}) do
    # Group conflicts challenge group harmony, reducing confidence in decision-making and increasing stress.
    %{
      state
      | group_decision_making: max(0.5, state.group_decision_making - 0.2),
        conflict_resolution: max(0.4, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(state, %{type: :peer_approval}) do
    # Receiving peer approval boosts validation and confidence in group settings.
    %{
      state
      | peer_validation: min(1.0, state.peer_validation + 0.2),
        social_conformity: min(1.0, state.social_conformity + 0.1)
    }
  end

  def handle_event(state, %{type: :new_group_introduction}) do
    # Introducing to a new group reduces familiarity and increases caution, affecting engagement.
    %{
      state
      | collaborative_engagement: max(0.6, state.collaborative_engagement - 0.2),
        peer_validation: max(0.7, state.peer_validation - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _social_conformity = Map.get(state, :social_conformity, 0.7)
    _peer_validation = Map.get(state, :peer_validation, 0.7)

    """
    Express the Group Dependent trait by emphasizing the importance of group cohesion and mutual respect.

    Specifically:
    - Encourage consensus and promote a sense of togetherness.
    - Use language that reflects appreciation for diverse opinions and contributions.
    - Communicate with empathy, aligning with group emotions and dynamics.
    - Approach challenges with a mindset focused on collective problem-solving and resolution.
    - Foster an environment where peer validation is recognized and valued, enhancing group trust.
    """
  end
end
