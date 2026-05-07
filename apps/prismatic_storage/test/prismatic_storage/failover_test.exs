defmodule PrismaticStorage.FailoverTest do
  use ExUnit.Case, async: false

  alias PrismaticStorage.CircuitBreaker
  alias PrismaticStorage.Failover
  alias PrismaticStorage.Registry

  # Mock adapters for testing
  defmodule MockMeilisearchAdapter do
    defstruct [:status]

    def new(status \\ :ok), do: %__MODULE__{status: status}

    def search_operation(%__MODULE__{status: :ok}, _query) do
      {:ok, [%{id: 1, title: "Result from Meilisearch"}]}
    end

    def search_operation(%__MODULE__{status: :error}, _query) do
      {:error, :connection_refused}
    end
  end

  defmodule MockEtsAdapter do
    defstruct [:status]

    def new(status \\ :ok), do: %__MODULE__{status: status}

    def search_operation(%__MODULE__{status: :ok}, _query) do
      {:ok, [%{id: 2, title: "Fallback result from ETS"}]}
    end

    def search_operation(%__MODULE__{status: :error}, _query) do
      {:error, :ets_unavailable}
    end
  end

  defmodule MockKuzuDbAdapter do
    defstruct [:status]

    def new(status \\ :ok), do: %__MODULE__{status: status}

    def graph_query(%__MODULE__{status: :ok}, _query) do
      {:ok, [%{node: "User", id: 123}]}
    end

    def graph_query(%__MODULE__{status: :error}, _query) do
      {:error, :graph_db_down}
    end
  end

  defmodule MockEctoAdapter do
    defstruct [:status]

    def new(status \\ :ok), do: %__MODULE__{status: status}

    def graph_query(%__MODULE__{status: :ok}, _query) do
      {:ok, [%{table: "users", id: 456}]}
    end

    def graph_query(%__MODULE__{status: :error}, _query) do
      {:error, :database_error}
    end
  end

  setup do
    # Ensure Registry is running (may already be started by application)
    case Process.whereis(PrismaticStorage.Registry) do
      nil -> start_supervised!(PrismaticStorage.Registry)
      _pid -> :ok
    end

    # Install circuit breakers
    CircuitBreaker.install(:meilisearch)
    CircuitBreaker.install(:kuzudb)
    CircuitBreaker.install(:ets)
    CircuitBreaker.install(:ecto)

    # Reset all circuit breakers before each test
    CircuitBreaker.reset(:meilisearch)
    CircuitBreaker.reset(:kuzudb)
    CircuitBreaker.reset(:ets)
    CircuitBreaker.reset(:ecto)

    # Register mock adapters
    Registry.register(:meilisearch, MockMeilisearchAdapter.new(:ok))
    Registry.register(:ets, MockEtsAdapter.new(:ok))
    Registry.register(:kuzudb, MockKuzuDbAdapter.new(:ok))
    Registry.register(:ecto, MockEctoAdapter.new(:ok))

    on_exit(fn ->
      # Clean up
      Registry.unregister(:meilisearch)
      Registry.unregister(:ets)
      Registry.unregister(:kuzudb)
      Registry.unregister(:ecto)

      CircuitBreaker.remove(:meilisearch)
      CircuitBreaker.remove(:kuzudb)
      CircuitBreaker.remove(:ets)
      CircuitBreaker.remove(:ecto)
    end)

    :ok
  end

  describe "execute_with_failover/5" do
    test "uses primary adapter when circuit is closed and adapter succeeds" do
      assert {:ok, results, :primary} =
               Failover.execute_with_failover(
                 :search,
                 :meilisearch,
                 :ets,
                 :search_operation,
                 [%{query: "test"}]
               )

      assert [%{title: "Result from Meilisearch"}] = results
    end

    test "falls back to secondary adapter when primary adapter fails" do
      # Register failing primary adapter
      Registry.register(:meilisearch, MockMeilisearchAdapter.new(:error))

      assert {:ok, results, :fallback} =
               Failover.execute_with_failover(
                 :search,
                 :meilisearch,
                 :ets,
                 :search_operation,
                 [%{query: "test"}]
               )

      assert [%{title: "Fallback result from ETS"}] = results
    end

    test "uses fallback immediately when circuit breaker is open" do
      # Blow the circuit breaker
      CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)

      # Verify circuit is open
      assert :blown = CircuitBreaker.status(:meilisearch)

      # Failover should immediately use fallback
      assert {:ok, results, :fallback} =
               Failover.execute_with_failover(
                 :search,
                 :meilisearch,
                 :ets,
                 :search_operation,
                 [%{query: "test"}]
               )

      assert [%{title: "Fallback result from ETS"}] = results
    end

    test "returns error when both primary and fallback fail" do
      # Register failing adapters
      Registry.register(:meilisearch, MockMeilisearchAdapter.new(:error))
      Registry.register(:ets, MockEtsAdapter.new(:error))

      assert {:error, {:fallback_failed, :ets_unavailable}} =
               Failover.execute_with_failover(
                 :search,
                 :meilisearch,
                 :ets,
                 :search_operation,
                 [%{query: "test"}]
               )
    end

    test "handles graph database failover from KuzuDB to Ecto" do
      # Register failing KuzuDB
      Registry.register(:kuzudb, MockKuzuDbAdapter.new(:error))

      assert {:ok, results, :fallback} =
               Failover.execute_with_failover(
                 :graph,
                 :kuzudb,
                 :ecto,
                 :graph_query,
                 ["MATCH (n) RETURN n"]
               )

      assert [%{table: "users"}] = results
    end
  end

  describe "degraded_mode_status/0" do
    test "returns healthy when all circuits are closed" do
      assert %{
               search: :healthy,
               graph: :healthy,
               overall: :healthy
             } = Failover.degraded_mode_status()
    end

    test "returns degraded for search when meilisearch circuit is open" do
      # Blow meilisearch circuit
      Enum.each(1..6, fn _ ->
        CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      end)

      status = Failover.degraded_mode_status()
      assert status.search == :degraded
      assert status.overall == :degraded
    end

    test "returns degraded for graph when kuzudb circuit is open" do
      # Blow kuzudb circuit
      Enum.each(1..6, fn _ ->
        CircuitBreaker.call(:kuzudb, fn -> {:error, :fail} end)
      end)

      status = Failover.degraded_mode_status()
      assert status.graph == :degraded
      assert status.overall == :degraded
    end

    test "returns degraded overall when any service is degraded" do
      # Blow both circuits
      Enum.each(1..6, fn _ ->
        CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
        CircuitBreaker.call(:kuzudb, fn -> {:error, :fail} end)
      end)

      status = Failover.degraded_mode_status()
      assert status.search == :degraded
      assert status.graph == :degraded
      assert status.overall == :degraded
    end
  end

  describe "degraded_mode?/0" do
    test "returns false when system is healthy" do
      refute Failover.degraded_mode?()
    end

    test "returns true when any service is in degraded mode" do
      # Blow meilisearch circuit
      Enum.each(1..6, fn _ ->
        CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      end)

      assert Failover.degraded_mode?()
    end
  end

  describe "search/1" do
    test "performs search with automatic failover" do
      query = %{index: "users", query: "john"}

      assert {:ok, _results, :primary} = Failover.search(query)
    end

    test "falls back to ETS when Meilisearch fails" do
      # Register failing Meilisearch
      Registry.register(:meilisearch, MockMeilisearchAdapter.new(:error))

      query = %{index: "users", query: "john"}

      assert {:ok, results, :fallback} = Failover.search(query)
      assert [%{title: "Fallback result from ETS"}] = results
    end
  end

  describe "graph_query/1" do
    test "performs graph query with automatic failover" do
      query = "MATCH (n:User) RETURN n"

      assert {:ok, _results, :primary} = Failover.graph_query(query)
    end

    test "falls back to Ecto when KuzuDB fails" do
      # Register failing KuzuDB
      Registry.register(:kuzudb, MockKuzuDbAdapter.new(:error))

      query = "MATCH (n:User) RETURN n"

      assert {:ok, results, :fallback} = Failover.graph_query(query)
      assert [%{table: "users"}] = results
    end
  end

  describe "telemetry integration" do
    test "emits degraded_mode telemetry event when falling back" do
      # Capture telemetry events
      :telemetry.attach(
        "test-failover-telemetry",
        [:prismatic_storage, :failover, :degraded_mode],
        fn event, measurements, metadata, _ ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      # Register failing primary
      Registry.register(:meilisearch, MockMeilisearchAdapter.new(:error))

      # Execute with failover
      Failover.search(%{query: "test"})

      # Verify telemetry event
      assert_receive {:telemetry_event, [:prismatic_storage, :failover, :degraded_mode],
                      _measurements, metadata}

      assert metadata.operation_type == :search
      assert metadata.primary_adapter == :meilisearch
      assert metadata.fallback_adapter == :ets

      :telemetry.detach("test-failover-telemetry")
    end

    test "emits total_failure telemetry event when both adapters fail" do
      :telemetry.attach(
        "test-total-failure-telemetry",
        [:prismatic_storage, :failover, :total_failure],
        fn event, measurements, metadata, _ ->
          send(self(), {:total_failure_event, event, measurements, metadata})
        end,
        nil
      )

      # Register both adapters as failing
      Registry.register(:meilisearch, MockMeilisearchAdapter.new(:error))
      Registry.register(:ets, MockEtsAdapter.new(:error))

      # Execute with failover (should fail completely)
      Failover.search(%{query: "test"})

      # Verify telemetry event
      assert_receive {:total_failure_event, [:prismatic_storage, :failover, :total_failure],
                      _measurements, metadata}

      assert metadata.operation_type == :search
      assert metadata.fallback_adapter == :ets

      :telemetry.detach("test-total-failure-telemetry")
    end
  end

  describe "circuit breaker recovery" do
    test "automatically recovers to primary when circuit closes" do
      # Blow circuit
      Enum.each(1..6, fn _ ->
        CircuitBreaker.call(:meilisearch, fn -> {:error, :fail} end)
      end)

      # Verify circuit is open
      assert :blown = CircuitBreaker.status(:meilisearch)

      # Manually reset circuit (simulating recovery timeout)
      CircuitBreaker.reset(:meilisearch)

      # Verify circuit is closed
      assert :ok = CircuitBreaker.status(:meilisearch)

      # Should now use primary again
      assert {:ok, results, :primary} = Failover.search(%{query: "test"})
      assert [%{title: "Result from Meilisearch"}] = results
    end
  end
end
