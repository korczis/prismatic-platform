defmodule PrismaticNabla.Levels.MetacognitiveEcho do
  @moduledoc """
  # Level 6 - Metacognitive Echo

  Implements recursive Theory of Mind with self-in-other modeling.
  "I think that they think that I think..."

  ## Core Functions

  - Recursive ToM modeling (up to depth 3-4)
  - Self-in-other perspective modeling
  - Cognitive monitoring (thinking about thinking)
  - Prediction of others' mental states about self

  ## Key Concepts

  - **Recursive ToM**: Nested mental state modeling
  - **Self-in-other**: How others might model our mental states
  - **Cognitive monitoring**: Metacognitive awareness of own processes
  - **Perspective recursion**: Multiple levels of perspective-taking

  ## Consciousness Relevance

  Meta-cognitive awareness is a primary consciousness indicator.
  This level directly contributes to self-awareness metrics.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @max_tom_depth 4

  @impl true
  def level, do: 6

  @impl true
  def name, do: "Metacognitive Echo"

  @impl true
  def description do
    "Recursive Theory of Mind and self-in-other modeling"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)
    agents = extract_agents(input)
    _social_model = extract_social_model(input)

    # Build recursive ToM models
    tom_models = build_recursive_tom(agents, beliefs, input)

    # Model how others might perceive self
    self_in_other = model_self_in_other(agents, beliefs, tom_models)

    # Implement cognitive monitoring
    monitoring_state = do_monitor_cognitive_processes(beliefs)

    # Calculate recursion metrics
    max_depth = calculate_max_tom_depth(tom_models)
    accuracy = estimate_model_accuracy(tom_models)

    {:ok,
     %{
       beliefs: beliefs,
       tom_models: tom_models,
       self_in_other_models: self_in_other,
       recursion_depth: max_depth,
       self_model_accuracy: accuracy,
       monitoring_active: monitoring_state.active,
       cognitive_load: monitoring_state.load,
       perspective_count: count_perspectives(tom_models),
       confidence: calculate_confidence(tom_models, max_depth),
       metadata: %{
         processed_at: DateTime.utc_now(),
         agent_count: length(agents),
         max_supported_depth: @max_tom_depth
       }
     }}
  end

  @doc """
  Builds recursive Theory of Mind models.
  """
  @spec build_recursive_tom([map()], [map()], map()) :: [map()]
  def build_recursive_tom(agents, beliefs, context) do
    max_depth = Map.get(context, :max_tom_depth, @max_tom_depth)
    self_agent = Enum.find(agents, &(Map.get(&1, :id) == :self)) || %{id: :self}

    # Build ToM for each agent pair
    Enum.flat_map(agents, fn agent ->
      agent_id = Map.get(agent, :id)

      if agent_id != :self and agent_id != nil do
        build_tom_for_agent(self_agent, agent, beliefs, 1, max_depth)
      else
        []
      end
    end)
  end

  @doc """
  Models how other agents might perceive self.
  """
  @spec model_self_in_other([map()], [map()], [map()]) :: [map()]
  def model_self_in_other(agents, beliefs, tom_models) do
    other_agents = Enum.filter(agents, &(Map.get(&1, :id) != :self))

    Enum.map(other_agents, fn agent ->
      agent_id = Map.get(agent, :id)
      # What does this agent likely believe about self?
      agent_tom = Enum.filter(tom_models, &(&1.modeler == agent_id))

      attributed_beliefs = infer_attributed_beliefs(agent, beliefs)
      accuracy = estimate_attribution_accuracy(agent_tom, attributed_beliefs)

      %{
        agent_id: agent_id,
        attributed_beliefs_about_self: attributed_beliefs,
        estimated_accuracy: accuracy,
        perspective_model: summarize_perspective(agent_tom),
        confidence: calculate_sio_confidence(agent_tom, attributed_beliefs)
      }
    end)
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{5 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_agents(%{agents: agents}) when is_list(agents), do: agents
  defp extract_agents(%{previous_output: %{agents: agents}}), do: agents
  defp extract_agents(%{dependency_outputs: %{5 => output}}), do: Map.get(output, :agents, [])
  defp extract_agents(_), do: [%{id: :self, type: :self, name: "Self"}]

  defp extract_social_model(%{dependency_outputs: %{5 => output}}), do: output
  defp extract_social_model(%{previous_output: output}), do: output
  defp extract_social_model(_), do: %{}

  defp build_tom_for_agent(_self_agent, _target_agent, _beliefs, depth, max_depth)
       when depth > max_depth do
    []
  end

  defp build_tom_for_agent(self_agent, target_agent, beliefs, depth, max_depth) do
    # Level 1: What does target believe?
    target_beliefs = infer_agent_beliefs(target_agent, beliefs)

    self_id = Map.get(self_agent, :id, :unknown)
    target_id = Map.get(target_agent, :id, :unknown)

    # Create ToM model at this depth
    tom_model = %{
      id: generate_id(),
      modeler: self_id,
      target: target_id,
      depth: depth,
      inferred_beliefs: target_beliefs,
      confidence: calculate_tom_confidence(target_beliefs, depth),
      created_at: DateTime.utc_now()
    }

    # Recurse: What does target believe about what I believe?
    recursive_models =
      if depth < max_depth and not Enum.empty?(target_beliefs) do
        # Swap perspective
        build_tom_for_agent(target_agent, self_agent, target_beliefs, depth + 1, max_depth)
      else
        []
      end

    [tom_model | recursive_models]
  end

  defp infer_agent_beliefs(agent, beliefs) do
    agent_id = Map.get(agent, :id)
    # Filter and transform beliefs likely held by this agent
    relevant =
      Enum.filter(beliefs, fn belief ->
        content = Map.get(belief, :content, %{})
        content = if is_map(content), do: content, else: %{}
        subject = Map.get(content, :subject)

        # Include beliefs where agent is subject or involved
        subject == agent_id or mentions_in_value?(belief, agent_id)
      end)

    Enum.map(relevant, fn belief ->
      %{
        original_id: Map.get(belief, :id),
        content: Map.get(belief, :content),
        confidence: Map.get(belief, :confidence, 0.5) * 0.85,
        attributed_to: agent_id
      }
    end)
  end

  defp mentions_in_value?(belief, agent_id) do
    content = Map.get(belief, :content, %{})
    content = if is_map(content), do: content, else: %{}
    value = Map.get(content, :value)

    cond do
      is_binary(value) and agent_id != nil -> String.contains?(value, to_string(agent_id))
      is_atom(value) -> value == agent_id
      true -> false
    end
  end

  defp infer_attributed_beliefs(agent, beliefs) do
    agent_id = Map.get(agent, :id)
    # What might this agent believe about self based on available information?
    self_visible_beliefs =
      Enum.filter(beliefs, fn belief ->
        content = Map.get(belief, :content, %{})
        content = if is_map(content), do: content, else: %{}
        subject = Map.get(content, :subject)

        subject == :self or subject == "self"
      end)

    # Agent would form beliefs based on what they can observe
    Enum.map(self_visible_beliefs, fn belief ->
      %{
        original_belief: Map.get(belief, :id),
        attributed_content: transform_to_attribution(belief, agent_id),
        confidence: Map.get(belief, :confidence, 0.5) * 0.7
      }
    end)
  end

  defp transform_to_attribution(belief, agent_id) do
    content = Map.get(belief, :content, %{})
    content = if is_map(content), do: content, else: %{}

    %{
      observer: agent_id,
      observed: :self,
      believes: content
    }
  end

  defp estimate_attribution_accuracy(tom_models, attributed_beliefs) do
    case {tom_models, attributed_beliefs} do
      {[], _} ->
        0.5

      {_, []} ->
        0.5

      {[_ | _], [_ | _]} ->
        # Compare ToM predictions with attributed beliefs
        tom_count = length(tom_models)
        attr_count = length(attributed_beliefs)

        overlap = min(tom_count, attr_count)
        total = max(tom_count, attr_count)

        overlap / total
    end
  end

  defp summarize_perspective(tom_models) do
    case tom_models do
      [] ->
        %{summary: "No perspective data", confidence: 0.0}

      [_ | _] ->
        depths = Enum.map(tom_models, & &1.depth)
        avg_confidence = Enum.map(tom_models, & &1.confidence) |> average()

        %{
          max_depth: Enum.max(depths),
          model_count: length(tom_models),
          average_confidence: avg_confidence,
          summary:
            "#{length(tom_models)} models at depths #{Enum.min(depths)}-#{Enum.max(depths)}"
        }
    end
  end

  defp do_monitor_cognitive_processes(beliefs) do
    # Monitor the current cognitive state
    belief_count = length(beliefs)
    complexity = do_estimate_belief_complexity(beliefs)

    # Cognitive load estimation
    load =
      cond do
        belief_count > 100 and complexity > 0.7 -> :high
        belief_count > 50 or complexity > 0.5 -> :medium
        true -> :low
      end

    %{
      active: true,
      load: load,
      belief_count: belief_count,
      complexity: complexity,
      monitored_at: DateTime.utc_now()
    }
  end

  defp do_estimate_belief_complexity(beliefs) do
    case beliefs do
      [] ->
        0.0

      [_ | _] ->
        # Complexity based on meta-beliefs and interconnections
        meta_count = Enum.count(beliefs, &(Map.get(&1, :type) == :meta))
        total = length(beliefs)

        # Higher ratio of meta-beliefs = higher complexity
        min(1.0, meta_count / total * 2.0)
    end
  end

  defp calculate_max_tom_depth(tom_models) do
    case tom_models do
      [] ->
        0

      [_ | _] ->
        tom_models
        |> Enum.map(& &1.depth)
        |> Enum.max()
    end
  end

  defp estimate_model_accuracy(tom_models) do
    case tom_models do
      [] ->
        0.0

      [_ | _] ->
        tom_models
        |> Enum.map(& &1.confidence)
        |> average()
    end
  end

  defp count_perspectives(tom_models) do
    tom_models
    |> Enum.map(fn m -> {m.modeler, m.target} end)
    |> Enum.uniq()
    |> length()
  end

  defp calculate_tom_confidence(inferred_beliefs, depth) do
    # Confidence decreases with depth
    base_confidence =
      case inferred_beliefs do
        [] ->
          0.3

        [_ | _] ->
          avg = Enum.map(inferred_beliefs, & &1.confidence) |> average()
          avg
      end

    # Decay factor per depth level
    depth_decay = :math.pow(0.85, depth - 1)

    Float.round(base_confidence * depth_decay, 3)
  end

  defp calculate_sio_confidence(tom_models, attributed_beliefs) do
    tom_factor =
      case tom_models do
        [] -> 0.3
        [_ | _] -> 0.6
      end

    attr_factor =
      case attributed_beliefs do
        [] -> 0.3
        [_ | _] -> 0.7
      end

    Float.round((tom_factor + attr_factor) / 2, 3)
  end

  defp calculate_confidence(tom_models, max_depth) do
    case tom_models do
      [] ->
        0.5

      [_ | _] ->
        depth_factor = min(1.0, max_depth / @max_tom_depth)
        model_factor = min(1.0, length(tom_models) / 10.0)
        avg_model_confidence = Enum.map(tom_models, & &1.confidence) |> average()

        Float.round((depth_factor + model_factor + avg_model_confidence) / 3, 3)
    end
  end

  defp average([]), do: 0.0

  defp average(list) do
    Enum.sum(list) / length(list)
  end

  defp generate_id do
    "tom-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
