defmodule IR.BeliefNetwork do
  @moduledoc """
  Belief Network structure for the Epistemický Operační Systém - Phase 3.B cognitive primitive.

  A Belief Network is a factor graph that composes multiple IR.Hypothesis pieces into a
  coherent probabilistic model with sum-product message passing inference. This extends
  the simple Bayesian aggregation of Hypothesis to handle complex dependencies and
  structured reasoning over networked beliefs.

  ## Key Features

  - **Factor Graph Structure** with nodes (variables) and factors (constraints/relationships)
  - **Sum-Product Message Passing** for exact inference in tree-like structures
  - **Belief Propagation** algorithm for approximate inference in loopy graphs
  - **Evidence Integration** with automatic posterior belief updates
  - **Consensus Tracking** across competing hypotheses and dependencies
  - **Telemetry Integration** for cognitive operation monitoring

  ## Architecture

  The belief network combines:
  - Variable Nodes: Abstract hypotheses or unknown quantities
  - Factor Nodes: Constraints, prior distributions, evidence likelihoods
  - Edges: Message passing channels with caching
  - Inference Engine: Sum-product or loopy belief propagation

  ## Usage Example

  Creating and using a belief network:

      options = [
        variables: [
          %{id: "v1", name: "target_is_suspect", cardinality: 2},
          %{id: "v2", name: "evidence_strength", cardinality: 2}
        ],
        factors: [
          %{id: "f1", variables: ["v1", "v2"], potentials: [[0.9, 0.1], [0.3, 0.7]]}
        ]
      ]
      {:ok, network} = IR.BeliefNetwork.new(options)
      {:ok, network} = IR.BeliefNetwork.set_evidence(network, %{"v1" => 0.8})
      {:ok, inferred} = IR.BeliefNetwork.infer(network)
      {:ok, belief} = IR.BeliefNetwork.marginal_belief(inferred, "v1")
  """

  use Ecto.Schema

  import Ecto.Changeset

  require Logger

  # === Type Definitions ===

  @typedoc """
  Unique identifier for a variable node in the network.
  """
  @type variable_id :: binary()

  @typedoc """
  Unique identifier for a factor node in the network.
  """
  @type factor_id :: binary()

  @typedoc """
  Belief distribution as a map of value -> probability.
  For continuous variables, this is a parameterized distribution.
  """
  @type belief :: map()

  @typedoc """
  Inference algorithm type.
  - :sum_product - loopy BP with sum-product messages (exact on trees, approximate on loopy graphs)
  - :loopy_bp - iterative loopy belief propagation (same engine, explicit approximate label)
  - :junction_tree - junction tree algorithm (not yet implemented)

  Note: :sum_product and :loopy_bp currently share the same implementation.
  Full tree-detection and exact inference optimization are deferred to Phase 3.C.
  """
  @type inference_algorithm :: :sum_product | :loopy_bp | :junction_tree

  @typedoc """
  Message direction in the network.
  """
  @type message_direction :: :variable_to_factor | :factor_to_variable

  @typedoc """
  Network status tracking.
  """
  @type network_status :: :initialized | :evidence_set | :inference_running | :converged | :diverged

  # === Schema Definition ===

  @primary_key {:id, :binary_id, autogenerate: true}

  embedded_schema do
    # Structural definition
    field(:name, :string)
    field(:variable_ids, {:array, :binary_id}, default: [])
    field(:factor_ids, {:array, :binary_id}, default: [])

    # Edge adjacency for the factor graph
    # var_id -> [factor_ids that reference it]
    field(:variable_adjacency, :map, default: %{})
    # factor_id -> [var_ids it references]
    field(:factor_adjacency, :map, default: %{})
    # factor_id -> nested list of potentials (indexed by variable states)
    field(:factor_potentials, :map, default: %{})

    # Current beliefs (variable → belief distribution)
    field(:beliefs, :map, default: %{})

    # Evidence clamping
    field(:evidence, :map, default: %{})

    # Message cache for convergence optimization
    # {direction, sender_id, receiver_id} -> message_vector
    field(:message_cache, :map, default: %{})

    # Inference parameters
    field(:inference_algorithm, Ecto.Enum,
      values: [:sum_product, :loopy_bp, :junction_tree],
      default: :loopy_bp
    )

    field(:max_iterations, :integer, default: 50)
    field(:convergence_threshold, :float, default: 1.0e-6)

    # Inference state tracking
    field(:status, Ecto.Enum,
      values: [:initialized, :evidence_set, :inference_running, :converged, :diverged],
      default: :initialized
    )

    field(:iteration_count, :integer, default: 0)
    field(:last_max_delta, :float)

    # Related hypotheses for consensus tracking
    field(:hypothesis_ids, {:array, :binary_id}, default: [])
    field(:consensus_map, :map, default: %{})

    # Metadata
    field(:context, :map, default: %{})
    field(:timestamp, :utc_datetime)
    field(:metadata, :map, default: %{})
  end

  # === Core Public API ===

  @doc """
  Creates a new belief network from variable and factor definitions.

  ## Parameters

  - `variables` - list of variable specifications
  - `factors` - list of factor specifications
  - `opts` - keyword options (evidence, context, algorithm, etc.)

  Returns `{:ok, network}` on success or `{:error, reason}` on failure.
  """
  @spec new(keyword()) :: {:ok, %__MODULE__{}} | {:error, atom() | Ecto.Changeset.t()}
  def new(opts) when is_list(opts) do
    variables = Keyword.get(opts, :variables, [])
    factors = Keyword.get(opts, :factors, [])
    name = Keyword.get(opts, :name, "network_#{:erlang.system_time(:microsecond)}")
    evidence = Keyword.get(opts, :evidence, %{})
    context = Keyword.get(opts, :context, %{})
    algorithm = Keyword.get(opts, :inference_algorithm, :loopy_bp)
    max_iterations = Keyword.get(opts, :max_iterations, 50)
    convergence_threshold = Keyword.get(opts, :convergence_threshold, 1.0e-6)

    cond do
      Enum.empty?(variables) ->
        {:error, :no_variables_provided}

      not is_list(factors) ->
        {:error, :invalid_factors_specification}

      true ->
        build_network(name, variables, factors, evidence, context, algorithm, max_iterations, convergence_threshold)
    end
  end

  @doc """
  Sets evidence (observations) in the network, clamping variable beliefs.

  Updates the network with observed values and resets inference state.
  """
  @spec set_evidence(%__MODULE__{}, map()) ::
          {:ok, %__MODULE__{}} | {:error, atom()}
  def set_evidence(%__MODULE__{} = network, evidence) when is_map(evidence) do
    # Validate that all evidence keys are known variables
    unknown_vars =
      evidence
      |> Map.keys()
      |> Enum.reject(&Enum.member?(network.variable_ids, &1))

    if Enum.any?(unknown_vars) do
      {:error, {:unknown_variables, unknown_vars}}
    else
      updated = %{
        network
        | evidence: Map.merge(network.evidence, evidence),
          status: :evidence_set,
          message_cache: %{},
          iteration_count: 0
      }

      emit_evidence_set(updated)
      {:ok, updated}
    end
  end

  @doc """
  Runs the inference algorithm (sum-product or loopy belief propagation).

  Returns the network with updated beliefs after convergence or max iterations.
  """
  @spec infer(%__MODULE__{}) :: {:ok, %__MODULE__{}} | {:error, atom()}
  def infer(%__MODULE__{} = network) do
    if network.status == :initialized and Enum.empty?(network.evidence) do
      Logger.warning("Inferring without evidence; network beliefs unchanged")
    end

    case network.inference_algorithm do
      :sum_product ->
        sum_product_inference(network)

      :loopy_bp ->
        loopy_belief_propagation(network)

      _ ->
        {:error, :unsupported_algorithm}
    end
  end

  @doc """
  Queries the marginal belief (posterior) distribution for a variable.

  Returns the probability distribution over the variable's domain.
  """
  @spec marginal_belief(%__MODULE__{}, variable_id()) ::
          {:ok, belief()} | {:error, atom()}
  def marginal_belief(%__MODULE__{beliefs: beliefs}, var_id) do
    case Map.fetch(beliefs, var_id) do
      {:ok, belief} -> {:ok, belief}
      :error -> {:error, :variable_not_found}
    end
  end

  @doc """
  Computes the maximum a posteriori (MAP) estimate for a variable.

  Returns the most likely value and its probability.
  """
  @spec map_estimate(%__MODULE__{}, variable_id()) ::
          {:ok, {any(), float()}} | {:error, atom()}
  def map_estimate(%__MODULE__{} = network, var_id) do
    with {:ok, belief} <- marginal_belief(network, var_id) do
      if Enum.empty?(belief) do
        {:error, :empty_belief}
      else
        {value, prob} = Enum.max_by(belief, fn {_k, v} -> v end)
        {:ok, {value, prob}}
      end
    end
  end

  @doc """
  Adds a hypothesis to the belief network with automatic integration.

  This bridges Phase 3.A (Hypothesis) with Phase 3.B (BeliefNetwork).
  The hypothesis becomes a constraint in the network.
  """
  @spec add_hypothesis(%__MODULE__{}, %IR.Hypothesis{}) ::
          {:ok, %__MODULE__{}} | {:error, atom()}
  def add_hypothesis(%__MODULE__{} = network, %IR.Hypothesis{} = hypothesis) do
    updated = %{
      network
      | hypothesis_ids: network.hypothesis_ids ++ [hypothesis.id],
        consensus_map:
          Map.put(
            network.consensus_map,
            hypothesis.id,
            %{confidence: hypothesis.confidence, status: hypothesis.status}
          )
    }

    emit_hypothesis_integrated(updated, hypothesis.id)
    {:ok, updated}
  end

  @doc """
  Queries network convergence status and diagnostics.

  Returns convergence info, iteration count, and residual beliefs.
  """
  @spec convergence_status(%__MODULE__{}) :: map()
  def convergence_status(%__MODULE__{} = network) do
    %{
      status: network.status,
      converged: network.status == :converged,
      iterations: network.iteration_count,
      max_delta: network.last_max_delta || 0.0,
      threshold: network.convergence_threshold,
      variables_count: Enum.count(network.variable_ids),
      factors_count: Enum.count(network.factor_ids),
      evidence_count: Enum.count(network.evidence)
    }
  end

  # === Private Inference Engines ===

  defp build_network(name, variables, factors, evidence, context, algorithm, max_iterations, convergence_threshold) do
    var_ids = Enum.map(variables, & &1.id)
    factor_ids = Enum.map(factors, & &1.id)

    var_adjacency = build_variable_adjacency(var_ids, factors)
    factor_adjacency = build_factor_adjacency(factors)
    factor_potentials = build_factor_potentials(factors)

    initial_beliefs = initialize_beliefs(variables)

    attrs = %{
      name: name,
      variable_ids: var_ids,
      factor_ids: factor_ids,
      variable_adjacency: var_adjacency,
      factor_adjacency: factor_adjacency,
      factor_potentials: factor_potentials,
      beliefs: initial_beliefs,
      evidence: evidence,
      inference_algorithm: algorithm,
      max_iterations: max_iterations,
      convergence_threshold: convergence_threshold,
      context: context,
      status: if(Enum.empty?(evidence), do: :initialized, else: :evidence_set),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case changeset(%__MODULE__{}, attrs) do
      %{valid?: true} = cs ->
        network = apply_changes(cs) |> ensure_id()
        emit_network_created(network)
        {:ok, network}

      cs ->
        {:error, cs}
    end
  end

  # Embedded schema primary keys aren't autogenerated by `apply_changes/1`.
  # Autogenerate only fires on `Repo.insert`. Since BeliefNetwork is built
  # and used in-memory without a Repo round-trip, we generate the id explicitly.
  defp ensure_id(%__MODULE__{id: nil} = network) do
    %{network | id: Ecto.UUID.generate()}
  end

  defp ensure_id(%__MODULE__{} = network), do: network

  defp build_variable_adjacency(var_ids, factors) do
    factors
    |> Enum.reduce(%{}, fn factor, acc ->
      factor_vars = Map.get(factor, :variables, [])

      Enum.reduce(factor_vars, acc, fn var_id, inner_acc ->
        existing = Map.get(inner_acc, var_id, [])
        Map.put(inner_acc, var_id, existing ++ [factor.id])
      end)
    end)
    |> then(fn adj ->
      Enum.reduce(var_ids, adj, fn var_id, acc ->
        Map.put_new(acc, var_id, [])
      end)
    end)
  end

  defp build_factor_adjacency(factors) do
    factors
    |> Enum.reduce(%{}, fn factor, acc ->
      factor_vars = Map.get(factor, :variables, [])
      Map.put(acc, factor.id, factor_vars)
    end)
  end

  defp build_factor_potentials(factors) do
    factors
    |> Enum.reduce(%{}, fn factor, acc ->
      potentials = Map.get(factor, :potentials, [])
      Map.put(acc, factor.id, potentials)
    end)
  end

  defp initialize_beliefs(variables) do
    variables
    |> Enum.reduce(%{}, fn var, acc ->
      cardinality = Map.get(var, :cardinality, 2)
      uniform_belief = 1.0 / cardinality

      belief_dist =
        Enum.reduce(0..(cardinality - 1), %{}, fn i, b ->
          Map.put(b, i, uniform_belief)
        end)

      Map.put(acc, var.id, belief_dist)
    end)
  end

  # Sum-product and loopy BP share the same message-passing engine.
  # On tree-structured graphs sum-product converges to exact marginals.
  # On loopy graphs it returns approximate marginals (same as loopy_bp label).
  # Full tree-detection deferred to Phase 3.C.
  defp sum_product_inference(network), do: loopy_belief_propagation(network)

  defp loopy_belief_propagation(%__MODULE__{} = network) do
    # Initialize with uniform messages
    network_with_messages = %{network | status: :inference_running}

    # Iteratively pass messages until convergence
    {final_network, converged} = iterate_messages(network_with_messages, 0)

    updated = %{
      final_network
      | status: if(converged, do: :converged, else: :diverged)
    }

    emit_inference_completed(updated, converged)
    {:ok, updated}
  end

  defp iterate_messages(network, iteration) when iteration >= network.max_iterations do
    {network, false}
  end

  defp iterate_messages(%__MODULE__{} = network, iteration) do
    # Variable-to-factor messages
    network1 = pass_variable_to_factor_messages(network)

    # Factor-to-variable messages (with belief update)
    {network2, max_delta} = pass_factor_to_variable_messages(network1)

    updated_network = %{
      network2
      | iteration_count: iteration + 1,
        last_max_delta: max_delta
    }

    if max_delta < network.convergence_threshold do
      {updated_network, true}
    else
      iterate_messages(updated_network, iteration + 1)
    end
  end

  defp pass_variable_to_factor_messages(network) do
    # Variable-to-factor messages: product of incoming factor messages and evidence
    network.variable_ids
    |> Enum.reduce(network, fn var_id, acc_network ->
      # Collect incoming messages from adjacent factors
      adjacent_factors = Map.get(acc_network.variable_adjacency, var_id, [])

      incoming_messages =
        adjacent_factors
        |> Enum.map(fn factor_id ->
          cache_key = {:factor_to_variable, factor_id, var_id}
          Map.get(acc_network.message_cache, cache_key, %{})
        end)

      # Evidence clamping: if variable has evidence, use delta function
      evidence_value = Map.get(acc_network.evidence, var_id)

      new_message =
        if evidence_value do
          # For binary: evidence_value = P(state=1). For higher cardinality, interpret
          # evidence as a continuous [0,1] weight mapped to state floor(v * cardinality),
          # with the remainder distributed uniformly. This keeps all states populated.
          belief_base = Map.fetch!(acc_network.beliefs, var_id)
          card = map_size(belief_base)
          # Soft assignment: weight to the "high" state = evidence_value, rest spread evenly
          high_state = min(card - 1, round(evidence_value * (card - 1)))
          remaining = (1.0 - evidence_value) / max(1, card - 1)

          Enum.reduce(0..(card - 1), %{}, fn i, acc ->
            Map.put(acc, i, if(i == high_state, do: evidence_value, else: remaining))
          end)
          |> normalize_belief()
        else
          # Product of incoming factor messages
          case incoming_messages do
            [] ->
              # No incoming messages: use uniform
              uniform_belief = Map.fetch!(acc_network.beliefs, var_id)
              uniform_belief

            msgs ->
              # Pointwise multiply all incoming messages.
              # Seed the accumulator with the first message so all keys survive.
              [first | rest] = msgs

              rest
              |> Enum.reduce(first, fn msg, acc ->
                Map.merge(acc, msg, fn _k, v1, v2 -> v1 * v2 end)
              end)
              |> normalize_belief()
          end
        end

      # Store message for each adjacent factor
      updated_network =
        Enum.reduce(adjacent_factors, acc_network, fn factor_id, net ->
          cache_key = {:variable_to_factor, var_id, factor_id}
          %{net | message_cache: Map.put(net.message_cache, cache_key, new_message)}
        end)

      updated_network
    end)
  end

  defp pass_factor_to_variable_messages(network) do
    # Compute factor→variable messages and store them in the message cache.
    # Returns {updated_network_with_cache, max_delta_across_all_variables}.
    network_with_cache =
      Enum.reduce(network.factor_ids, network, fn factor_id, acc_network ->
        adjacent_vars = Map.get(acc_network.factor_adjacency, factor_id, [])
        potentials = Map.get(acc_network.factor_potentials, factor_id, [])

        Enum.reduce(adjacent_vars, acc_network, fn target_var_id, net ->
          msg = compute_factor_to_variable_message(factor_id, target_var_id, adjacent_vars, potentials, net)
          cache_key = {:factor_to_variable, factor_id, target_var_id}
          %{net | message_cache: Map.put(net.message_cache, cache_key, msg)}
        end)
      end)

    {updated_network, deltas} = update_beliefs_from_messages(network_with_cache)

    max_delta = if Enum.empty?(deltas), do: 0.0, else: Enum.max(deltas)
    {updated_network, max_delta}
  end

  # Compute the sum-product message from factor_id to target_var_id.
  # For each state of target_var, sum over all joint states of the other variables:
  #   potential(joint_state) * product of variable→factor messages from other vars.
  defp compute_factor_to_variable_message(factor_id, target_var_id, adjacent_vars, potentials, network) do
    other_vars = Enum.reject(adjacent_vars, &(&1 == target_var_id))

    target_belief = Map.fetch!(network.beliefs, target_var_id)
    target_cardinality = Enum.count(target_belief)

    cond do
      Enum.empty?(potentials) ->
        # No potentials stored: broadcast uniform message
        uniform = 1.0 / target_cardinality
        Enum.reduce(0..(target_cardinality - 1), %{}, fn i, acc -> Map.put(acc, i, uniform) end)

      Enum.empty?(other_vars) ->
        # Unary factor: message IS the potential vector (prior over this variable)
        Enum.reduce(0..(target_cardinality - 1), %{}, fn i, acc ->
          Map.put(acc, i, get_potential_value(potentials, [i]))
        end)
        |> normalize_belief()

      true ->
        # Build message for each state of the target variable
        Enum.reduce(0..(target_cardinality - 1), %{}, fn target_state, msg_acc ->
          # Sum over all combinations of other variables' states
          other_cardinalities =
            Enum.map(other_vars, fn var_id ->
              belief = Map.fetch!(network.beliefs, var_id)
              Enum.count(belief)
            end)

          joint_sum =
            cartesian_states(other_cardinalities)
            |> Enum.reduce(0.0, fn other_states, sum ->
              # Joint state index: [target_state | other_states]
              joint_state = [target_state | other_states]
              potential_val = get_potential_value(potentials, joint_state)

              # Product of incoming variable→factor messages from other variables
              incoming_product =
                Enum.zip(other_vars, other_states)
                |> Enum.reduce(1.0, fn {var_id, var_state}, prod ->
                  cache_key = {:variable_to_factor, var_id, factor_id}
                  incoming_msg = Map.get(network.message_cache, cache_key, %{})
                  msg_val = Map.get(incoming_msg, var_state, 1.0)
                  prod * msg_val
                end)

              sum + potential_val * incoming_product
            end)

          Map.put(msg_acc, target_state, joint_sum)
        end)
        |> normalize_belief()
    end
  end

  # Returns all combinations of states for given cardinalities.

  # E.g. cartesian_states([2, 3]) -> [[0,0],[0,1],[0,2],[1,0],[1,1],[1,2]]
  defp cartesian_states([]), do: [[]]

  defp cartesian_states([card | rest]) do
    sub = cartesian_states(rest)
    Enum.flat_map(0..(card - 1), fn state -> Enum.map(sub, fn s -> [state | s] end) end)
  end

  # Fetch a potential value from a nested list using a list of indices.
  defp get_potential_value(potentials, [idx | rest]) do
    case Enum.at(potentials, idx) do
      nil -> 0.0
      next when is_list(next) -> get_potential_value(next, rest)
      val when is_number(val) -> val / 1.0
    end
  end

  defp get_potential_value(val, []) when is_number(val), do: val / 1.0
  defp get_potential_value(_, _), do: 0.0

  defp update_beliefs_from_messages(network) do
    # Update each variable's belief as product of all incoming factor messages
    {updated_beliefs, deltas} =
      network.variable_ids
      |> Enum.reduce({%{}, []}, fn var_id, {beliefs_acc, deltas_acc} ->
        adjacent_factors = Map.get(network.variable_adjacency, var_id, [])

        # Collect all incoming messages from factors
        incoming_messages =
          adjacent_factors
          |> Enum.map(fn factor_id ->
            cache_key = {:factor_to_variable, factor_id, var_id}
            Map.get(network.message_cache, cache_key, %{})
          end)

        # Multiply all messages together
        new_belief =
          case incoming_messages do
            [] ->
              # No messages: keep current belief
              Map.fetch!(network.beliefs, var_id)

            msgs ->
              msgs
              |> Enum.reduce(nil, fn msg, acc ->
                case acc do
                  nil -> msg
                  _ -> pointwise_multiply(acc, msg)
                end
              end)
              |> normalize_belief()
          end

        # Compute delta for convergence detection
        old_belief = Map.fetch!(network.beliefs, var_id)
        delta = compute_belief_delta(old_belief, new_belief)

        {Map.put(beliefs_acc, var_id, new_belief), [delta | deltas_acc]}
      end)

    {%{network | beliefs: updated_beliefs}, deltas}
  end

  defp pointwise_multiply(msg1, msg2) do
    msg1
    |> Map.keys()
    |> Enum.reduce(%{}, fn key, acc ->
      v1 = Map.get(msg1, key, 0.0)
      v2 = Map.get(msg2, key, 0.0)
      Map.put(acc, key, v1 * v2)
    end)
  end

  defp compute_belief_delta(old_belief, new_belief) do
    # L1 distance for convergence detection
    old_belief
    |> Map.keys()
    |> Enum.reduce(0.0, fn key, acc ->
      old_val = Map.get(old_belief, key, 0.0)
      new_val = Map.get(new_belief, key, 0.0)
      acc + abs(old_val - new_val)
    end)
    # L1 distance / 2 for [0, 1] range
    |> then(fn sum -> sum / 2.0 end)
  end

  defp normalize_belief(belief) do
    total = belief |> Map.values() |> Enum.sum()

    cond do
      total <= 0.0 ->
        # All-zero or empty: uniform fallback to avoid zero-probability propagation
        n = map_size(belief)
        if n > 0, do: Map.new(belief, fn {k, _} -> {k, 1.0 / n} end), else: %{}

      total == 1.0 ->
        belief

      true ->
        Map.new(belief, fn {k, v} -> {k, v / total} end)
    end
  end

  # === Changeset & Validation ===

  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(network, attrs) do
    network
    |> cast(attrs, [
      :name,
      :variable_ids,
      :factor_ids,
      :variable_adjacency,
      :factor_adjacency,
      :factor_potentials,
      :beliefs,
      :evidence,
      :message_cache,
      :inference_algorithm,
      :max_iterations,
      :convergence_threshold,
      :status,
      :iteration_count,
      :last_max_delta,
      :hypothesis_ids,
      :consensus_map,
      :context,
      :timestamp,
      :metadata
    ])
    |> validate_required([:name, :variable_ids])
    |> validate_number(:max_iterations, greater_than: 0)
    |> validate_number(:convergence_threshold, greater_than: 0.0)
  end

  # === Telemetry ===

  defp emit_network_created(%__MODULE__{} = network) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :belief_network, :created],
      %{
        count: 1,
        variables_count: Enum.count(network.variable_ids),
        factors_count: Enum.count(network.factor_ids)
      },
      %{algorithm: network.inference_algorithm}
    )

    Logger.debug(
      "BeliefNetwork created: id=#{network.id} vars=#{Enum.count(network.variable_ids)} factors=#{Enum.count(network.factor_ids)}"
    )

    :ok
  end

  defp emit_evidence_set(%__MODULE__{} = network) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :belief_network, :evidence_set],
      %{count: 1, evidence_count: Enum.count(network.evidence)},
      %{network_id: network.id}
    )

    :ok
  end

  defp emit_inference_completed(%__MODULE__{} = network, converged) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :belief_network, :inference_completed],
      %{iterations: network.iteration_count, max_delta: network.last_max_delta || 0.0},
      %{network_id: network.id, converged: converged, status: network.status}
    )

    Logger.debug(
      "BeliefNetwork inference completed: id=#{network.id} converged=#{converged} iterations=#{network.iteration_count}"
    )

    :ok
  end

  defp emit_hypothesis_integrated(%__MODULE__{} = network, hypothesis_id) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :belief_network, :hypothesis_integrated],
      %{count: 1},
      %{network_id: network.id, hypothesis_id: hypothesis_id}
    )

    :ok
  end
end
