defmodule Prismatic.Mycelium.Bridges.Propagatable do
  @moduledoc """
  Universal Propagatable Protocol for Cross-Paradigm Intelligence Flow.

  This protocol defines the contract for any data structure that can flow through
  the Unified Mycelial Propagation System, enabling seamless transformation and
  propagation across all 6 paradigms: Nx, EXLA, Axon, Prolog, Lean4, and Elixir.

  ## Protocol Design Philosophy

  The Propagatable protocol implements the "Intelligence as Data" paradigm where:
  - All intelligence artifacts are first-class propagatable entities
  - Cross-paradigm transformation is type-safe and reversible
  - Confidence scores flow with data for epistemic tracking
  - Provenance is maintained across all transformations

  ## Paradigm Capabilities

  | Paradigm | Strengths | Transform Target |
  |----------|-----------|------------------|
  | **Nx** | Tensor ops, GPU acceleration | Neural computation |
  | **EXLA** | JIT compilation, optimization | High-performance numerics |
  | **Axon** | Deep learning, transformers | Pattern recognition |
  | **Prolog** | Logic inference, constraints | Symbolic reasoning |
  | **Lean4** | Theorem proving, verification | Formal guarantees |
  | **Elixir** | Orchestration, coordination | System integration |

  ## Usage

  ```elixir
  # Define a propagatable structure
  defimpl Propagatable, for: MyIntelligence do
    def to_tensor(intel, opts), do: ...
    def to_axon_input(intel, opts), do: ...
    def to_prolog_terms(intel, opts), do: ...
    def to_lean4_props(intel, opts), do: ...
    def confidence(intel), do: intel.confidence
    def paradigm_hint(intel), do: :neural
    def merge(intel1, intel2, opts), do: ...
  end

  # Propagate through paradigms
  intel
  |> Propagatable.to_tensor()
  |> NxBridge.process()
  |> Propagatable.to_prolog_terms()
  |> PrologBridge.reason()
  ```

  ## Confidence Flow

  Every transformation preserves or updates confidence scores:
  - `1.0` - Formally verified (Lean4 proof)
  - `0.95+` - High confidence (strong neural + logic agreement)
  - `0.80+` - Normal confidence (single paradigm confirmation)
  - `0.50+` - Low confidence (heuristic only)
  - `<0.50` - Uncertain (requires additional evidence)

  ## Integration Points

  - `IntelligenceSubstrate` - Event routing
  - `Propagator` - Pattern propagation
  - `LivingIntelligence` - Consciousness coordination
  - `FormalLayer` - Verification
  """

  @type paradigm :: :nx | :exla | :axon | :prolog | :lean4 | :elixir
  @type confidence :: float()
  @type tensor_opts :: [backend: module(), precision: atom(), shape: tuple()]
  @type axon_opts :: [model: atom(), batch_size: pos_integer()]
  @type prolog_opts :: [knowledge_base: pid(), max_depth: pos_integer()]
  @type lean4_opts :: [theorem: String.t(), timeout: pos_integer()]
  @type merge_opts :: [strategy: :average | :max | :weighted, weights: {float(), float()}]

  @doc """
  Transform data into Nx tensor representation for numerical computation.

  ## Options

  - `:backend` - Nx backend (`:binary`, `:exla`, `:torchx`)
  - `:precision` - Floating point precision (`:f32`, `:f64`)
  - `:shape` - Target tensor shape

  ## Returns

  - `{:ok, tensor}` - Successfully transformed tensor
  - `{:error, reason}` - Transformation failed
  - `{:skip, :not_numeric}` - Data not suitable for tensor representation
  """
  @callback to_tensor(t :: term(), opts :: tensor_opts()) ::
              {:ok, term()} | {:error, term()} | {:skip, atom()}

  @doc """
  Transform data into Axon model input format for deep learning.

  ## Options

  - `:model` - Target Axon model type
  - `:batch_size` - Batch dimension size

  ## Returns

  - `{:ok, input}` - Model-ready input
  - `{:error, reason}` - Preparation failed
  """
  @callback to_axon_input(t :: term(), opts :: axon_opts()) ::
              {:ok, term()} | {:error, term()}

  @doc """
  Transform data into Prolog terms for logical reasoning.

  Generates Prolog-compatible term representation including facts,
  rules, and queries that can be processed by PrismaticLogicProlog.

  ## Options

  - `:knowledge_base` - Target knowledge base PID
  - `:max_depth` - Maximum term nesting depth

  ## Returns

  - `{:ok, terms}` - List of Prolog terms
  - `{:error, reason}` - Term generation failed
  """
  @callback to_prolog_terms(t :: term(), opts :: prolog_opts()) ::
              {:ok, [term()]} | {:error, term()}

  @doc """
  Transform data into Lean4 propositions for formal verification.

  Generates verifiable propositions that can be checked by the
  Lean4 theorem prover through PrismaticLean.

  ## Options

  - `:theorem` - Theorem name for the proposition
  - `:timeout` - Verification timeout in milliseconds

  ## Returns

  - `{:ok, props}` - Lean4 proposition structure
  - `{:error, reason}` - Proposition generation failed
  """
  @callback to_lean4_props(t :: term(), opts :: lean4_opts()) ::
              {:ok, term()} | {:error, term()}

  @doc """
  Get the confidence score for this propagatable entity.

  Returns a float between 0.0 and 1.0 indicating epistemic confidence.
  """
  @callback confidence(t :: term()) :: confidence()

  @doc """
  Get a hint about which paradigm best suits this data.

  Returns the paradigm that would likely produce the best results
  for processing this particular data structure.
  """
  @callback paradigm_hint(t :: term()) :: paradigm()

  @doc """
  Merge two propagatable entities of the same type.

  ## Options

  - `:strategy` - Merge strategy (`:average`, `:max`, `:weighted`)
  - `:weights` - Weight tuple for weighted merge `{w1, w2}`

  ## Returns

  - `{:ok, merged}` - Successfully merged entity
  - `{:error, reason}` - Merge failed
  """
  @callback merge(t1 :: term(), t2 :: term(), opts :: merge_opts()) ::
              {:ok, term()} | {:error, term()}

  @optional_callbacks [to_tensor: 2, to_axon_input: 2, to_lean4_props: 2]
