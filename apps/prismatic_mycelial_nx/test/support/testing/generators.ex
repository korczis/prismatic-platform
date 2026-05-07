defmodule PrismaticMycelialNx.Testing.Generators do
  @moduledoc """
  StreamData generators for Mycelial NX testing.

  Provides comprehensive generators for:
  - Graph structures (nodes, edges, DAGs)
  - Cache entries and keys
  - Pipeline messages and events
  - Signal propagation data

  ## Usage

      use ExUnitProperties
      alias PrismaticMycelialNx.Testing.Generators, as: Gen

      property "DAG maintains acyclicity" do
        check all dag <- Gen.dag(min_nodes: 5, max_nodes: 20) do
          assert MycelialNx.Graph.DAG.acyclic?(dag)
        end
      end

  ## Generator Categories

  - **Graph**: `dag/1`, `node/1`, `edge/1`, `node_id/1`
  - **Cache**: `cache_entry/1`, `cache_key/1`, `cache_value/1`, `ttl/0`
  - **Pipeline**: `broadway_message/1`, `message_data/1`
  - **Signals**: `signal/1`, `propagation_domain/0`
  """

  use ExUnitProperties

  alias PrismaticMycelialNx.Graph.{DAG, Edge, Node}

  # ============================================================================
  # Graph Generators
  # ============================================================================

  @doc """
  Generates a random DAG with configurable size.

  ## Options

  - `:min_nodes` - Minimum nodes (default: 1)
  - `:max_nodes` - Maximum nodes (default: 50)
  - `:edge_probability` - Probability of edge between valid pairs (default: 0.3)

  ## Examples

      check all dag <- Gen.dag(min_nodes: 5, max_nodes: 10) do
        assert DAG.node_count(dag) >= 5
        assert DAG.node_count(dag) <= 10
      end
  """
  @spec dag(keyword()) :: StreamData.t(DAG.t())
  def dag(opts \\ []) do
    min_nodes = Keyword.get(opts, :min_nodes, 1)
    max_nodes = Keyword.get(opts, :max_nodes, 50)
    edge_prob = Keyword.get(opts, :edge_probability, 0.3)

    gen all(
          node_count <- integer(min_nodes..max_nodes),
          node_ids <- uniq_list_of(node_id(), length: node_count)
        ) do
      # Create nodes
      nodes = Enum.map(node_ids, &Node.new/1)

      # Create edges (only from lower to higher index to maintain DAG property)
      edges =
        for i <- 0..(length(node_ids) - 2),
            j <- (i + 1)..(length(node_ids) - 1),
            :rand.uniform() < edge_prob do
          Edge.new(Enum.at(node_ids, i), Enum.at(node_ids, j))
        end

      # Build DAG
      dag = DAG.new()

      dag =
        Enum.reduce(nodes, dag, fn node, acc ->
          case DAG.add_node(acc, node) do
            {:ok, new_dag} -> new_dag
            _ -> acc
          end
        end)

      Enum.reduce(edges, dag, fn edge, acc ->
        case DAG.add_edge(acc, edge.source, edge.target) do
          {:ok, new_dag} -> new_dag
          _ -> acc
        end
      end)
    end
  end

  @doc """
  Generates a random graph node.

  ## Options

  - `:prefix` - ID prefix (default: "node")
  - `:max_deps` - Maximum dependencies (default: 5)

  ## Examples

      check all node <- Gen.node(prefix: "task") do
        assert String.starts_with?(node.id, "task")
      end
  """
  @spec node(keyword()) :: StreamData.t(Node.t())
  def node(opts \\ []) do
    gen all(
          id <- node_id(opts),
          metadata <- node_metadata()
        ) do
      Node.new(id, metadata: metadata)
    end
  end

  @doc """
  Generates a random edge.

  ## Examples

      check all edge <- Gen.edge() do
        assert edge.source != edge.target
      end
  """
  @spec edge(keyword()) :: StreamData.t(Edge.t())
  def edge(opts \\ []) do
    gen all(
          source <- node_id(opts),
          target <- node_id(opts),
          weight <- float(min: 0.1, max: 10.0),
          metadata <- edge_metadata()
        ) do
      if source != target do
        Edge.new(source, target, weight: weight, metadata: metadata)
      else
        Edge.new(source, "#{target}-2", weight: weight, metadata: metadata)
      end
    end
  end

  @doc """
  Generates a valid node ID.

  ## Options

  - `:prefix` - ID prefix (default: "node")

  ## Examples

      check all id <- Gen.node_id(prefix: "task") do
        assert String.starts_with?(id, "task-")
      end
  """
  @spec node_id(keyword()) :: StreamData.t(String.t())
  def node_id(opts \\ []) do
    prefix = Keyword.get(opts, :prefix, "node")

    gen all(suffix <- string(:alphanumeric, min_length: 4, max_length: 8)) do
      "#{prefix}-#{suffix}"
    end
  end

  @doc """
  Generates node metadata.
  """
  @spec node_metadata() :: StreamData.t(map())
  def node_metadata do
    fixed_map(%{
      priority: member_of([:low, :normal, :high, :critical]),
      domain: domain(),
      created_at: constant(DateTime.utc_now() |> DateTime.truncate(:second)),
      tags: list_of(atom(:alphanumeric), max_length: 5)
    })
  end

  defp edge_metadata do
    fixed_map(%{
      type: member_of([:dependency, :reference, :flow]),
      critical: boolean()
    })
  end

  # ============================================================================
  # Cache Generators
  # ============================================================================

  @doc """
  Generates a cache entry.

  ## Examples

      check all entry <- Gen.cache_entry() do
        assert is_map(entry)
        assert Map.has_key?(entry, :key)
        assert Map.has_key?(entry, :value)
      end
  """
  @spec cache_entry(keyword()) :: StreamData.t(map())
  def cache_entry(_opts \\ []) do
    gen all(
          key <- cache_key(),
          value <- cache_value(),
          ttl <- ttl(),
          metadata <- cache_metadata()
        ) do
      %{
        key: key,
        value: value,
        ttl: ttl,
        metadata: metadata,
        inserted_at: System.monotonic_time(:millisecond)
      }
    end
  end

  @doc """
  Generates a cache key.

  ## Examples

      check all key <- Gen.cache_key() do
        assert is_binary(key)
        assert String.contains?(key, ":")
      end
  """
  @spec cache_key() :: StreamData.t(String.t())
  def cache_key do
    gen all(
          parts <-
            list_of(string(:alphanumeric, min_length: 2, max_length: 8),
              min_length: 1,
              max_length: 4
            )
        ) do
      Enum.join(parts, ":")
    end
  end

  @doc """
  Generates a cache value.
  """
  @spec cache_value() :: StreamData.t(term())
  def cache_value do
    one_of([
      integer(),
      float(),
      string(:printable, max_length: 100),
      list_of(integer(), max_length: 10),
      fixed_map(%{data: string(:printable, max_length: 50), count: integer()})
    ])
  end

  @doc """
  Generates TTL values.
  """
  @spec ttl() :: StreamData.t(non_neg_integer() | :infinity)
  def ttl do
    one_of([
      constant(:infinity),
      integer(1000..3_600_000)
    ])
  end

  defp cache_metadata do
    fixed_map(%{
      source: member_of([:computation, :lookup, :external]),
      version: integer(1..100)
    })
  end

  # ============================================================================
  # Pipeline Generators
  # ============================================================================

  @doc """
  Generates message data for Broadway/Flow.

  ## Options

  - `:domain` - Specific domain (default: random)

  ## Examples

      check all data <- Gen.message_data(domain: :osint) do
        assert data.domain == :osint
      end
  """
  @spec message_data(keyword()) :: StreamData.t(map())
  def message_data(opts \\ []) do
    specified_domain = Keyword.get(opts, :domain)

    gen all(
          id <- string(:alphanumeric, min_length: 8, max_length: 16),
          payload <- map_of(atom(:alphanumeric), string(:printable, max_length: 20), max_length: 5),
          d <- domain()
        ) do
      %{
        id: id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        payload: payload,
        domain: specified_domain || d
      }
    end
  end

  @doc """
  Generates a batch of messages.

  ## Options

  - `:min_size` - Minimum batch size (default: 1)
  - `:max_size` - Maximum batch size (default: 50)
  """
  @spec message_batch(keyword()) :: StreamData.t([map()])
  def message_batch(opts \\ []) do
    min_size = Keyword.get(opts, :min_size, 1)
    max_size = Keyword.get(opts, :max_size, 50)

    list_of(message_data(opts), min_length: min_size, max_length: max_size)
  end

  # ============================================================================
  # Signal Generators
  # ============================================================================

  @doc """
  Generates a propagation signal.

  ## Examples

      check all signal <- Gen.signal() do
        assert signal.strength >= 0.0
        assert signal.strength <= 1.0
      end
  """
  @spec signal(keyword()) :: StreamData.t(map())
  def signal(opts \\ []) do
    gen all(
          type <- signal_type(),
          strength <- float(min: 0.0, max: 1.0),
          source <- node_id(opts),
          targets <- list_of(node_id(opts), min_length: 1, max_length: 10),
          metadata <- signal_metadata()
        ) do
      %{
        type: type,
        strength: strength,
        source: source,
        targets: Enum.uniq(targets),
        metadata: metadata,
        emitted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  @doc """
  Generates a signal type.
  """
  @spec signal_type() :: StreamData.t(atom())
  def signal_type do
    member_of([
      :growth_opportunity,
      :nutrient_flow,
      :contamination_warning,
      :network_sync,
      :pattern_emergence
    ])
  end

  @doc """
  Generates a domain.
  """
  @spec domain() :: StreamData.t(atom())
  def domain do
    member_of([:osint, :nabla, :catch, :societies, :mycelium])
  end

  defp signal_metadata do
    fixed_map(%{
      ttl: integer(1000..60_000),
      hops: integer(0..10),
      origin_domain: domain()
    })
  end

  # ============================================================================
  # Composite Generators
  # ============================================================================

  @doc """
  Generates a complete test scenario with DAG, changes, and expected affected.

  Useful for property testing affected analysis.
  """
  @spec affected_scenario(keyword()) :: StreamData.t(map())
  def affected_scenario(opts \\ []) do
    gen all(
          test_dag <- dag(opts),
          change_count <- integer(1..5)
        ) do
      # Get random nodes from DAG
      all_nodes = DAG.nodes(test_dag) |> Enum.map(& &1.id)

      changed =
        all_nodes
        |> Enum.take_random(min(change_count, length(all_nodes)))
        |> MapSet.new()

      %{
        dag: test_dag,
        changed: changed,
        node_count: length(all_nodes)
      }
    end
  end

  @doc """
  Generates a cache operation scenario.
  """
  @spec cache_scenario() :: StreamData.t(map())
  def cache_scenario do
    gen all(
          entries <- list_of(cache_entry(), min_length: 1, max_length: 100),
          ops <- list_of(cache_operation(), min_length: 1, max_length: 50)
        ) do
      %{
        initial_entries: entries,
        operations: ops
      }
    end
  end

  defp cache_operation do
    one_of([
      tuple({constant(:get), cache_key()}),
      tuple({constant(:put), cache_key(), cache_value()}),
      tuple({constant(:delete), cache_key()}),
      constant({:clear})
    ])
  end
end
