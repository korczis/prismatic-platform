defmodule PrismaticTestVersioning.Enforcement.Tracker do
  @moduledoc """
  GenServer for tracking test enforcement results.

  Maintains:
  - Current session results in ETS
  - Historical results persisted to disk
  - Regression detection state
  """

  use GenServer
  require Logger

  @ets_table :enforcement_results
  @enforcement_path "test/fixtures/versioned/enforcement"
  @results_file "results.json"

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a test result.
  """
  @spec record(String.t(), atom(), map()) :: :ok
  def record(fixture_id, status, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:record, fixture_id, status, metadata})
  end

  @doc """
  Gets results for a specific fixture.
  """
  @spec get_results(String.t()) :: list(map())
  def get_results(fixture_id) do
    GenServer.call(__MODULE__, {:get_results, fixture_id})
  end

  @doc """
  Gets all results for the current session.
  """
  @spec all_results() :: list(map())
  def all_results do
    GenServer.call(__MODULE__, :all_results)
  end

  @doc """
  Persists current results to disk.
  """
  @spec persist() :: :ok | {:error, term()}
  def persist do
    GenServer.call(__MODULE__, :persist)
  end

  @doc """
  Loads historical results from disk.
  """
  @spec load_history() :: {:ok, list(map())} | {:error, term()}
  def load_history do
    GenServer.call(__MODULE__, :load_history)
  end

  @doc """
  Returns summary statistics.
  """
  @spec summary() :: map()
  def summary do
    GenServer.call(__MODULE__, :summary)
  end

  @doc """
  Clears all results (for testing).
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for results
    case :ets.info(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:bag, :public, :named_table])
        Logger.debug("[Enforcement.Tracker] ETS table created")

      _ ->
        Logger.debug("[Enforcement.Tracker] ETS table already exists")
    end

    # Initialize state
    state = %{
      session_id: generate_session_id(),
      started_at: DateTime.utc_now(),
      history_loaded: false
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:record, fixture_id, status, metadata}, _from, state) do
    result = %{
      fixture_id: fixture_id,
      status: status,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      session_id: state.session_id
    }

    :ets.insert(@ets_table, {fixture_id, result})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_results, fixture_id}, _from, state) do
    results =
      @ets_table
      |> :ets.lookup(fixture_id)
      |> Enum.map(fn {_id, result} -> result end)

    {:reply, results, state}
  end

  @impl true
  def handle_call(:all_results, _from, state) do
    results =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, result} -> result end)

    {:reply, results, state}
  end

  @impl true
  def handle_call(:persist, _from, state) do
    result = do_persist(state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:load_history, _from, state) do
    case do_load_history() do
      {:ok, history} ->
        {:reply, {:ok, history}, %{state | history_loaded: true}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:summary, _from, state) do
    results =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, result} -> result end)

    # Group by status
    by_status = Enum.group_by(results, & &1.status)

    summary = %{
      total: length(results),
      passed: length(by_status[:pass] || []),
      failed: length(by_status[:fail] || []),
      skipped: length(by_status[:skip] || []),
      errors: length(by_status[:error] || []),
      pass_rate: calculate_pass_rate(results),
      session_id: state.session_id,
      started_at: state.started_at
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@ets_table)
    new_state = %{state | session_id: generate_session_id(), started_at: DateTime.utc_now()}
    {:reply, :ok, new_state}
  end

  # Private helpers

  defp generate_session_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp calculate_pass_rate([]), do: 0.0

  defp calculate_pass_rate(results) do
    passed = Enum.count(results, &(&1.status == :pass))
    total = length(results)
    Float.round(passed / total, 4)
  end

  defp do_persist(state) do
    results =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, result} -> result end)

    data = %{
      session_id: state.session_id,
      started_at: DateTime.to_iso8601(state.started_at),
      completed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      results: results,
      summary: %{
        total: length(results),
        passed: Enum.count(results, &(&1.status == :pass)),
        failed: Enum.count(results, &(&1.status == :fail)),
        skipped: Enum.count(results, &(&1.status == :skip)),
        errors: Enum.count(results, &(&1.status == :error))
      }
    }

    ensure_enforcement_dir()

    # Write current results
    results_path = Path.join(enforcement_path(), @results_file)

    case Jason.encode(data, pretty: true) do
      {:ok, json} ->
        case File.write(results_path, json) do
          :ok ->
            # Also write to history
            archive_to_history(data)
            Logger.info("[Enforcement.Tracker] Results persisted to #{results_path}")
            :ok

          {:error, reason} ->
            Logger.error("[Enforcement.Tracker] Failed to write results: #{inspect(reason)}")
            {:error, {:write_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:encode_failed, reason}}
    end
  end

  defp archive_to_history(data) do
    history_dir = Path.join(enforcement_path(), "history")
    File.mkdir_p!(history_dir)

    date = Date.utc_today() |> Date.to_iso8601()
    history_file = "#{date}-#{data.session_id}.json"
    history_path = Path.join(history_dir, history_file)

    case Jason.encode(data, pretty: true) do
      {:ok, json} ->
        File.write(history_path, json)

      _ ->
        :ok
    end
  end

  defp do_load_history do
    history_dir = Path.join(enforcement_path(), "history")

    if File.dir?(history_dir) do
      history =
        history_dir
        |> File.ls!()
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.sort(:desc)
        |> Enum.take(100)
        |> Enum.flat_map(fn filename ->
          path = Path.join(history_dir, filename)

          case File.read(path) do
            {:ok, content} ->
              case Jason.decode(content) do
                {:ok, data} -> [data]
                _ -> []
              end

            _ ->
              []
          end
        end)

      {:ok, history}
    else
      {:ok, []}
    end
  end

  defp ensure_enforcement_dir do
    File.mkdir_p!(enforcement_path())
    File.mkdir_p!(Path.join(enforcement_path(), "history"))
  end

  defp enforcement_path do
    cond do
      File.dir?(@enforcement_path) ->
        @enforcement_path

      File.dir?(Path.join("../..", @enforcement_path)) ->
        Path.join("../..", @enforcement_path)

      true ->
        # Create the path
        File.mkdir_p!(@enforcement_path)
        @enforcement_path
    end
  end
end
