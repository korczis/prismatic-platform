defmodule PrismaticNarrative.Composer do
  @moduledoc """
  Core narrative composition from epistemic structures.

  The Composer is responsible for transforming raw epistemic data (bifurcation
  outputs, deduction results, belief networks) into coherent narrative structures
  that can be projected forward in time.

  ## Composition Philosophy

  Narrative composition follows three principles:

  1. **Selection**: From multiple epistemic branches, select a coherent line
     while preserving awareness of alternatives

  2. **Transformation**: Convert abstract epistemic states into stable,
     repeatable narrative statements

  3. **Identity Maintenance**: Ensure narrative maintains consistent identity
     markers over time without persisting that identity

  ## Composition Process

  ```
  Epistemic Input → Branch Selection → Coherence Check → Narrative Formation
                           ↓                 ↓
                   Alternative Marking   Issue Detection
  ```

  ## Safety Constraints

  The Composer deliberately does NOT:
  - Persist composed narratives
  - Suppress alternative branches
  - Create authoritative seals on narratives
  - Modify source epistemic structures

  """

  alias PrismaticNarrative.Coherence

  @type epistemic_input :: map()
  @type narrative :: %{
          id: String.t(),
          composed_at: DateTime.t(),
          source_type: atom(),
          primary_line: list(narrative_element()),
          alternatives: list(narrative()),
          coherence_score: float(),
          temporal_bounds: temporal_bounds(),
          metadata: map()
        }
  @type narrative_element :: %{
          id: String.t(),
          type: atom(),
          content: String.t() | map(),
          confidence: float(),
          source_ref: String.t() | nil,
          temporal_marker: DateTime.t() | nil
        }
  @type temporal_bounds :: %{
          earliest: DateTime.t() | nil,
          latest: DateTime.t() | nil,
          scope: atom()
        }
  @type compose_opts :: [
          coherence_threshold: float(),
          max_alternatives: non_neg_integer(),
          temporal_scope: atom(),
          style: atom()
        ]

  @default_coherence_threshold 0.7
  @default_max_alternatives 5
  @default_temporal_scope :all
  @default_style :analytical

  @doc """
  Compose a narrative from epistemic structures.

  Takes various forms of epistemic input and produces a coherent narrative
  with proper tracking of alternatives and uncertainty.

  ## Parameters

  - `epistemic_input` - Source epistemic data with required `:type` field
  - `opts` - Composition options

  ## Returns

  - `{:ok, narrative}` - Successfully composed narrative
  - `{:error, :invalid_input}` - Input validation failed
  - `{:error, :below_coherence_threshold}` - Could not meet coherence threshold
  - `{:error, reason}` - Other composition errors

  ## Examples

      iex> input = %{type: :bifurcation, branches: [%{id: "b1", confidence: 0.8}]}
      iex> {:ok, narrative} = PrismaticNarrative.Composer.compose(input)
      iex> is_binary(narrative.id)
      true

  """
  @spec compose(epistemic_input(), compose_opts()) :: {:ok, narrative()} | {:error, term()}
  def compose(epistemic_input, opts \\ [])

  def compose(epistemic_input, opts) when is_map(epistemic_input) do
    with :ok <- validate_input(epistemic_input),
         {:ok, source_type} <- determine_source_type(epistemic_input),
         {:ok, branches} <- extract_branches(epistemic_input, source_type),
         {:ok, primary_line} <- select_primary_line(branches, opts),
         {:ok, alternatives} <- extract_alternatives(branches, primary_line, opts),
         {:ok, narrative} <- form_narrative(primary_line, alternatives, source_type, opts),
         {:ok, validated} <- validate_coherence(narrative, opts) do
      {:ok, validated}
    end
  end

  def compose(_invalid, _opts), do: {:error, :invalid_input}

  @doc """
  Create a minimal narrative from a single epistemic element.

  Useful for testing or creating simple narratives without full composition.

  ## Examples

      iex> element = %{content: "Test", confidence: 0.9}
      iex> {:ok, narrative} = PrismaticNarrative.Composer.from_element(element)
      iex> length(narrative.primary_line)
      1

  """
  @spec from_element(map()) :: {:ok, narrative()} | {:error, term()}
  def from_element(element) when is_map(element) do
    narrative_element = %{
      id: generate_element_id(),
      type: Map.get(element, :type, :statement),
      content: Map.get(element, :content, ""),
      confidence: Map.get(element, :confidence, 0.5),
      source_ref: Map.get(element, :source_ref),
      temporal_marker: Map.get(element, :temporal_marker, DateTime.utc_now())
    }

    narrative = %{
      id: generate_narrative_id(),
      composed_at: DateTime.utc_now(),
      source_type: :element,
      primary_line: [narrative_element],
      alternatives: [],
      coherence_score: 1.0,
      temporal_bounds: %{
        earliest: narrative_element.temporal_marker,
        latest: narrative_element.temporal_marker,
        scope: :point
      },
      metadata: %{source: :from_element}
    }

    {:ok, narrative}
  end

  def from_element(_), do: {:error, :invalid_element}

  # Private implementation

  @spec validate_input(map()) :: :ok | {:error, term()}
  defp validate_input(input) do
    cond do
      not is_map(input) ->
        {:error, :not_a_map}

      Map.get(input, :type) == nil and Map.get(input, :branches) == nil and
          Map.get(input, :nodes) == nil ->
        {:error, :missing_structure}

      true ->
        :ok
    end
  end

  @spec determine_source_type(map()) :: {:ok, atom()} | {:error, term()}
  defp determine_source_type(input) do
    source_type =
      cond do
        Map.has_key?(input, :type) -> Map.get(input, :type)
        Map.has_key?(input, :bifurcation_type) -> :bifurcation
        Map.has_key?(input, :deductions) -> :deduction
        Map.has_key?(input, :beliefs) -> :belief_network
        Map.has_key?(input, :nodes) and Map.has_key?(input, :edges) -> :epistemic_graph
        Map.has_key?(input, :branches) -> :bifurcation
        true -> :unknown
      end

    if source_type == :unknown do
      {:error, :unknown_source_type}
    else
      {:ok, source_type}
    end
  end

  @spec extract_branches(map(), atom()) :: {:ok, list(map())} | {:error, term()}
  defp extract_branches(input, source_type) do
    branches =
      case source_type do
        :bifurcation ->
          Map.get(input, :branches, [Map.get(input, :result, input)])

        :deduction ->
          Map.get(input, :deductions, [])
          |> Enum.map(&deduction_to_branch/1)

        :belief_network ->
          Map.get(input, :beliefs, [])
          |> Enum.map(&belief_to_branch/1)

        :epistemic_graph ->
          extract_graph_branches(input)

        _ ->
          [input]
      end

    if Enum.empty?(branches) do
      {:error, :no_branches_found}
    else
      {:ok, branches}
    end
  end

  @spec select_primary_line(list(map()), keyword()) :: {:ok, list(narrative_element())}
  defp select_primary_line(branches, opts) do
    style = Keyword.get(opts, :style, @default_style)

    sorted_branches =
      branches
      |> Enum.map(fn branch ->
        confidence = extract_confidence(branch)
        {branch, confidence}
      end)
      |> Enum.sort_by(fn {_branch, confidence} -> confidence end, :desc)

    primary =
      sorted_branches
      |> Enum.take(1)
      |> Enum.flat_map(fn {branch, _confidence} ->
        branch_to_elements(branch, style)
      end)

    {:ok, primary}
  end

  @spec extract_alternatives(list(map()), list(narrative_element()), keyword()) ::
          {:ok, list(narrative())}
  defp extract_alternatives(branches, primary_line, opts) do
    max_alternatives = Keyword.get(opts, :max_alternatives, @default_max_alternatives)
    style = Keyword.get(opts, :style, @default_style)

    primary_ids = MapSet.new(primary_line, & &1.id)

    alternatives =
      branches
      |> Enum.flat_map(fn branch ->
        branch_to_elements(branch, style)
      end)
      |> Enum.reject(fn element -> MapSet.member?(primary_ids, element.id) end)
      |> Enum.take(max_alternatives)
      |> Enum.map(fn element ->
        %{
          id: generate_narrative_id(),
          composed_at: DateTime.utc_now(),
          source_type: :alternative,
          primary_line: [element],
          alternatives: [],
          coherence_score: element.confidence,
          temporal_bounds: %{
            earliest: element.temporal_marker,
            latest: element.temporal_marker,
            scope: :point
          },
          metadata: %{alternative: true}
        }
      end)

    {:ok, alternatives}
  end

  @spec form_narrative(list(narrative_element()), list(narrative()), atom(), keyword()) ::
          {:ok, narrative()}
  defp form_narrative(primary_line, alternatives, source_type, opts) do
    temporal_scope = Keyword.get(opts, :temporal_scope, @default_temporal_scope)

    temporal_bounds = calculate_temporal_bounds(primary_line, temporal_scope)

    narrative = %{
      id: generate_narrative_id(),
      composed_at: DateTime.utc_now(),
      source_type: source_type,
      primary_line: primary_line,
      alternatives: alternatives,
      coherence_score: 0.0,
      temporal_bounds: temporal_bounds,
      metadata: %{
        composition_opts: Keyword.take(opts, [:style, :temporal_scope]),
        element_count: length(primary_line),
        alternative_count: length(alternatives)
      }
    }

    {:ok, narrative}
  end

  @spec validate_coherence(narrative(), keyword()) :: {:ok, narrative()} | {:error, term()}
  defp validate_coherence(narrative, opts) do
    threshold = Keyword.get(opts, :coherence_threshold, @default_coherence_threshold)

    case Coherence.calculate_score(narrative) do
      {:ok, score} when score >= threshold ->
        {:ok, %{narrative | coherence_score: score}}

      {:ok, score} ->
        {:error, {:below_coherence_threshold, score, threshold}}

      {:error, reason} ->
        {:error, {:coherence_calculation_failed, reason}}
    end
  end

  # Helper functions

  defp deduction_to_branch(deduction) do
    %{
      id: Map.get(deduction, :id, generate_element_id()),
      type: :deduction,
      content: Map.get(deduction, :conclusion, deduction),
      confidence: Map.get(deduction, :confidence, 0.5),
      source_ref: Map.get(deduction, :source),
      premises: Map.get(deduction, :premises, [])
    }
  end

  defp belief_to_branch(belief) do
    %{
      id: Map.get(belief, :id, generate_element_id()),
      type: :belief,
      content: Map.get(belief, :proposition, belief),
      confidence: Map.get(belief, :credence, 0.5),
      source_ref: Map.get(belief, :source),
      justification: Map.get(belief, :justification)
    }
  end

  defp extract_graph_branches(graph) do
    nodes = Map.get(graph, :nodes, [])

    nodes
    |> Enum.map(fn node ->
      %{
        id: Map.get(node, :id, generate_element_id()),
        type: Map.get(node, :type, :node),
        content: Map.get(node, :data, node),
        confidence: Map.get(node, :weight, 0.5),
        source_ref: Map.get(node, :source)
      }
    end)
  end

  defp extract_confidence(branch) do
    cond do
      Map.has_key?(branch, :confidence) -> Map.get(branch, :confidence)
      Map.has_key?(branch, :credence) -> Map.get(branch, :credence)
      Map.has_key?(branch, :weight) -> Map.get(branch, :weight)
      true -> 0.5
    end
  end

  defp branch_to_elements(branch, _style) do
    element = %{
      id: Map.get(branch, :id, generate_element_id()),
      type: Map.get(branch, :type, :statement),
      content: Map.get(branch, :content, branch),
      confidence: extract_confidence(branch),
      source_ref: Map.get(branch, :source_ref),
      temporal_marker: Map.get(branch, :temporal_marker, DateTime.utc_now())
    }

    [element]
  end

  defp calculate_temporal_bounds(elements, scope) do
    timestamps =
      elements
      |> Enum.map(& &1.temporal_marker)
      |> Enum.reject(&is_nil/1)

    case timestamps do
      [] ->
        now = DateTime.utc_now()
        %{earliest: now, latest: now, scope: scope}

      _ ->
        %{
          earliest: Enum.min(timestamps, DateTime),
          latest: Enum.max(timestamps, DateTime),
          scope: scope
        }
    end
  end

  defp generate_narrative_id do
    "nar_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp generate_element_id do
    "elm_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
  end
end
