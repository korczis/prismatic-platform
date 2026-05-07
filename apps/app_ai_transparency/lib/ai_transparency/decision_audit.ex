defmodule AppAiTransparency.DecisionAudit do
  @moduledoc """
  Decision audit logging with ETS-backed storage.

  Provides comprehensive audit trail capabilities for AI decision logging,
  retrieval, search, and compliance verification. All decisions are immutably
  recorded with full context including reasoning, inputs, outputs, and
  confidence levels.
  """

  @table :ai_transparency_decisions

  @doc """
  Initializes the ETS table for decision audit storage.

  Creates the table if it does not already exist. Safe to call multiple times.
  """
  @spec init() :: :ok
  def init do
    ensure_table()
    :ok
  end

  @doc """
  Logs a decision to the audit trail.

  The spec must include:
  - `:decision_id` - unique identifier for the decision
  - `:system_id` - identifier of the system making the decision
  - `:action` - the action taken
  - `:reasoning` - explanation of why the decision was made
  - `:inputs` - input data that informed the decision
  - `:outputs` - output/result of the decision
  - `:confidence` - confidence level (0.0-1.0)

  Returns `{:ok, entry}` with the persisted audit entry,
  or `{:error, reason}` on validation failure.
  """
  @spec log(map()) :: {:ok, map()} | {:error, term()}
  def log(spec) do
    with :ok <- validate(spec) do
      entry = %{
        decision_id: spec.decision_id,
        system_id: spec.system_id,
        action: spec.action,
        reasoning: spec.reasoning,
        inputs: spec.inputs,
        outputs: spec.outputs,
        confidence: spec.confidence,
        metadata: Map.get(spec, :metadata, %{}),
        logged_at: DateTime.utc_now()
      }

      ensure_table()
      ets_insert(spec.decision_id, entry)
      {:ok, entry}
    end
  end

  @doc """
  Retrieves a decision by its ID.

  Returns `{:ok, entry}` if found, or `{:error, :not_found}` otherwise.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(decision_id) do
    ensure_table()

    case ets_lookup(decision_id) do
      [{^decision_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists decisions from the audit trail with optional filters.

  Supports filtering by:
  - `:system_id` - filter by system identifier
  - `:action` - filter by action type
  - `:min_confidence` - minimum confidence threshold
  - `:limit` - maximum number of results

  Returns `{:ok, entries}` with a list of matching entries.
  """
  @spec list(keyword()) :: {:ok, [map()]}
  def list(opts \\ []) do
    ensure_table()
    system_id_filter = Keyword.get(opts, :system_id)
    action_filter = Keyword.get(opts, :action)
    min_confidence = Keyword.get(opts, :min_confidence)
    limit = Keyword.get(opts, :limit)

    entries =
      ets_tab2list()
      |> Enum.map(fn {_key, entry} -> entry end)
      |> maybe_filter_by_system_id(system_id_filter)
      |> maybe_filter_by_action(action_filter)
      |> maybe_filter_by_confidence(min_confidence)
      |> Enum.sort_by(fn e -> e.logged_at end, {:desc, DateTime})
      |> maybe_limit(limit)

    {:ok, entries}
  end

  @doc """
  Searches decisions by criteria.

  Supports search by:
  - `:query` - text search in reasoning field
  - `:system_id` - filter by system
  - `:action` - filter by action
  - `:confidence_range` - `{min, max}` confidence range

  Returns `{:ok, entries}` with matching entries.
  """
  @spec search(keyword()) :: {:ok, [map()]}
  def search(criteria) do
    ensure_table()
    query = Keyword.get(criteria, :query)
    system_id = Keyword.get(criteria, :system_id)
    action = Keyword.get(criteria, :action)
    confidence_range = Keyword.get(criteria, :confidence_range)

    entries =
      ets_tab2list()
      |> Enum.map(fn {_key, entry} -> entry end)
      |> maybe_filter_by_system_id(system_id)
      |> maybe_filter_by_action(action)
      |> maybe_filter_by_query(query)
      |> maybe_filter_by_confidence_range(confidence_range)
      |> Enum.sort_by(fn e -> e.logged_at end, {:desc, DateTime})

    {:ok, entries}
  end

  @doc """
  Validates a decision specification.

  Checks that all required fields are present and correctly typed.
  Returns `:ok` on success or `{:error, reason}` on failure.
  """
  @spec validate(map()) :: :ok | {:error, term()}
  def validate(spec) do
    with :ok <- check_has_key(spec, :decision_id, :missing_decision_id),
         :ok <- check_has_key(spec, :system_id, :missing_system_id),
         :ok <- check_has_key(spec, :action, :missing_action),
         :ok <- check_has_key(spec, :reasoning, :missing_reasoning),
         :ok <- check_has_key(spec, :inputs, :missing_inputs),
         :ok <- check_has_key(spec, :outputs, :missing_outputs),
         :ok <- check_has_key(spec, :confidence, :missing_confidence),
         :ok <- check_is_number(spec.confidence, :invalid_confidence) do
      check_in_range(spec.confidence, 0.0, 1.0, :confidence_out_of_range)
    end
  end

  defp check_has_key(map, key, error) do
    if Map.has_key?(map, key), do: :ok, else: {:error, error}
  end

  defp check_is_number(value, error) do
    if is_number(value), do: :ok, else: {:error, error}
  end

  defp check_in_range(value, min, max, error) do
    if value >= min and value <= max, do: :ok, else: {:error, error}
  end

  # Private helpers - ETS operations with automatic table recovery

  @spec ensure_table() :: :ok
  defp ensure_table do
    try do
      :ets.new(@table, [:named_table, :set, :public])
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  @spec ets_insert(String.t(), map()) :: true
  defp ets_insert(key, entry) do
    :ets.insert(@table, {key, entry})
  rescue
    ArgumentError ->
      ensure_table()
      :ets.insert(@table, {key, entry})
  end

  @spec ets_lookup(String.t()) :: [{String.t(), map()}]
  defp ets_lookup(key) do
    :ets.lookup(@table, key)
  rescue
    ArgumentError ->
      ensure_table()
      :ets.lookup(@table, key)
  end

  @spec ets_tab2list() :: [{String.t(), map()}]
  defp ets_tab2list do
    :ets.tab2list(@table)
  rescue
    ArgumentError ->
      ensure_table()
      :ets.tab2list(@table)
  end

  @spec maybe_filter_by_system_id([map()], String.t() | nil) :: [map()]
  defp maybe_filter_by_system_id(entries, nil), do: entries

  defp maybe_filter_by_system_id(entries, system_id) do
    Enum.filter(entries, fn e -> e.system_id == system_id end)
  end

  @spec maybe_filter_by_action([map()], term()) :: [map()]
  defp maybe_filter_by_action(entries, nil), do: entries

  defp maybe_filter_by_action(entries, action) do
    Enum.filter(entries, fn e -> e.action == action end)
  end

  @spec maybe_filter_by_confidence([map()], float() | nil) :: [map()]
  defp maybe_filter_by_confidence(entries, nil), do: entries

  defp maybe_filter_by_confidence(entries, min_confidence) do
    Enum.filter(entries, fn e -> e.confidence >= min_confidence end)
  end

  @spec maybe_filter_by_query([map()], String.t() | nil) :: [map()]
  defp maybe_filter_by_query(entries, nil), do: entries

  defp maybe_filter_by_query(entries, query) do
    downcased = String.downcase(query)

    Enum.filter(entries, fn e ->
      reasoning = to_string(e.reasoning)
      String.contains?(String.downcase(reasoning), downcased)
    end)
  end

  @spec maybe_filter_by_confidence_range([map()], {float(), float()} | nil) :: [map()]
  defp maybe_filter_by_confidence_range(entries, nil), do: entries

  defp maybe_filter_by_confidence_range(entries, {min_val, max_val}) do
    Enum.filter(entries, fn e ->
      e.confidence >= min_val and e.confidence <= max_val
    end)
  end

  @spec maybe_limit([map()], non_neg_integer() | nil) :: [map()]
  defp maybe_limit(entries, nil), do: entries
  defp maybe_limit(entries, limit), do: Enum.take(entries, limit)
end
