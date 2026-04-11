defmodule PrismaticNabla.Core.Blackboard do
  @moduledoc """
  Shared cognitive workspace for NABLA-Infinity framework.

  The Blackboard serves as the central communication hub between all nabla levels,
  implementing a publish-subscribe pattern for belief propagation.

  ## Features

  - **Publication**: Any level can publish beliefs and observations
  - **Subscription**: Levels subscribe to specific belief types or levels
  - **History**: Complete history maintained for forensic replay
  - **Querying**: Rich query capabilities for belief retrieval

  ## Architecture

  Uses a GenServer to maintain state and handle concurrent access from
  multiple nabla processing levels.
  """

  use GenServer

  alias PrismaticNabla.Types.Belief

  @type entry :: %{
          id: String.t(),
          level: non_neg_integer() | :infinity,
          type: atom(),
          content: term(),
          confidence: float(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type subscription :: %{
          subscriber: pid() | atom(),
          filter: filter_spec(),
          callback: (entry() -> :ok)
        }

  @type filter_spec :: %{
          levels: [non_neg_integer() | :infinity] | :all,
          types: [atom()] | :all,
          min_confidence: float()
        }

  @type query :: %{
          levels: [non_neg_integer() | :infinity] | :all,
          types: [atom()] | :all,
          min_confidence: float(),
          from_timestamp: DateTime.t() | nil,
          to_timestamp: DateTime.t() | nil,
          limit: non_neg_integer() | :unlimited
        }

  defstruct entries: %{},
            history: [],
            subscriptions: %{},
            entry_count: 0,
            max_history: 10_000

  @type t :: %__MODULE__{
          entries: %{String.t() => entry()},
          history: [entry()],
          subscriptions: %{reference() => subscription()},
          entry_count: non_neg_integer(),
          max_history: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the Blackboard GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Publishes an entry to the blackboard at a specific level.
  """
  @spec publish(GenServer.server(), non_neg_integer() | :infinity, atom(), term(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def publish(server \\ __MODULE__, level, type, content, opts \\ []) do
    GenServer.call(server, {:publish, level, type, content, opts}, 15_000)
  end

  @doc """
  Publishes a belief directly to the blackboard.
  """
  @spec publish_belief(GenServer.server(), Belief.t()) :: {:ok, String.t()} | {:error, term()}
  def publish_belief(server \\ __MODULE__, belief) do
    GenServer.call(server, {:publish_belief, belief}, 15_000)
  end

  @doc """
  Subscribes to blackboard updates matching the filter.
  """
  @spec subscribe(GenServer.server(), filter_spec(), function()) ::
          {:ok, reference()} | {:error, term()}
  def subscribe(server \\ __MODULE__, filter, callback) do
    GenServer.call(server, {:subscribe, self(), filter, callback}, 15_000)
  end

  @doc """
  Unsubscribes from blackboard updates.
  """
  @spec unsubscribe(GenServer.server(), reference()) :: :ok
  def unsubscribe(server \\ __MODULE__, ref) do
    GenServer.cast(server, {:unsubscribe, ref})
  end

  @doc """
  Queries the blackboard for entries matching criteria.
  """
  @spec query(GenServer.server(), query()) :: {:ok, [entry()]} | {:error, term()}
  def query(server \\ __MODULE__, query_spec) do
    GenServer.call(server, {:query, query_spec}, 15_000)
  end

  @doc """
  Gets all entries at a specific level.
  """
  @spec get_level_entries(GenServer.server(), non_neg_integer() | :infinity) :: [entry()]
  def get_level_entries(server \\ __MODULE__, level) do
    GenServer.call(server, {:get_level_entries, level}, 15_000)
  end

  @doc """
  Gets the complete history for replay.
  """
  @spec get_history(GenServer.server(), DateTime.t() | nil, DateTime.t() | nil) :: [entry()]
  def get_history(server \\ __MODULE__, from_timestamp \\ nil, to_timestamp \\ nil) do
    GenServer.call(server, {:get_history, from_timestamp, to_timestamp}, 15_000)
  end

  @doc """
  Clears all entries from the blackboard.
  """
  @spec clear(GenServer.server()) :: :ok
  def clear(server \\ __MODULE__) do
    GenServer.cast(server, :clear)
  end

  @doc """
  Gets current statistics.
  """
  @spec stats(GenServer.server()) :: map()
  def stats(server \\ __MODULE__) do
    GenServer.call(server, :stats, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      max_history: Keyword.get(opts, :max_history, 10_000)
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:publish, level, type, content, opts}, _from, state) do
    entry = create_entry(level, type, content, opts)
    new_state = add_entry(state, entry)
    notify_subscribers(new_state, entry)

    {:reply, {:ok, entry.id}, new_state}
  end

  @impl true
  def handle_call({:publish_belief, belief}, _from, state) do
    entry = %{
      id: belief.id,
      level: belief.level,
      type: :belief,
      content: belief,
      confidence: belief.confidence,
      timestamp: belief.timestamp,
      metadata: belief.metadata
    }

    new_state = add_entry(state, entry)
    notify_subscribers(new_state, entry)

    {:reply, {:ok, entry.id}, new_state}
  end

  @impl true
  def handle_call({:subscribe, subscriber, filter, callback}, _from, state) do
    ref = make_ref()

    subscription = %{
      subscriber: subscriber,
      filter: normalize_filter(filter),
      callback: callback
    }

    new_subscriptions = Map.put(state.subscriptions, ref, subscription)
    new_state = %{state | subscriptions: new_subscriptions}

    {:reply, {:ok, ref}, new_state}
  end

  @impl true
  def handle_call({:query, query_spec}, _from, state) do
    results = execute_query(state, normalize_query(query_spec))
    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call({:get_level_entries, level}, _from, state) do
    entries =
      state.entries
      |> Map.values()
      |> Enum.filter(&(&1.level == level))
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

    {:reply, entries, state}
  end

  @impl true
  def handle_call({:get_history, from_timestamp, to_timestamp}, _from, state) do
    history =
      state.history
      |> filter_by_time_range(from_timestamp, to_timestamp)
      |> Enum.reverse()

    {:reply, history, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      entry_count: state.entry_count,
      history_size: length(state.history),
      subscription_count: map_size(state.subscriptions),
      entries_by_level: count_by_level(state.entries),
      entries_by_type: count_by_type(state.entries)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:unsubscribe, ref}, state) do
    new_subscriptions = Map.delete(state.subscriptions, ref)
    {:noreply, %{state | subscriptions: new_subscriptions}}
  end

  @impl true
  def handle_cast(:clear, state) do
    {:noreply, %{state | entries: %{}, history: [], entry_count: 0}}
  end

  # Private functions

  defp create_entry(level, type, content, opts) do
    %{
      id: generate_id(),
      level: level,
      type: type,
      content: content,
      confidence: Keyword.get(opts, :confidence, 1.0),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  defp add_entry(state, entry) do
    new_entries = Map.put(state.entries, entry.id, entry)
    new_history = trim_history([entry | state.history], state.max_history)

    %{
      state
      | entries: new_entries,
        history: new_history,
        entry_count: state.entry_count + 1
    }
  end

  defp trim_history(history, max_size) when length(history) > max_size do
    Enum.take(history, max_size)
  end

  defp trim_history(history, _max_size), do: history

  defp notify_subscribers(state, entry) do
    Enum.each(state.subscriptions, fn {_ref, subscription} ->
      if matches_filter?(entry, subscription.filter) do
        try do
          subscription.callback.(entry)
        rescue
          _ -> :ok
        end
      end
    end)
  end

  defp matches_filter?(entry, filter) do
    matches_levels?(entry.level, filter.levels) and
      matches_types?(entry.type, filter.types) and
      entry.confidence >= filter.min_confidence
  end

  defp matches_levels?(_level, :all), do: true
  defp matches_levels?(level, levels), do: level in levels

  defp matches_types?(_type, :all), do: true
  defp matches_types?(type, types), do: type in types

  defp normalize_filter(filter) when is_map(filter) do
    %{
      levels: Map.get(filter, :levels, :all),
      types: Map.get(filter, :types, :all),
      min_confidence: Map.get(filter, :min_confidence, 0.0)
    }
  end

  defp normalize_query(query) when is_map(query) do
    %{
      levels: Map.get(query, :levels, :all),
      types: Map.get(query, :types, :all),
      min_confidence: Map.get(query, :min_confidence, 0.0),
      from_timestamp: Map.get(query, :from_timestamp),
      to_timestamp: Map.get(query, :to_timestamp),
      limit: Map.get(query, :limit, :unlimited)
    }
  end

  defp execute_query(state, query) do
    state.entries
    |> Map.values()
    |> Enum.filter(&query_matches?(&1, query))
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> apply_limit(query.limit)
  end

  defp query_matches?(entry, query) do
    matches_levels?(entry.level, query.levels) and
      matches_types?(entry.type, query.types) and
      entry.confidence >= query.min_confidence and
      in_time_range?(entry.timestamp, query.from_timestamp, query.to_timestamp)
  end

  defp in_time_range?(_timestamp, nil, nil), do: true

  defp in_time_range?(timestamp, from_ts, nil) do
    DateTime.compare(timestamp, from_ts) in [:gt, :eq]
  end

  defp in_time_range?(timestamp, nil, to_ts) do
    DateTime.compare(timestamp, to_ts) in [:lt, :eq]
  end

  defp in_time_range?(timestamp, from_ts, to_ts) do
    DateTime.compare(timestamp, from_ts) in [:gt, :eq] and
      DateTime.compare(timestamp, to_ts) in [:lt, :eq]
  end

  defp apply_limit(entries, :unlimited), do: entries
  defp apply_limit(entries, limit), do: Enum.take(entries, limit)

  defp filter_by_time_range(history, nil, nil), do: history

  defp filter_by_time_range(history, from_ts, to_ts) do
    Enum.filter(history, &in_time_range?(&1.timestamp, from_ts, to_ts))
  end

  defp count_by_level(entries) do
    entries
    |> Map.values()
    |> Enum.group_by(& &1.level)
    |> Map.new(fn {level, items} -> {level, length(items)} end)
  end

  defp count_by_type(entries) do
    entries
    |> Map.values()
    |> Enum.group_by(& &1.type)
    |> Map.new(fn {type, items} -> {type, length(items)} end)
  end

  defp generate_id do
    "bb-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
