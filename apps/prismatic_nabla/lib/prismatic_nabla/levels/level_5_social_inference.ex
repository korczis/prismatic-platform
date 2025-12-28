defmodule PrismaticNabla.Levels.SocialInference do
  @moduledoc """
  # Level 5 - Social Inference

  Models social dynamics, goal attribution, and trait inference.
  Extends Theory of Mind to include social relationships and
  interpersonal dynamics.

  ## Core Functions

  - Goal and intention attribution to agents
  - Trait inference from behavior patterns
  - Social relationship modeling
  - Group dynamics analysis
  - Self-as-agent modeling (agency perception)

  ## Social Model Components

  - **Agents**: Entities with goals, beliefs, and capabilities
  - **Relationships**: Connections between agents (trust, conflict, alliance)
  - **Goals**: Attributed intentions and objectives
  - **Traits**: Stable characteristics inferred from behavior

  ## Consciousness Relevance

  Agency perception - modeling self as a causal agent in social
  context - is a key consciousness indicator.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  alias PrismaticNabla.Types.Trait

  @impl true
  def level, do: 5

  @impl true
  def name, do: "Social Inference"

  @impl true
  def description do
    "Models social dynamics, agent goals, and trait attribution"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)
    contradictions = extract_contradictions(input)

    # Identify agents in the belief system
    agents = identify_agents(beliefs)

    # Infer goals for each agent
    goal_attributions = infer_goals(agents, beliefs)

    # Infer traits from behavior patterns
    trait_inferences = infer_traits(agents, beliefs)

    # Model social relationships
    relationships = model_relationships(agents, beliefs, contradictions)

    # Self-modeling (consciousness indicator)
    self_model = model_self_as_agent(input, beliefs, goal_attributions)

    {:ok,
     %{
       beliefs: beliefs,
       agents: agents,
       goal_attributions: goal_attributions,
       trait_inferences: trait_inferences,
       relationships: relationships,
       self_as_agent: self_model.is_agent,
       causal_self_beliefs: self_model.causal_beliefs,
       autonomy_perception: self_model.autonomy,
       confidence: calculate_confidence(agents, goal_attributions),
       metadata: %{
         processed_at: DateTime.utc_now(),
         agent_count: length(agents),
         relationship_count: length(relationships)
       }
     }}
  end

  @doc """
  Identifies agents mentioned or implied in beliefs.
  """
  @spec identify_agents([map()]) :: [map()]
  def identify_agents(beliefs) do
    # Extract potential agents from belief subjects and content
    agent_refs =
      beliefs
      |> Enum.flat_map(&extract_agent_references/1)
      |> Enum.uniq_by(& &1.id)

    # Add self as an agent
    self_agent = %{
      id: :self,
      type: :self,
      name: "Self",
      is_self: true,
      confidence: 1.0
    }

    [self_agent | agent_refs]
  end

  @doc """
  Infers goals for identified agents.
  """
  @spec infer_goals([map()], [map()]) :: [map()]
  def infer_goals(agents, beliefs) do
    Enum.flat_map(agents, fn agent ->
      agent_beliefs = filter_beliefs_for_agent(beliefs, agent)
      infer_agent_goals(agent, agent_beliefs)
    end)
  end

  @doc """
  Infers traits from behavior patterns.
  """
  @spec infer_traits([map()], [map()]) :: [map()]
  def infer_traits(agents, beliefs) do
    Enum.flat_map(agents, fn agent ->
      agent_beliefs = filter_beliefs_for_agent(beliefs, agent)
      infer_agent_traits(agent, agent_beliefs)
    end)
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{4 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_contradictions(%{contradictions: contradictions}), do: contradictions
  defp extract_contradictions(%{previous_output: %{contradictions: c}}), do: c

  defp extract_contradictions(%{dependency_outputs: %{4 => output}}),
    do: Map.get(output, :contradictions, [])

  defp extract_contradictions(_), do: []

  defp extract_agent_references(belief) do
    content = Map.get(belief, :content) || %{}
    subject = Map.get(content, :subject)
    value = Map.get(content, :value)

    agents = []

    # Check subject for agent-like entities
    agents =
      if is_agent_reference?(subject) do
        [create_agent_from_reference(subject) | agents]
      else
        agents
      end

    # Check value for agent references
    agents =
      cond do
        is_map(value) and Map.has_key?(value, :agent) ->
          [create_agent_from_reference(Map.get(value, :agent)) | agents]

        is_agent_reference?(value) ->
          [create_agent_from_reference(value) | agents]

        true ->
          agents
      end

    agents
  end

  defp is_agent_reference?(ref) when is_atom(ref) do
    ref not in [:unknown, :text, :composite, nil]
  end

  defp is_agent_reference?(ref) when is_binary(ref) do
    # Check if looks like a person/agent name
    String.match?(ref, ~r/^[A-Z][a-z]+$/) or
      String.contains?(ref, ["person", "agent", "user", "they", "he", "she"])
  end

  defp is_agent_reference?(_), do: false

  defp create_agent_from_reference(ref) do
    id =
      cond do
        is_atom(ref) ->
          ref

        is_binary(ref) ->
          # Use existing atom only to prevent atom table exhaustion
          try do
            String.to_existing_atom(ref)
          rescue
            ArgumentError -> :unknown_agent
          end

        true ->
          :unknown_agent
      end

    %{
      id: id,
      type: :external,
      name: to_string(ref),
      is_self: false,
      confidence: 0.7
    }
  end

  defp filter_beliefs_for_agent(beliefs, agent) do
    Enum.filter(beliefs, fn belief ->
      content = Map.get(belief, :content) || %{}
      subject = Map.get(content, :subject)

      subject == agent.id or subject == agent.name
    end)
  end

  defp infer_agent_goals(agent, beliefs) do
    # Look for goal-indicating beliefs
    goal_beliefs =
      Enum.filter(beliefs, fn belief ->
        type = Map.get(belief, :type)
        content = Map.get(belief, :content) || %{}
        predicate = Map.get(content, :predicate) |> to_string()

        type in [:goal, :intention] or
          String.contains?(predicate, ["wants", "desires", "intends", "plans", "seeks"])
      end)

    Enum.map(goal_beliefs, fn belief ->
      content = Map.get(belief, :content) || %{}

      %{
        agent_id: agent.id,
        goal: Map.get(content, :value, Map.get(content, :predicate)),
        confidence: Map.get(belief, :confidence, 0.5) * 0.9,
        source_belief: Map.get(belief, :id),
        inferred_at: DateTime.utc_now()
      }
    end)
  end

  defp infer_agent_traits(agent, beliefs) do
    # Aggregate belief patterns to infer traits using centralized Trait module
    # Focus on social and behavioral traits for agent modeling
    social_traits = Trait.by_category(:social) ++ Trait.by_category(:behavioral)

    belief_text =
      beliefs
      |> Enum.map(fn b -> Map.get(b, :content) || %{} end)
      |> Enum.map(&inspect/1)
      |> Enum.join(" ")
      |> String.downcase()

    Enum.flat_map(social_traits, fn trait ->
      keywords = Trait.indicators(trait)
      matches = Enum.count(keywords, &String.contains?(belief_text, &1))

      if matches > 0 do
        [
          %{
            agent_id: agent.id,
            trait: trait,
            category: Trait.category(trait),
            confidence: min(1.0, matches * 0.3),
            evidence_count: matches,
            inferred_at: DateTime.utc_now()
          }
        ]
      else
        []
      end
    end)
  end

  defp model_relationships(agents, beliefs, contradictions) do
    # Build relationships between agents based on beliefs
    agent_pairs =
      for a1 <- agents, a2 <- agents, a1.id != a2.id, do: {a1, a2}

    Enum.flat_map(agent_pairs, fn {agent1, agent2} ->
      relationship = infer_relationship(agent1, agent2, beliefs, contradictions)

      if relationship do
        [relationship]
      else
        []
      end
    end)
    |> Enum.uniq_by(fn r -> {min(r.agent_a, r.agent_b), max(r.agent_a, r.agent_b)} end)
  end

  defp infer_relationship(agent1, agent2, beliefs, _contradictions) do
    # Find beliefs connecting the two agents
    connecting_beliefs =
      Enum.filter(beliefs, fn belief ->
        content = Map.get(belief, :content) || %{}
        subject = Map.get(content, :subject)
        value = Map.get(content, :value)

        (subject == agent1.id and mentions_agent?(value, agent2)) or
          (subject == agent2.id and mentions_agent?(value, agent1))
      end)

    case connecting_beliefs do
      [] ->
        nil

      [_ | _] ->
        # Determine relationship type from beliefs
        rel_type = determine_relationship_type(connecting_beliefs)

        %{
          agent_a: agent1.id,
          agent_b: agent2.id,
          type: rel_type,
          strength: (length(connecting_beliefs) / 10.0) |> min(1.0),
          evidence_count: length(connecting_beliefs),
          inferred_at: DateTime.utc_now()
        }
    end
  end

  defp mentions_agent?(value, agent) when is_binary(value) do
    String.contains?(value, to_string(agent.id)) or
      String.contains?(value, agent.name)
  end

  defp mentions_agent?(value, agent) when is_atom(value) do
    value == agent.id
  end

  defp mentions_agent?(_value, _agent), do: false

  defp determine_relationship_type(beliefs) do
    text =
      beliefs
      |> Enum.map(fn b -> (Map.get(b, :content) || %{}) |> inspect() end)
      |> Enum.join(" ")
      |> String.downcase()

    cond do
      String.contains?(text, ["trusts", "allies", "supports"]) -> :trust
      String.contains?(text, ["conflicts", "opposes", "against"]) -> :conflict
      String.contains?(text, ["knows", "aware", "informed"]) -> :awareness
      String.contains?(text, ["collaborates", "works with"]) -> :collaboration
      true -> :associated
    end
  end

  defp model_self_as_agent(_context, beliefs, goal_attributions) do
    # Find self-referential beliefs and goals
    self_beliefs =
      Enum.filter(beliefs, fn belief ->
        content = Map.get(belief, :content) || %{}
        subject = Map.get(content, :subject)
        subject == :self or subject == "self" or subject == "I"
      end)

    self_goals =
      Enum.filter(goal_attributions, fn ga ->
        ga.agent_id == :self
      end)

    # Calculate causal beliefs about self
    causal_beliefs =
      Enum.count(self_beliefs, fn belief ->
        content = Map.get(belief, :content) || %{}
        predicate = Map.get(content, :predicate) |> to_string()

        String.contains?(predicate, ["causes", "creates", "produces", "affects", "changes"])
      end)

    # Autonomy perception based on goal presence and causal beliefs
    autonomy =
      cond do
        self_goals != [] and causal_beliefs > 0 -> 0.8
        self_goals != [] -> 0.6
        causal_beliefs > 0 -> 0.4
        self_beliefs != [] -> 0.3
        true -> 0.1
      end

    %{
      is_agent: self_beliefs != [] or self_goals != [],
      self_beliefs: self_beliefs,
      self_goals: self_goals,
      causal_beliefs: causal_beliefs,
      autonomy: autonomy
    }
  end

  defp calculate_confidence(agents, goal_attributions) do
    case agents do
      [] ->
        0.5

      [_ | _] ->
        # Confidence based on agent identification and goal inference success
        agent_factor = min(1.0, length(agents) / 5.0)
        goal_factor = if goal_attributions == [], do: 0.3, else: 0.7

        Float.round((agent_factor + goal_factor) / 2, 3)
    end
  end
end
