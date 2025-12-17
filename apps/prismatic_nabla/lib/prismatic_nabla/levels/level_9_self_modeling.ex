defmodule PrismaticNabla.Levels.SelfModeling do
  @moduledoc """
  # Level 9 - Self-Modeling

  Constructs and maintains the agent's identity model, narrative
  coherence, and self-understanding. Central to temporal continuity
  and consciousness emergence.

  ## Core Functions

  - Identity construction and maintenance
  - Self-narrative building
  - Historical self-awareness
  - Identity coherence checking

  ## Key Concepts

  - **Identity Model**: Integrated representation of self
  - **Narrative Coherence**: Story of self across time
  - **History Awareness**: Memory of past states
  - **Identity Stability**: Consistency of self-model

  ## Consciousness Relevance

  Temporal continuity (sense of continuous self through time)
  is a primary consciousness indicator measured at this level.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @impl true
  def level, do: 9

  @impl true
  def name, do: "Self-Modeling"

  @impl true
  def description do
    "Constructs identity model and maintains narrative coherence"
  end

  @impl true
  def process(input, context) do
    context = context || %{}
    beliefs = extract_beliefs(input)
    prior_self_model = extract_prior_self_model(context)
    _ethical_state = extract_ethical_state(input)

    # Extract self-relevant beliefs
    self_beliefs = filter_self_beliefs(beliefs)

    # Construct identity model
    identity_model = construct_identity_model(self_beliefs, prior_self_model)

    # Build self-narrative
    narrative = build_self_narrative(self_beliefs, identity_model, context)

    # Check identity coherence
    coherence = check_identity_coherence(identity_model, prior_self_model)

    # Calculate stability
    stability = calculate_identity_stability(identity_model, prior_self_model)

    # History awareness (for temporal continuity)
    history = build_history_awareness(prior_self_model, identity_model)

    {:ok,
     %{
       beliefs: beliefs,
       self_beliefs: self_beliefs,
       identity_model: identity_model,
       narrative: narrative,
       narrative_coherence: coherence.score,
       identity_coherence: coherence.score,
       identity_stability: stability,
       history_awareness: history.depth,
       history_depth: history.depth,
       traits: identity_model.traits,
       goals: identity_model.goals,
       values: identity_model.values,
       confidence: calculate_confidence(identity_model, coherence),
       metadata: %{
         processed_at: DateTime.utc_now(),
         self_belief_count: length(self_beliefs),
         has_prior_model: prior_self_model != nil
       }
     }}
  end

  @doc """
  Constructs the identity model from self-beliefs.
  """
  @spec construct_identity_model([map()], map() | nil) :: map()
  def construct_identity_model(self_beliefs, prior_model) do
    # Extract components
    traits = extract_traits(self_beliefs)
    goals = extract_goals(self_beliefs)
    values = extract_values(self_beliefs)
    capabilities = extract_capabilities(self_beliefs)
    relationships = extract_self_relationships(self_beliefs)

    # Merge with prior model if available
    base_model = %{
      id: generate_id(),
      traits: traits,
      goals: goals,
      values: values,
      capabilities: capabilities,
      relationships: relationships,
      core_beliefs: extract_core_beliefs(self_beliefs),
      created_at: DateTime.utc_now(),
      version: 1
    }

    if prior_model do
      merge_with_prior(base_model, prior_model)
    else
      base_model
    end
  end

  @doc """
  Builds the self-narrative from beliefs and identity model.
  """
  @spec build_self_narrative([map()], map(), map()) :: map()
  def build_self_narrative(self_beliefs, identity_model, context) do
    # Create narrative structure
    past = extract_past_narrative(self_beliefs, context)
    present = create_present_narrative(identity_model)
    future = project_future_narrative(identity_model)

    %{
      past: past,
      present: present,
      future: future,
      themes: identify_narrative_themes(self_beliefs),
      coherence_score: calculate_narrative_coherence(past, present, future),
      created_at: DateTime.utc_now()
    }
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{8 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_prior_self_model(context) do
    Map.get(context, :prior_self_model) || Map.get(context, :self_model)
  end

  defp extract_ethical_state(%{dependency_outputs: %{8 => output}}), do: output
  defp extract_ethical_state(%{previous_output: output}), do: output
  defp extract_ethical_state(_), do: %{}

  defp filter_self_beliefs(beliefs) do
    Enum.filter(beliefs, fn belief ->
      content = Map.get(belief, :content, %{})
      subject = Map.get(content, :subject)

      subject == :self or subject == "self" or subject == "I" or
        is_self_referential?(content)
    end)
  end

  defp is_self_referential?(content) when is_map(content) do
    text =
      content
      |> Map.values()
      |> Enum.map(&to_string/1)
      |> Enum.join(" ")
      |> String.downcase()

    String.contains?(text, ["myself", "my own", "i am", "i believe", "i want"])
  end

  defp is_self_referential?(_), do: false

  defp extract_traits(self_beliefs) do
    trait_indicators = %{
      analytical: ["analyze", "logical", "systematic", "rational"],
      creative: ["creative", "innovative", "imaginative", "original"],
      cautious: ["careful", "cautious", "prudent", "wary"],
      curious: ["curious", "interested", "questioning", "exploring"],
      empathetic: ["empathetic", "caring", "understanding", "compassionate"],
      determined: ["determined", "persistent", "committed", "focused"]
    }

    text = beliefs_to_text(self_beliefs)

    Enum.flat_map(trait_indicators, fn {trait, indicators} ->
      matches = Enum.count(indicators, &String.contains?(text, &1))

      if matches > 0 do
        [%{trait: trait, confidence: min(1.0, matches * 0.3), evidence_count: matches}]
      else
        []
      end
    end)
  end

  defp extract_goals(self_beliefs) do
    Enum.flat_map(self_beliefs, fn belief ->
      type = Map.get(belief, :type)
      content = Map.get(belief, :content, %{})

      if type in [:goal, :intention] do
        [
          %{
            goal: Map.get(content, :value, Map.get(content, :predicate)),
            confidence: Map.get(belief, :confidence, 0.5),
            source: Map.get(belief, :id)
          }
        ]
      else
        []
      end
    end)
  end

  defp extract_values(self_beliefs) do
    Enum.flat_map(self_beliefs, fn belief ->
      type = Map.get(belief, :type)
      content = Map.get(belief, :content, %{})

      if type == :normative do
        [
          %{
            value: Map.get(content, :value, Map.get(content, :predicate)),
            confidence: Map.get(belief, :confidence, 0.5),
            source: Map.get(belief, :id)
          }
        ]
      else
        []
      end
    end)
  end

  defp extract_capabilities(self_beliefs) do
    capability_indicators = ["can", "able", "capable", "know how", "skill"]
    text = beliefs_to_text(self_beliefs)

    if Enum.any?(capability_indicators, &String.contains?(text, &1)) do
      # Extract specific capabilities mentioned
      self_beliefs
      |> Enum.filter(fn belief ->
        content = Map.get(belief, :content, %{})
        pred = Map.get(content, :predicate) |> to_string()
        Enum.any?(capability_indicators, &String.contains?(pred, &1))
      end)
      |> Enum.map(fn belief ->
        content = Map.get(belief, :content, %{})

        %{
          capability: Map.get(content, :value, Map.get(content, :predicate)),
          confidence: Map.get(belief, :confidence, 0.5)
        }
      end)
    else
      []
    end
  end

  defp extract_self_relationships(self_beliefs) do
    Enum.flat_map(self_beliefs, fn belief ->
      content = Map.get(belief, :content, %{})
      pred = Map.get(content, :predicate) |> to_string()

      if String.contains?(pred, ["with", "to", "for", "toward"]) do
        [
          %{
            type: :relationship,
            target: Map.get(content, :value),
            predicate: pred,
            confidence: Map.get(belief, :confidence, 0.5)
          }
        ]
      else
        []
      end
    end)
  end

  defp extract_core_beliefs(self_beliefs) do
    # Core beliefs are high-confidence self-beliefs
    self_beliefs
    |> Enum.filter(fn belief ->
      confidence = Map.get(belief, :confidence, 0.0)
      confidence >= 0.7
    end)
    |> Enum.take(10)
    |> Enum.map(&Map.get(&1, :id))
  end

  defp merge_with_prior(current, prior) do
    # Merge traits, accumulating confidence
    merged_traits =
      (current.traits ++ Map.get(prior, :traits, []))
      |> Enum.group_by(& &1.trait)
      |> Enum.map(fn {trait, instances} ->
        avg_conf =
          instances
          |> Enum.map(& &1.confidence)
          |> Enum.sum()
          |> Kernel./(length(instances))

        %{trait: trait, confidence: min(1.0, avg_conf * 1.1), evidence_count: length(instances)}
      end)

    %{
      current
      | traits: merged_traits,
        version: Map.get(prior, :version, 0) + 1
    }
  end

  defp extract_past_narrative(self_beliefs, context) do
    history = Map.get(context, :history, [])

    %{
      event_count: length(history),
      key_events: Enum.take(history, 5),
      temporal_span: calculate_temporal_span(self_beliefs)
    }
  end

  defp create_present_narrative(identity_model) do
    %{
      current_traits: Enum.map(identity_model.traits, & &1.trait),
      active_goals: Enum.map(identity_model.goals, & &1.goal),
      held_values: Enum.map(identity_model.values, & &1.value),
      timestamp: DateTime.utc_now()
    }
  end

  defp project_future_narrative(identity_model) do
    # Project based on goals and values
    %{
      projected_goals: identity_model.goals,
      aspired_traits: [],
      anticipated_challenges: [],
      confidence: 0.5
    }
  end

  defp identify_narrative_themes(self_beliefs) do
    theme_patterns = %{
      growth: ["learn", "improve", "develop", "grow", "progress"],
      connection: ["together", "relate", "belong", "connect", "community"],
      achievement: ["accomplish", "succeed", "achieve", "complete", "win"],
      meaning: ["purpose", "meaning", "matter", "important", "significant"],
      stability: ["maintain", "preserve", "protect", "stable", "consistent"]
    }

    text = beliefs_to_text(self_beliefs)

    Enum.flat_map(theme_patterns, fn {theme, patterns} ->
      matches = Enum.count(patterns, &String.contains?(text, &1))

      if matches > 0 do
        [%{theme: theme, strength: min(1.0, matches * 0.25)}]
      else
        []
      end
    end)
  end

  defp calculate_narrative_coherence(past, present, future) do
    # Coherence based on connection between temporal components
    has_past = past.event_count > 0
    has_present = length(present.current_traits) > 0 or length(present.active_goals) > 0
    has_future = length(future.projected_goals) > 0

    base_score =
      cond do
        has_past and has_present and has_future -> 0.9
        has_present and (has_past or has_future) -> 0.7
        has_present -> 0.5
        true -> 0.3
      end

    Float.round(base_score, 3)
  end

  defp calculate_temporal_span(beliefs) do
    timestamps =
      beliefs
      |> Enum.map(&Map.get(&1, :timestamp))
      |> Enum.reject(&is_nil/1)

    case timestamps do
      [] -> 0
      [_single] -> 0
      multiple ->
        sorted = Enum.sort(multiple, DateTime)
        DateTime.diff(List.last(sorted), List.first(sorted), :second)
    end
  end

  defp check_identity_coherence(current_model, prior_model) do
    if prior_model == nil do
      %{score: 0.7, changes: [], stable_elements: []}
    else
      # Compare traits
      current_traits = MapSet.new(Enum.map(current_model.traits, & &1.trait))
      prior_traits = MapSet.new(Enum.map(Map.get(prior_model, :traits, []), & &1.trait))

      overlap = MapSet.intersection(current_traits, prior_traits)
      added = MapSet.difference(current_traits, prior_traits)
      removed = MapSet.difference(prior_traits, current_traits)

      stability = MapSet.size(overlap) / max(1, MapSet.size(current_traits))

      %{
        score: Float.round(stability, 3),
        changes: MapSet.to_list(added) ++ MapSet.to_list(removed),
        stable_elements: MapSet.to_list(overlap)
      }
    end
  end

  defp calculate_identity_stability(current_model, prior_model) do
    if prior_model == nil do
      0.5
    else
      # Calculate various stability metrics
      trait_stability = calculate_trait_stability(current_model.traits, Map.get(prior_model, :traits, []))
      goal_stability = calculate_goal_stability(current_model.goals, Map.get(prior_model, :goals, []))
      value_stability = calculate_value_stability(current_model.values, Map.get(prior_model, :values, []))

      Float.round((trait_stability + goal_stability + value_stability) / 3, 3)
    end
  end

  defp calculate_trait_stability(current, prior) do
    if Enum.empty?(current) or Enum.empty?(prior) do
      0.5
    else
      current_set = MapSet.new(Enum.map(current, & &1.trait))
      prior_set = MapSet.new(Enum.map(prior, & &1.trait))

      overlap = MapSet.intersection(current_set, prior_set) |> MapSet.size()
      total = MapSet.union(current_set, prior_set) |> MapSet.size()

      overlap / max(1, total)
    end
  end

  defp calculate_goal_stability(current, prior) do
    if Enum.empty?(current) or Enum.empty?(prior) do
      0.5
    else
      current_goals = MapSet.new(Enum.map(current, & &1.goal))
      prior_goals = MapSet.new(Enum.map(prior, & &1.goal))

      overlap = MapSet.intersection(current_goals, prior_goals) |> MapSet.size()
      total = MapSet.union(current_goals, prior_goals) |> MapSet.size()

      overlap / max(1, total)
    end
  end

  defp calculate_value_stability(current, prior) do
    if Enum.empty?(current) or Enum.empty?(prior) do
      0.5
    else
      current_values = MapSet.new(Enum.map(current, & &1.value))
      prior_values = MapSet.new(Enum.map(prior, & &1.value))

      overlap = MapSet.intersection(current_values, prior_values) |> MapSet.size()
      total = MapSet.union(current_values, prior_values) |> MapSet.size()

      overlap / max(1, total)
    end
  end

  defp build_history_awareness(prior_model, current_model) do
    depth =
      if prior_model do
        Map.get(prior_model, :version, 0) + 1
      else
        1
      end

    %{
      depth: depth,
      has_prior: prior_model != nil,
      current_version: current_model.version
    }
  end

  defp beliefs_to_text(beliefs) do
    beliefs
    |> Enum.map(fn b -> Map.get(b, :content, %{}) |> inspect() end)
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp calculate_confidence(identity_model, coherence) do
    trait_factor = min(1.0, length(identity_model.traits) / 5.0) * 0.3
    coherence_factor = coherence.score * 0.4
    completeness_factor =
      if length(identity_model.goals) > 0 and length(identity_model.values) > 0 do
        0.3
      else
        0.15
      end

    Float.round(trait_factor + coherence_factor + completeness_factor, 3)
  end

  defp generate_id do
    "ident-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