end

defprotocol Prismatic.Mycelium.Bridges.Propagatable.Protocol do
  @moduledoc """
  Protocol implementation for cross-paradigm propagation.
  """

  @doc "Transform to Nx tensor"
  @spec to_tensor(t, keyword()) :: {:ok, term()} | {:error, term()} | {:skip, atom()}
  def to_tensor(data, opts \\ [])

  @doc "Transform to Axon input"
  @spec to_axon_input(t, keyword()) :: {:ok, term()} | {:error, term()}
  def to_axon_input(data, opts \\ [])

  @doc "Transform to Prolog terms"
  @spec to_prolog_terms(t, keyword()) :: {:ok, [term()]} | {:error, term()}
  def to_prolog_terms(data, opts \\ [])

  @doc "Transform to Lean4 propositions"
  @spec to_lean4_props(t, keyword()) :: {:ok, term()} | {:error, term()}
  def to_lean4_props(data, opts \\ [])

  @doc "Get confidence score"
  @spec confidence(t) :: float()
  def confidence(data)

  @doc "Get paradigm hint"
  @spec paradigm_hint(t) :: atom()
  def paradigm_hint(data)

  @doc "Merge two entities"
  @spec merge(t, t, keyword()) :: {:ok, term()} | {:error, term()}
  def merge(data1, data2, opts \\ [])
end

