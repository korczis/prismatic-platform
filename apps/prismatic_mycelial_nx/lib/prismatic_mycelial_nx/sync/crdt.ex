defmodule PrismaticMycelialNx.Sync.CRDT do
  @moduledoc """
  Conflict-free Replicated Data Types (CRDTs) for mycelial synchronization.

  Provides automatically-convergent data structures that guarantee eventual
  consistency without coordination between nodes.

  ## Implemented CRDTs

  - **GCounter**: Grow-only counter (increment only)
  - **PNCounter**: Positive-negative counter (increment/decrement)
  - **GSet**: Grow-only set (add only)
  - **ORSet**: Observed-remove set (add/remove with causality)
  - **LWWRegister**: Last-writer-wins register
  - **MVRegister**: Multi-value register (preserves concurrent writes)

  ## Architecture

  ```
  +================================================================================+
  |                           CRDT LAYER                                           |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  COUNTERS         |    |  SETS               |    |  REGISTERS           |  |
  |  |  - GCounter       |    |  - GSet             |    |  - LWWRegister       |  |
  |  |  - PNCounter      |    |  - ORSet            |    |  - MVRegister        |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  MERGE SEMANTICS  |    |  VECTOR CLOCKS      |    |  SERIALIZATION       |  |
  |  |  - Join-semilat.  |    |  - Causality        |    |  - Binary            |  |
  |  |  - Monotonic      |    |  - Ordering         |    |  - JSON              |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  +================================================================================+
  ```

  ## Usage

      # Grow-only counter
      counter = CRDT.GCounter.new("node-1")
      counter = CRDT.GCounter.increment(counter, 5)
      merged = CRDT.GCounter.merge(counter, remote_counter)
      CRDT.GCounter.value(merged)

      # Observed-remove set
      set = CRDT.ORSet.new("node-1")
      set = CRDT.ORSet.add(set, "item-1")
      set = CRDT.ORSet.remove(set, "item-1")
      merged = CRDT.ORSet.merge(set, remote_set)

  ## Performance

  | CRDT | Merge | Value | Space |
  |------|-------|-------|-------|
  | GCounter | O(n) | O(n) | O(n) |
  | PNCounter | O(n) | O(n) | O(2n) |
  | GSet | O(m) | O(1) | O(m) |
  | ORSet | O(m*n) | O(m) | O(m*n) |
  | LWWRegister | O(1) | O(1) | O(1) |
  | MVRegister | O(m) | O(m) | O(m) |

  Where n = nodes, m = elements
  """

  @type node_id :: String.t()
  @type timestamp :: integer()

  # ============================================================================
  # Behaviour Definition
  # ============================================================================

  @doc """
  Behaviour for all CRDT implementations.
  """
  @callback new(node_id()) :: struct()
  @callback merge(struct(), struct()) :: struct()
  @callback value(struct()) :: term()
  @callback encode(struct()) :: binary()
  @callback decode(binary(), node_id()) :: {:ok, struct()} | {:error, term()}

  # ============================================================================
  # GCounter - Grow-only Counter
  # ============================================================================

  defmodule GCounter do
    @moduledoc """
    Grow-only counter CRDT.

    Can only be incremented, guarantees convergence through max-merge.

    ## Examples

        counter = GCounter.new("node-1")
        counter = GCounter.increment(counter, 5)
        GCounter.value(counter)
        # => 5

        # Merge with remote
        merged = GCounter.merge(local, remote)
    """

    @behaviour PrismaticMycelialNx.Sync.CRDT

    @enforce_keys [:node_id, :counters]
    defstruct [:node_id, :counters]

    @type t :: %__MODULE__{
            node_id: String.t(),
            counters: %{String.t() => non_neg_integer()}
          }

    @impl true
    @spec new(String.t()) :: t()
    def new(node_id) do
      %__MODULE__{
        node_id: to_string(node_id),
        counters: %{to_string(node_id) => 0}
      }
    end

    @doc """
    Increments the counter by the given amount (default 1).

    ## Examples

        counter = GCounter.increment(counter)
        counter = GCounter.increment(counter, 10)
    """
    @spec increment(t(), non_neg_integer()) :: t()
    def increment(%__MODULE__{node_id: node_id, counters: counters} = gc, amount \\ 1)
        when amount >= 0 do
      new_val = Map.get(counters, node_id, 0) + amount
      %{gc | counters: Map.put(counters, node_id, new_val)}
    end

    @impl true
    @spec merge(t(), t()) :: t()
    def merge(%__MODULE__{node_id: node_id, counters: c1}, %__MODULE__{counters: c2}) do
      all_keys = MapSet.union(MapSet.new(Map.keys(c1)), MapSet.new(Map.keys(c2)))

      merged =
        Enum.reduce(all_keys, %{}, fn key, acc ->
          Map.put(acc, key, max(Map.get(c1, key, 0), Map.get(c2, key, 0)))
        end)

      %__MODULE__{node_id: node_id, counters: merged}
    end

    @impl true
    @spec value(t()) :: non_neg_integer()
    def value(%__MODULE__{counters: counters}) do
      counters |> Map.values() |> Enum.sum()
    end

    @impl true
    @spec encode(t()) :: binary()
    def encode(%__MODULE__{counters: counters}) do
      :erlang.term_to_binary({:gcounter, 1, counters})
    end

    @impl true
    @spec decode(binary(), String.t()) :: {:ok, t()} | {:error, term()}
    def decode(binary, node_id) do
      case :erlang.binary_to_term(binary, [:safe]) do
        {:gcounter, 1, counters} ->
          {:ok, %__MODULE__{node_id: to_string(node_id), counters: counters}}

        _ ->
          {:error, :invalid_format}
      end
    rescue
      _ -> {:error, :decode_failed}
    end
  end

  # ============================================================================
  # PNCounter - Positive-Negative Counter
  # ============================================================================

  defmodule PNCounter do
    @moduledoc """
    Positive-negative counter CRDT.

    Can be incremented and decremented while maintaining convergence.

    ## Examples

        counter = PNCounter.new("node-1")
        counter = PNCounter.increment(counter, 10)
        counter = PNCounter.decrement(counter, 3)
        PNCounter.value(counter)
        # => 7
    """

    @behaviour PrismaticMycelialNx.Sync.CRDT

    @enforce_keys [:node_id, :positive, :negative]
    defstruct [:node_id, :positive, :negative]

    @type t :: %__MODULE__{
            node_id: String.t(),
            positive: %{String.t() => non_neg_integer()},
            negative: %{String.t() => non_neg_integer()}
          }

    @impl true
    @spec new(String.t()) :: t()
    def new(node_id) do
      nid = to_string(node_id)

      %__MODULE__{
        node_id: nid,
        positive: %{nid => 0},
        negative: %{nid => 0}
      }
    end

    @doc """
    Increments the counter.
    """
    @spec increment(t(), non_neg_integer()) :: t()
    def increment(%__MODULE__{node_id: node_id, positive: pos} = pn, amount \\ 1)
        when amount >= 0 do
      new_val = Map.get(pos, node_id, 0) + amount
      %{pn | positive: Map.put(pos, node_id, new_val)}
    end

    @doc """
    Decrements the counter.
    """
    @spec decrement(t(), non_neg_integer()) :: t()
    def decrement(%__MODULE__{node_id: node_id, negative: neg} = pn, amount \\ 1)
        when amount >= 0 do
      new_val = Map.get(neg, node_id, 0) + amount
      %{pn | negative: Map.put(neg, node_id, new_val)}
    end

    @impl true
    @spec merge(t(), t()) :: t()
    def merge(%__MODULE__{node_id: node_id, positive: p1, negative: n1}, %__MODULE__{
          positive: p2,
          negative: n2
        }) do
      %__MODULE__{
        node_id: node_id,
        positive: merge_maps(p1, p2),
        negative: merge_maps(n1, n2)
      }
    end

    @impl true
    @spec value(t()) :: integer()
    def value(%__MODULE__{positive: pos, negative: neg}) do
      pos_sum = pos |> Map.values() |> Enum.sum()
      neg_sum = neg |> Map.values() |> Enum.sum()
      pos_sum - neg_sum
    end

    @impl true
    @spec encode(t()) :: binary()
    def encode(%__MODULE__{positive: pos, negative: neg}) do
      :erlang.term_to_binary({:pncounter, 1, pos, neg})
    end

    @impl true
    @spec decode(binary(), String.t()) :: {:ok, t()} | {:error, term()}
    def decode(binary, node_id) do
      case :erlang.binary_to_term(binary, [:safe]) do
        {:pncounter, 1, pos, neg} ->
          {:ok, %__MODULE__{node_id: to_string(node_id), positive: pos, negative: neg}}

        _ ->
          {:error, :invalid_format}
      end
    rescue
      _ -> {:error, :decode_failed}
    end

    defp merge_maps(m1, m2) do
      all_keys = MapSet.union(MapSet.new(Map.keys(m1)), MapSet.new(Map.keys(m2)))

      Enum.reduce(all_keys, %{}, fn key, acc ->
        Map.put(acc, key, max(Map.get(m1, key, 0), Map.get(m2, key, 0)))
      end)
    end
  end

  # ============================================================================
  # GSet - Grow-only Set
  # ============================================================================

  defmodule GSet do
    @moduledoc """
    Grow-only set CRDT.

    Elements can only be added, never removed.

    ## Examples

        set = GSet.new("node-1")
        set = GSet.add(set, "item-1")
        GSet.member?(set, "item-1")
        # => true
    """

    @behaviour PrismaticMycelialNx.Sync.CRDT

    @enforce_keys [:node_id, :elements]
    defstruct [:node_id, :elements]

    @type t :: %__MODULE__{
            node_id: String.t(),
            elements: MapSet.t()
          }

    @impl true
    @spec new(String.t()) :: t()
    def new(node_id) do
      %__MODULE__{
        node_id: to_string(node_id),
        elements: MapSet.new()
      }
    end

    @doc """
    Adds an element to the set.
    """
    @spec add(t(), term()) :: t()
    def add(%__MODULE__{elements: elements} = gs, element) do
      %{gs | elements: MapSet.put(elements, element)}
    end

    @doc """
    Checks if an element is in the set.
    """
    @spec member?(t(), term()) :: boolean()
    def member?(%__MODULE__{elements: elements}, element) do
      MapSet.member?(elements, element)
    end

    @impl true
    @spec merge(t(), t()) :: t()
    def merge(%__MODULE__{node_id: node_id, elements: e1}, %__MODULE__{elements: e2}) do
      %__MODULE__{node_id: node_id, elements: MapSet.union(e1, e2)}
    end

    @impl true
    @spec value(t()) :: MapSet.t()
    def value(%__MODULE__{elements: elements}), do: elements

    @doc """
    Returns the number of elements.
    """
    @spec size(t()) :: non_neg_integer()
    def size(%__MODULE__{elements: elements}) do
      MapSet.size(elements)
    end

    @impl true
    @spec encode(t()) :: binary()
    def encode(%__MODULE__{elements: elements}) do
      :erlang.term_to_binary({:gset, 1, MapSet.to_list(elements)})
    end

    @impl true
    @spec decode(binary(), String.t()) :: {:ok, t()} | {:error, term()}
    def decode(binary, node_id) do
      case :erlang.binary_to_term(binary, [:safe]) do
        {:gset, 1, list} ->
          {:ok, %__MODULE__{node_id: to_string(node_id), elements: MapSet.new(list)}}

        _ ->
          {:error, :invalid_format}
      end
    rescue
      _ -> {:error, :decode_failed}
    end
  end

  # ============================================================================
  # ORSet - Observed-Remove Set
  # ============================================================================

  defmodule ORSet do
    @moduledoc """
    Observed-remove set CRDT.

    Supports both add and remove operations with proper causality tracking.
    Uses unique tags to track additions and handle concurrent add/remove.

    ## Examples

        set = ORSet.new("node-1")
        set = ORSet.add(set, "item-1")
        set = ORSet.remove(set, "item-1")
        ORSet.member?(set, "item-1")
        # => false
    """

    @behaviour PrismaticMycelialNx.Sync.CRDT

    @enforce_keys [:node_id, :entries, :tombstones, :counter]
    defstruct [:node_id, :entries, :tombstones, :counter]

    @type tag :: {String.t(), non_neg_integer()}
    @type t :: %__MODULE__{
            node_id: String.t(),
            entries: %{term() => MapSet.t(tag())},
            tombstones: MapSet.t(tag()),
            counter: non_neg_integer()
          }

    @impl true
    @spec new(String.t()) :: t()
    def new(node_id) do
      %__MODULE__{
        node_id: to_string(node_id),
        entries: %{},
        tombstones: MapSet.new(),
        counter: 0
      }
    end

    @doc """
    Adds an element to the set.
    """
    @spec add(t(), term()) :: t()
    def add(%__MODULE__{node_id: node_id, entries: entries, counter: counter} = orset, element) do
      tag = {node_id, counter + 1}

      existing_tags = Map.get(entries, element, MapSet.new())
      new_tags = MapSet.put(existing_tags, tag)

      %{orset | entries: Map.put(entries, element, new_tags), counter: counter + 1}
    end

    @doc """
    Removes an element from the set.

    Only removes currently observed tags, allowing concurrent adds to survive.
    """
    @spec remove(t(), term()) :: t()
    def remove(%__MODULE__{entries: entries, tombstones: tombstones} = orset, element) do
      case Map.get(entries, element) do
        nil ->
          orset

        tags ->
          # Add all current tags to tombstones
          new_tombstones = MapSet.union(tombstones, tags)
          # Remove from entries
          new_entries = Map.delete(entries, element)
          %{orset | entries: new_entries, tombstones: new_tombstones}
      end
    end

    @doc """
    Checks if an element is in the set.
    """
    @spec member?(t(), term()) :: boolean()
    def member?(%__MODULE__{entries: entries, tombstones: tombstones}, element) do
      case Map.get(entries, element) do
        nil ->
          false

        tags ->
          # Element is present if any tag is not tombstoned
          live_tags = MapSet.difference(tags, tombstones)
          MapSet.size(live_tags) > 0
      end
    end

    @impl true
    @spec merge(t(), t()) :: t()
    def merge(
          %__MODULE__{node_id: node_id, entries: e1, tombstones: t1, counter: c1},
          %__MODULE__{entries: e2, tombstones: t2, counter: c2}
        ) do
      # Union all tombstones
      merged_tombstones = MapSet.union(t1, t2)

      # Merge entries by unioning tags
      all_elements = MapSet.union(MapSet.new(Map.keys(e1)), MapSet.new(Map.keys(e2)))

      merged_entries =
        Enum.reduce(all_elements, %{}, fn element, acc ->
          tags1 = Map.get(e1, element, MapSet.new())
          tags2 = Map.get(e2, element, MapSet.new())
          merged_tags = MapSet.union(tags1, tags2)

          # Filter out tombstoned tags
          live_tags = MapSet.difference(merged_tags, merged_tombstones)

          if MapSet.size(live_tags) > 0 do
            Map.put(acc, element, live_tags)
          else
            acc
          end
        end)

      %__MODULE__{
        node_id: node_id,
        entries: merged_entries,
        tombstones: merged_tombstones,
        counter: max(c1, c2)
      }
    end

    @impl true
    @spec value(t()) :: MapSet.t()
    def value(%__MODULE__{entries: entries, tombstones: tombstones}) do
      entries
      |> Enum.filter(fn {_elem, tags} ->
        live_tags = MapSet.difference(tags, tombstones)
        MapSet.size(live_tags) > 0
      end)
      |> Enum.map(fn {elem, _tags} -> elem end)
      |> MapSet.new()
    end

    @doc """
    Returns the number of elements.
    """
    @spec size(t()) :: non_neg_integer()
    def size(orset) do
      orset |> value() |> MapSet.size()
    end

    @impl true
    @spec encode(t()) :: binary()
    def encode(%__MODULE__{entries: entries, tombstones: tombstones, counter: counter}) do
      entries_list =
        Enum.map(entries, fn {elem, tags} -> {elem, MapSet.to_list(tags)} end)

      :erlang.term_to_binary(
        {:orset, 1, entries_list, MapSet.to_list(tombstones), counter}
      )
    end

    @impl true
    @spec decode(binary(), String.t()) :: {:ok, t()} | {:error, term()}
    def decode(binary, node_id) do
      case :erlang.binary_to_term(binary, [:safe]) do
        {:orset, 1, entries_list, tombstones_list, counter} ->
          entries =
            Enum.reduce(entries_list, %{}, fn {elem, tags_list}, acc ->
              Map.put(acc, elem, MapSet.new(tags_list))
            end)

          {:ok,
           %__MODULE__{
             node_id: to_string(node_id),
             entries: entries,
             tombstones: MapSet.new(tombstones_list),
             counter: counter
           }}

        _ ->
          {:error, :invalid_format}
      end
    rescue
      _ -> {:error, :decode_failed}
    end
  end

  # ============================================================================
  # LWWRegister - Last-Writer-Wins Register
  # ============================================================================

  defmodule LWWRegister do
    @moduledoc """
    Last-writer-wins register CRDT.

    Stores a single value, conflicts resolved by timestamp.

    ## Examples

        reg = LWWRegister.new("node-1")
        reg = LWWRegister.set(reg, "value-1")
        LWWRegister.get(reg)
        # => "value-1"
    """

    @behaviour PrismaticMycelialNx.Sync.CRDT

    @enforce_keys [:node_id, :value, :timestamp]
    defstruct [:node_id, :value, :timestamp]

    @type t :: %__MODULE__{
            node_id: String.t(),
            value: term(),
            timestamp: integer()
          }

    @impl true
    @spec new(String.t()) :: t()
    def new(node_id) do
      %__MODULE__{
        node_id: to_string(node_id),
        value: nil,
        timestamp: 0
      }
    end

    @doc """
    Sets the register value.
    """
    @spec set(t(), term()) :: t()
    def set(%__MODULE__{} = reg, value) do
      %{reg | value: value, timestamp: System.os_time(:nanosecond)}
    end

    @doc """
    Sets the register with explicit timestamp.
    """
    @spec set_with_timestamp(t(), term(), integer()) :: t()
    def set_with_timestamp(%__MODULE__{} = reg, value, timestamp) do
      %{reg | value: value, timestamp: timestamp}
    end

    @doc """
    Gets the current value.
    """
    @spec get(t()) :: term()
    def get(%__MODULE__{value: value}), do: value

    @impl true
    @spec merge(t(), t()) :: t()
    def merge(%__MODULE__{timestamp: t1} = r1, %__MODULE__{timestamp: t2} = r2) do
      if t1 >= t2, do: r1, else: %{r1 | value: r2.value, timestamp: r2.timestamp}
    end

    @impl true
    @spec value(t()) :: term()
    def value(%__MODULE__{value: v}), do: v

    @impl true
    @spec encode(t()) :: binary()
    def encode(%__MODULE__{value: value, timestamp: timestamp}) do
      :erlang.term_to_binary({:lwwreg, 1, value, timestamp})
    end

    @impl true
    @spec decode(binary(), String.t()) :: {:ok, t()} | {:error, term()}
    def decode(binary, node_id) do
      case :erlang.binary_to_term(binary, [:safe]) do
        {:lwwreg, 1, value, timestamp} ->
          {:ok, %__MODULE__{node_id: to_string(node_id), value: value, timestamp: timestamp}}

        _ ->
          {:error, :invalid_format}
      end
    rescue
      _ -> {:error, :decode_failed}
    end
  end

  # ============================================================================
  # MVRegister - Multi-Value Register
  # ============================================================================

  defmodule MVRegister do
    @moduledoc """
    Multi-value register CRDT.

    Preserves concurrent writes until explicitly resolved.
    Uses vector clocks for causality tracking.

    ## Examples

        reg = MVRegister.new("node-1")
        reg = MVRegister.set(reg, "value-1")
        MVRegister.get(reg)
        # => ["value-1"]

        # Concurrent writes produce multiple values
        merged = MVRegister.merge(reg_a, reg_b)
        MVRegister.get(merged)
        # => ["value-a", "value-b"]
    """

    @behaviour PrismaticMycelialNx.Sync.CRDT

    alias PrismaticMycelialNx.Sync.VectorClock

    @enforce_keys [:node_id, :values, :clock]
    defstruct [:node_id, :values, :clock]

    @type entry :: {term(), VectorClock.t()}
    @type t :: %__MODULE__{
            node_id: String.t(),
            values: [entry()],
            clock: VectorClock.t()
          }

    @impl true
    @spec new(String.t()) :: t()
    def new(node_id) do
      nid = to_string(node_id)

      %__MODULE__{
        node_id: nid,
        values: [],
        clock: VectorClock.new(nid)
      }
    end

    @doc """
    Sets a new value, superseding causally-dominated values.
    """
    @spec set(t(), term()) :: t()
    def set(%__MODULE__{clock: clock} = reg, value) do
      new_clock = VectorClock.increment(clock)

      %{reg | values: [{value, new_clock}], clock: new_clock}
    end

    @doc """
    Gets all concurrent values.
    """
    @spec get(t()) :: [term()]
    def get(%__MODULE__{values: values}) do
      Enum.map(values, fn {v, _clock} -> v end)
    end

    @doc """
    Resolves multiple values to a single value using given function.
    """
    @spec resolve(t(), ([term()] -> term())) :: t()
    def resolve(%__MODULE__{values: values} = reg, resolver_fn) when is_function(resolver_fn, 1) do
      all_values = Enum.map(values, fn {v, _} -> v end)
      resolved_value = resolver_fn.(all_values)
      set(reg, resolved_value)
    end

    @impl true
    @spec merge(t(), t()) :: t()
    def merge(
          %__MODULE__{node_id: node_id, values: v1, clock: c1},
          %__MODULE__{values: v2, clock: c2}
        ) do
      # Keep values that are not dominated by any other value's clock
      all_values = v1 ++ v2

      surviving_values =
        Enum.filter(all_values, fn {_val, clock} ->
          # Keep if not strictly dominated by any other entry
          not Enum.any?(all_values, fn {_other_val, other_clock} ->
            clock != other_clock and VectorClock.happens_before?(clock, other_clock)
          end)
        end)

      # Deduplicate by value
      unique_values =
        surviving_values
        |> Enum.uniq_by(fn {val, _} -> val end)

      merged_clock = VectorClock.merge(c1, c2)

      %__MODULE__{
        node_id: node_id,
        values: unique_values,
        clock: merged_clock
      }
    end

    @impl true
    @spec value(t()) :: [term()]
    def value(reg), do: get(reg)

    @doc """
    Returns true if there are concurrent values (conflict).
    """
    @spec conflicted?(t()) :: boolean()
    def conflicted?(%__MODULE__{values: values}) do
      length(values) > 1
    end

    @impl true
    @spec encode(t()) :: binary()
    def encode(%__MODULE__{values: values, clock: clock}) do
      values_encoded =
        Enum.map(values, fn {val, vc} ->
          {val, VectorClock.encode(vc)}
        end)

      :erlang.term_to_binary({:mvreg, 1, values_encoded, VectorClock.encode(clock)})
    end

    @impl true
    @spec decode(binary(), String.t()) :: {:ok, t()} | {:error, term()}
    def decode(binary, node_id) do
      case :erlang.binary_to_term(binary, [:safe]) do
        {:mvreg, 1, values_encoded, clock_encoded} ->
          values =
            Enum.map(values_encoded, fn {val, vc_binary} ->
              {:ok, vc} = VectorClock.decode(vc_binary, node_id)
              {val, vc}
            end)

          {:ok, clock} = VectorClock.decode(clock_encoded, node_id)

          {:ok,
           %__MODULE__{
             node_id: to_string(node_id),
             values: values,
             clock: clock
           }}

        _ ->
          {:error, :invalid_format}
      end
    rescue
      _ -> {:error, :decode_failed}
    end
  end
end
