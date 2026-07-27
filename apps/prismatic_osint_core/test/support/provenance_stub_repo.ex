defmodule PrismaticOsintCore.Testing.ProvenanceStubRepo do
  @moduledoc """
  In-memory Ecto repo stand-in for provenance persistence tests.

  Implements the minimal repo surface used by
  `PrismaticOsintCore.ProvenanceArtifacts`,
  `PrismaticOsintCore.ProvenanceAssertions` and
  `PrismaticOsintCore.ToolRunStore`:

  - `insert/2` with unique-constraint simulation on artifact content_hash
  - `get_by/3` for artifact hash lookups
  - `all/2` for single-binding equality queries on provenance assertions
  - `transaction/2` executing `Ecto.Multi` structs built exclusively from
    `Ecto.Multi.run/3` steps, with snapshot-based rollback on error

  Failure injection:

  - `set_fail_inserts/1` - makes the next N artifact `insert/2` calls fail,
    to exercise the bounded-retry and final-failure paths
  - `set_fail_assertion_inserts/2` - makes assertion `insert/2` calls fail
    (optionally after skipping the first N), to exercise mid-batch rollback
  - `set_suppress_get_by_once/0` - makes the next artifact `get_by` return
    nil even when the artifact exists, to exercise the unique-constraint
    race fallback

  Registered under the module name so the store's process-based
  repo-availability check sees it as a started repo.
  """

  alias PrismaticOsintCore.Schemas.ProvenanceArtifact
  alias PrismaticOsintCore.Schemas.ProvenanceAssertion
  alias PrismaticOsintCore.Schemas.ToolRun

  @initial_state %{
    artifacts: %{},
    tool_runs: %{},
    assertions: [],
    fail_inserts: 0,
    fail_assertion_inserts: 0,
    skip_assertion_inserts: 0,
    suppress_get_by_once: false,
    transactions: 0,
    insert_attempts: 0
  }

  ## Lifecycle

  @spec start_link() :: Agent.on_start()
  def start_link do
    Agent.start_link(fn -> @initial_state end, name: __MODULE__)
  end

  @spec reset() :: :ok
  def reset do
    Agent.update(__MODULE__, fn _state -> @initial_state end)
  end

  ## Failure Injection & Introspection

  @spec set_fail_inserts(non_neg_integer()) :: :ok
  def set_fail_inserts(count) when is_integer(count) and count >= 0 do
    Agent.update(__MODULE__, &%{&1 | fail_inserts: count})
  end

  @spec set_suppress_get_by_once() :: :ok
  def set_suppress_get_by_once do
    Agent.update(__MODULE__, &%{&1 | suppress_get_by_once: true})
  end

  @doc """
  Makes assertion inserts fail: the first `skip` assertion inserts proceed,
  then the next `count` fail. Enables mid-batch failure injection to prove
  transactional all-or-nothing semantics.
  """
  @spec set_fail_assertion_inserts(non_neg_integer(), non_neg_integer()) :: :ok
  def set_fail_assertion_inserts(count, skip \\ 0)
      when is_integer(count) and count >= 0 and is_integer(skip) and skip >= 0 do
    Agent.update(__MODULE__, &%{&1 | fail_assertion_inserts: count, skip_assertion_inserts: skip})
  end

  @spec artifacts() :: [ProvenanceArtifact.t()]
  def artifacts, do: Agent.get(__MODULE__, &Map.values(&1.artifacts))

  @spec assertions() :: [ProvenanceAssertion.t()]
  def assertions, do: Agent.get(__MODULE__, & &1.assertions)

  @spec tool_runs() :: [ToolRun.t()]
  def tool_runs, do: Agent.get(__MODULE__, &Map.values(&1.tool_runs))

  @spec transaction_count() :: non_neg_integer()
  def transaction_count, do: Agent.get(__MODULE__, & &1.transactions)

  ## Repo Surface

  @spec get_by(module(), keyword(), keyword()) :: struct() | nil
  def get_by(schema, clauses, _opts \\ [])

  def get_by(ProvenanceArtifact, [content_hash: hash], _opts) do
    Agent.get_and_update(__MODULE__, fn state ->
      if state.suppress_get_by_once do
        {nil, %{state | suppress_get_by_once: false}}
      else
        {Map.get(state.artifacts, hash), state}
      end
    end)
  end

  def get_by(_schema, _clauses, _opts), do: nil

  @spec get(module(), term(), keyword()) :: struct() | nil
  def get(schema, id, opts \\ [])

  def get(ToolRun, id, _opts) do
    Agent.get(__MODULE__, &Map.get(&1.tool_runs, id))
  end

  def get(_schema, _id, _opts), do: nil

  @spec update(Ecto.Changeset.t(), keyword()) :: {:ok, struct()} | {:error, Ecto.Changeset.t()}
  def update(changeset, _opts \\ []) do
    case Ecto.Changeset.apply_action(changeset, :update) do
      {:ok, %ToolRun{} = tool_run} ->
        Agent.get_and_update(__MODULE__, fn state ->
          {{:ok, tool_run}, %{state | tool_runs: Map.put(state.tool_runs, tool_run.id, tool_run)}}
        end)

      {:error, invalid_changeset} ->
        {:error, invalid_changeset}
    end
  end

  @spec insert(Ecto.Changeset.t(), keyword()) :: {:ok, struct()} | {:error, Ecto.Changeset.t()}
  def insert(changeset, opts \\ []) do
    # Failure tickets are scoped per schema, so the legacy async pending-row
    # insert cannot race away a ticket meant for the transactional
    # completion path, and artifact/assertion injections stay independent.
    cond do
      artifact_changeset?(changeset) and take_failure_ticket() == :fail ->
        {:error, Ecto.Changeset.add_error(changeset, :base, "injected insert failure")}

      assertion_changeset?(changeset) and take_assertion_failure_ticket() == :fail ->
        {:error, Ecto.Changeset.add_error(changeset, :base, "injected assertion insert failure")}

      true ->
        do_insert(changeset, opts)
    end
  end

  defp artifact_changeset?(%Ecto.Changeset{data: %ProvenanceArtifact{}}), do: true
  defp artifact_changeset?(_changeset), do: false

  defp assertion_changeset?(%Ecto.Changeset{data: %ProvenanceAssertion{}}), do: true
  defp assertion_changeset?(_changeset), do: false

  @doc """
  Executes single-binding equality queries against the assertion store.

  Supports the query shape used by `PrismaticOsintCore.ProvenanceAssertions`
  list functions (`where: a.field == ^value`); ordering follows insertion
  order, which matches `order_by: [asc: a.inserted_at]`.
  """
  @spec all(Ecto.Query.t(), keyword()) :: [struct()]
  def all(query, opts \\ [])

  def all(%Ecto.Query{from: %{source: {_table, ProvenanceAssertion}}} = query, _opts) do
    conditions = eq_conditions(query)

    Enum.filter(assertions(), fn assertion ->
      Enum.all?(conditions, fn {field, value} -> Map.get(assertion, field) == value end)
    end)
  end

  def all(_query, _opts), do: []

  defp eq_conditions(%Ecto.Query{wheres: wheres}) do
    Enum.map(wheres, fn %{
                          expr:
                            {:==, _meta,
                             [{{:., _, [{:&, _, [0]}, field]}, _, []}, {:^, _, [_index]}]},
                          params: [{value, _type}]
                        } ->
      {field, value}
    end)
  end

  @spec transaction(Ecto.Multi.t(), keyword()) ::
          {:ok, map()} | {:error, Ecto.Multi.name(), term(), map()}
  def transaction(%Ecto.Multi{} = multi, _opts \\ []) do
    snapshot = Agent.get(__MODULE__, &Map.take(&1, [:artifacts, :tool_runs, :assertions]))
    Agent.update(__MODULE__, &%{&1 | transactions: &1.transactions + 1})

    result =
      multi
      |> Ecto.Multi.to_list()
      |> Enum.reduce_while({:ok, %{}}, &apply_step/2)

    case result do
      {:ok, changes} ->
        {:ok, changes}

      {:error, _name, _reason, _changes} = error ->
        # Transactional atomicity: roll data back to the pre-transaction state.
        Agent.update(__MODULE__, &Map.merge(&1, snapshot))
        error
    end
  end

  ## Private

  defp apply_step({name, {:run, fun}}, {:ok, acc}) do
    case fun.(__MODULE__, acc) do
      {:ok, value} -> {:cont, {:ok, Map.put(acc, name, value)}}
      {:error, reason} -> {:halt, {:error, name, reason, acc}}
    end
  end

  defp take_failure_ticket do
    Agent.get_and_update(__MODULE__, fn state ->
      state = %{state | insert_attempts: state.insert_attempts + 1}

      if state.fail_inserts > 0 do
        {:fail, %{state | fail_inserts: state.fail_inserts - 1}}
      else
        {:proceed, state}
      end
    end)
  end

  defp take_assertion_failure_ticket do
    Agent.get_and_update(__MODULE__, fn state ->
      cond do
        state.skip_assertion_inserts > 0 ->
          {:proceed, %{state | skip_assertion_inserts: state.skip_assertion_inserts - 1}}

        state.fail_assertion_inserts > 0 ->
          {:fail, %{state | fail_assertion_inserts: state.fail_assertion_inserts - 1}}

        true ->
          {:proceed, state}
      end
    end)
  end

  defp do_insert(changeset, opts) do
    case Ecto.Changeset.apply_action(changeset, :insert) do
      {:ok, %ProvenanceArtifact{} = artifact} -> store_artifact(changeset, artifact)
      {:ok, %ProvenanceAssertion{} = assertion} -> store_assertion(assertion)
      {:ok, %ToolRun{} = tool_run} -> store_tool_run(tool_run, opts)
      {:error, invalid_changeset} -> {:error, invalid_changeset}
    end
  end

  defp store_assertion(assertion) do
    stored = %{
      assertion
      | id: assertion.id || Ecto.UUID.generate(),
        inserted_at: DateTime.utc_now()
    }

    Agent.update(__MODULE__, &%{&1 | assertions: &1.assertions ++ [stored]})
    {:ok, stored}
  end

  defp store_artifact(changeset, artifact) do
    Agent.get_and_update(__MODULE__, fn state ->
      case Map.get(state.artifacts, artifact.content_hash) do
        nil ->
          stored = %{
            artifact
            | id: artifact.id || Ecto.UUID.generate(),
              inserted_at: DateTime.utc_now()
          }

          {{:ok, stored},
           %{state | artifacts: Map.put(state.artifacts, stored.content_hash, stored)}}

        _existing ->
          violation =
            Ecto.Changeset.add_error(changeset, :content_hash, "has already been taken",
              constraint: :unique,
              constraint_name: "provenance_artifacts_content_hash_index"
            )

          {{:error, violation}, state}
      end
    end)
  end

  # Mirrors PostgreSQL upsert semantics: `on_conflict: :nothing` keeps the
  # existing row, `{:replace, _fields}` overwrites it.
  defp store_tool_run(tool_run, opts) do
    on_conflict = Keyword.get(opts, :on_conflict, :raise)

    Agent.get_and_update(__MODULE__, fn state ->
      stored = %{tool_run | id: tool_run.id || Ecto.UUID.generate()}

      case {Map.get(state.tool_runs, stored.id), on_conflict} do
        {existing, :nothing} when not is_nil(existing) ->
          {{:ok, stored}, state}

        {_existing_or_nil, _conflict_strategy} ->
          {{:ok, stored}, %{state | tool_runs: Map.put(state.tool_runs, stored.id, stored)}}
      end
    end)
  end
end