# Default implementation for maps (most common data structure)
defimpl Prismatic.Mycelium.Bridges.Propagatable.Protocol, for: Map do
  @moduledoc """
  Default Propagatable implementation for maps.

  Maps are the universal data interchange format in the platform,
  so this implementation provides sensible defaults for all operations.
  """

  @spec to_tensor(map(), keyword()) :: {:ok, term()} | {:error, term()} | {:skip, atom()}
  def to_tensor(data, opts) do
    if Code.ensure_loaded?(Nx) do
      try do
        # Extract numeric values from map
        numeric_values =
          data
          |> extract_numeric_values()
          |> List.flatten()

        if Enum.empty?(numeric_values) do
          {:skip, :no_numeric_data}
        else
          backend = Keyword.get(opts, :backend, :binary)
          precision = Keyword.get(opts, :precision, :f64)

          tensor_opts = [type: precision]

          tensor_opts =
            case backend do
              :exla ->
                if Code.ensure_loaded?(EXLA) do
                  Keyword.put(tensor_opts, :backend, EXLA.Backend)
                else
                  tensor_opts
                end

              :torchx ->
                if Code.ensure_loaded?(Torchx) do
                  Keyword.put(tensor_opts, :backend, Torchx.Backend)
                else
                  tensor_opts
                end

              _ ->
                tensor_opts
            end

          tensor = Nx.tensor(numeric_values, tensor_opts)
          {:ok, tensor}
        end
      rescue
        e -> {:error, {:tensor_conversion_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  @spec to_axon_input(map(), keyword()) :: {:ok, term()} | {:error, term()}
  def to_axon_input(data, opts) do
    case to_tensor(data, opts) do
      {:ok, tensor} ->
        batch_size = Keyword.get(opts, :batch_size, 1)
        # Reshape for batch processing
        shape = Nx.shape(tensor)

        batched =
          if tuple_size(shape) == 1 do
            Nx.reshape(tensor, {batch_size, elem(shape, 0)})
          else
            tensor
          end

        {:ok, %{input: batched}}

      {:skip, reason} ->
        {:error, {:not_suitable_for_axon, reason}}

      error ->
        error
    end
  end

  @spec to_prolog_terms(map(), keyword()) :: {:ok, [term()]} | {:error, term()}
  def to_prolog_terms(data, _opts) do
    terms =
      data
      |> Enum.flat_map(fn {key, value} ->
        key_atom = to_prolog_atom(key)

        case value do
          v when is_number(v) ->
            [{:compound, :has_value, [{:atom, key_atom}, v]}]

          v when is_binary(v) ->
            [{:compound, :has_string, [{:atom, key_atom}, {:string, v}]}]

          v when is_atom(v) ->
            [{:compound, :has_atom, [{:atom, key_atom}, {:atom, v}]}]

          v when is_list(v) ->
            [
              {:compound, :has_list,
               [{:atom, key_atom}, {:list, Enum.map(v, &to_prolog_value/1)}]}
            ]

          v when is_map(v) ->
            nested_key = :"#{key_atom}_nested"
            [{:compound, :has_nested, [{:atom, key_atom}, {:atom, nested_key}]}]

          _ ->
            []
        end
      end)

    {:ok, terms}
  end

  @spec to_lean4_props(map(), keyword()) :: {:ok, term()} | {:error, term()}
  def to_lean4_props(data, opts) do
    theorem_name = Keyword.get(opts, :theorem, "map_property")

    # Generate propositions about map structure
    props = %{
      theorem: theorem_name,
      hypotheses: generate_hypotheses(data),
      goal: generate_goal(data),
      tactics: [:intro, :cases, :rfl]
    }

    {:ok, props}
  end

  @spec confidence(map()) :: float()
  def confidence(data) do
    Map.get(data, :confidence, Map.get(data, :confidence_score, 0.5))
  end

  @spec paradigm_hint(map()) :: atom()
  def paradigm_hint(data) do
    cond do
      # Check for tensor-like data
      has_numeric_arrays?(data) -> :nx
      # Check for logical structure
      Map.has_key?(data, :facts) or Map.has_key?(data, :rules) -> :prolog
      # Check for verification needs
      Map.has_key?(data, :theorem) or Map.has_key?(data, :proof) -> :lean4
      # Check for neural network patterns
      Map.has_key?(data, :weights) or Map.has_key?(data, :layers) -> :axon
      # Default to Elixir orchestration
      true -> :elixir
    end
  end

  @spec merge(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def merge(data1, data2, opts) do
    strategy = Keyword.get(opts, :strategy, :average)
    weights = Keyword.get(opts, :weights, {0.5, 0.5})

    merged =
      case strategy do
        :average ->
          deep_merge_average(data1, data2)

        :max ->
          deep_merge_max(data1, data2)

        :weighted ->
          {w1, w2} = weights
          deep_merge_weighted(data1, data2, w1, w2)
      end

    # Combine confidence scores
    conf1 = confidence(data1)
    conf2 = confidence(data2)

    merged_confidence =
      case strategy do
        :average ->
          (conf1 + conf2) / 2

        :max ->
          max(conf1, conf2)

        :weighted ->
          {w1, w2} = weights
          w1 * conf1 + w2 * conf2
      end

    {:ok, Map.put(merged, :confidence, merged_confidence)}
  end

  # Private helpers

  defp extract_numeric_values(data) when is_map(data) do
    Enum.flat_map(data, fn
      {_k, v} when is_number(v) -> [v]
      {_k, v} when is_list(v) -> extract_numeric_values(v)
      {_k, v} when is_map(v) -> extract_numeric_values(v)
      _ -> []
    end)
  end

  defp extract_numeric_values(data) when is_list(data) do
    Enum.flat_map(data, fn
      v when is_number(v) -> [v]
      v when is_list(v) -> extract_numeric_values(v)
      v when is_map(v) -> extract_numeric_values(v)
      _ -> []
    end)
  end

  defp extract_numeric_values(_), do: []

  defp to_prolog_atom(key) when is_atom(key), do: key

  defp to_prolog_atom(key) when is_binary(key) do
    # Safe atom conversion - use existing atom if available, otherwise return string
    case String.to_existing_atom(key) do
      atom when is_atom(atom) -> atom
      # Fallback to prevent atom table exhaustion
      _ -> :prolog_key
    end
  rescue
    ArgumentError -> :prolog_key
  end

  defp to_prolog_atom(_key), do: :prolog_key

  defp to_prolog_value(v) when is_number(v), do: v
  defp to_prolog_value(v) when is_atom(v), do: {:atom, v}
  defp to_prolog_value(v) when is_binary(v), do: {:string, v}
  defp to_prolog_value(_), do: {:atom, :unknown}

  defp generate_hypotheses(data) do
    data
    |> Map.keys()
    |> Enum.map(fn key ->
      "h_#{key} : HasKey map #{inspect(key)}"
    end)
  end

  defp generate_goal(data) do
    key_count = map_size(data)
    "map.size = #{key_count}"
  end

  defp has_numeric_arrays?(data) do
    Enum.any?(data, fn
      {_k, v} when is_list(v) ->
        Enum.all?(v, &is_number/1)

      {_k, v} when is_map(v) ->
        has_numeric_arrays?(v)

      _ ->
        false
    end)
  end

  defp deep_merge_average(map1, map2) do
    Map.merge(map1, map2, fn _k, v1, v2 ->
      cond do
        is_number(v1) and is_number(v2) -> (v1 + v2) / 2
        is_map(v1) and is_map(v2) -> deep_merge_average(v1, v2)
        true -> v2
      end
    end)
  end

  defp deep_merge_max(map1, map2) do
    Map.merge(map1, map2, fn _k, v1, v2 ->
      cond do
        is_number(v1) and is_number(v2) -> max(v1, v2)
        is_map(v1) and is_map(v2) -> deep_merge_max(v1, v2)
        true -> v2
      end
    end)
  end

  defp deep_merge_weighted(map1, map2, w1, w2) do
    Map.merge(map1, map2, fn _k, v1, v2 ->
      cond do
        is_number(v1) and is_number(v2) -> w1 * v1 + w2 * v2
        is_map(v1) and is_map(v2) -> deep_merge_weighted(v1, v2, w1, w2)
        true -> v2
      end
    end)
  end
end

# Implementation for lists (common for batch data)
defimpl Prismatic.Mycelium.Bridges.Propagatable.Protocol, for: List do
  @moduledoc """
  Propagatable implementation for lists.

  Lists are commonly used for batch processing and sequences,
  this implementation handles both numeric lists and structured data.
  """

  @spec to_tensor(list(), keyword()) :: {:ok, term()} | {:error, term()} | {:skip, atom()}
  def to_tensor(data, opts) do
    if Code.ensure_loaded?(Nx) do
      cond do
        # Direct numeric list
        Enum.all?(data, &is_number/1) ->
          tensor = Nx.tensor(data, type: Keyword.get(opts, :precision, :f64))
          {:ok, tensor}

        # Nested numeric lists (matrix)
        Enum.all?(data, fn
          row when is_list(row) -> Enum.all?(row, &is_number/1)
          _ -> false
        end) ->
          tensor = Nx.tensor(data, type: Keyword.get(opts, :precision, :f64))
          {:ok, tensor}

        # List of maps - extract numeric values
        Enum.all?(data, &is_map/1) ->
          values =
            Enum.map(data, fn map ->
              map
              |> Map.values()
              |> Enum.filter(&is_number/1)
            end)

          if Enum.all?(values, fn v -> match?([_ | _], v) end) do
            tensor = Nx.tensor(values, type: Keyword.get(opts, :precision, :f64))
            {:ok, tensor}
          else
            {:skip, :inconsistent_numeric_structure}
          end

        true ->
          {:skip, :not_numeric_list}
      end
    else
      {:error, :nx_not_available}
    end
  end

  @spec to_axon_input(list(), keyword()) :: {:ok, term()} | {:error, term()}
  def to_axon_input(data, opts) do
    case to_tensor(data, opts) do
      {:ok, tensor} -> {:ok, %{input: tensor}}
      error -> error
    end
  end

  @spec to_prolog_terms(list(), keyword()) :: {:ok, [term()]} | {:error, term()}
  def to_prolog_terms(data, _opts) do
    terms =
      data
      |> Enum.with_index()
      |> Enum.map(fn {value, index} ->
        {:compound, :list_element, [index, to_prolog_value(value)]}
      end)

    list_term = {:compound, :list_length, [length(data)]}

    {:ok, [list_term | terms]}
  end

  @spec to_lean4_props(list(), keyword()) :: {:ok, term()} | {:error, term()}
  def to_lean4_props(data, opts) do
    theorem_name = Keyword.get(opts, :theorem, "list_property")

    props = %{
      theorem: theorem_name,
      hypotheses: ["h_length : list.length = #{length(data)}"],
      goal: "list.length >= 0",
      tactics: [:rfl]
    }

    {:ok, props}
  end

  @spec confidence(list()) :: float()
  def confidence(_data), do: 0.5

  @spec paradigm_hint(list()) :: atom()
  def paradigm_hint(data) do
    cond do
      Enum.all?(data, &is_number/1) -> :nx
      Enum.all?(data, &is_map/1) -> :elixir
      true -> :prolog
    end
  end

  @spec merge(list(), list(), keyword()) :: {:ok, list()} | {:error, term()}
  def merge(list1, list2, opts) do
    strategy = Keyword.get(opts, :strategy, :average)

    merged =
      case strategy do
        :average when length(list1) == length(list2) ->
          Enum.zip(list1, list2)
          |> Enum.map(fn
            {v1, v2} when is_number(v1) and is_number(v2) -> (v1 + v2) / 2
            {v1, _v2} -> v1
          end)

        :max when length(list1) == length(list2) ->
          Enum.zip(list1, list2)
          |> Enum.map(fn
            {v1, v2} when is_number(v1) and is_number(v2) -> max(v1, v2)
            {v1, _v2} -> v1
          end)

        _ ->
          list1 ++ list2
      end

    {:ok, merged}
  end

  defp to_prolog_value(v) when is_number(v), do: v
  defp to_prolog_value(v) when is_atom(v), do: {:atom, v}
  defp to_prolog_value(v) when is_binary(v), do: {:string, v}
  defp to_prolog_value(_), do: {:atom, :unknown}
end
