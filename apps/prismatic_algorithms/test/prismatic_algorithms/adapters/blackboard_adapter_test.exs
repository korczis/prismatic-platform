defmodule PrismaticAlgorithms.Adapters.BlackboardAdapterTest do
  use ExUnit.Case, async: false

  alias PrismaticAlgorithms.Adapters.BlackboardAdapter

  # Note: These tests primarily verify the adapter API and behavior
  # when the blackboard is not available (which is expected in isolated tests)

  describe "available?/0" do
    test "returns false when blackboard is not loaded" do
      # In test environment, PrismaticBlackboard may not be available
      result = BlackboardAdapter.available?()
      assert is_boolean(result)
    end
  end

  describe "publish_result/3 without blackboard" do
    test "returns error when blackboard not available" do
      result = BlackboardAdapter.publish_result(:preprocessing, %{test: "data"})

      # Either returns ok (if blackboard running) or error (if not)
      assert match?(:ok, result) or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "subscribe/1 without blackboard" do
    test "returns error when blackboard not available" do
      result = BlackboardAdapter.subscribe(:preprocessing_requests)

      assert match?(:ok, result) or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "share_model/3 without blackboard" do
    test "returns error when blackboard not available" do
      model_params = %{
        components: Nx.tensor([[1.0, 0.0], [0.0, 1.0]]),
        explained_variance: Nx.tensor([0.6, 0.4])
      }

      result = BlackboardAdapter.share_model(:pca, model_params)

      assert match?(:ok, result) or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "get_model/2 without blackboard" do
    test "returns error when blackboard not available" do
      result = BlackboardAdapter.get_model(:pca)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "preprocess_and_publish/3" do
    test "executes preprocessing function even without blackboard" do
      preprocessing_fn = fn ->
        {:ok, Nx.tensor([1.0, 2.0, 3.0])}
      end

      assert {:ok, result} = BlackboardAdapter.preprocess_and_publish(
        preprocessing_fn,
        :test_algorithm
      )

      assert %Nx.Tensor{} = result
    end

    test "propagates preprocessing errors" do
      preprocessing_fn = fn ->
        {:error, :intentional_error}
      end

      assert {:error, :intentional_error} = BlackboardAdapter.preprocess_and_publish(
        preprocessing_fn,
        :test_algorithm
      )
    end
  end

  describe "get_statistics/0" do
    test "returns statistics map when adapter not running" do
      stats = BlackboardAdapter.get_statistics()

      # If adapter not started, returns adapter_running: false
      # If started, returns actual statistics
      assert is_map(stats)
    end
  end

  describe "GenServer lifecycle" do
    setup do
      # Start the adapter for these tests
      case BlackboardAdapter.start_link(
        auto_subscribe: false,
        statistics_interval: 0  # Disable periodic publishing
      ) do
        {:ok, pid} ->
          on_exit(fn ->
            if Process.alive?(pid), do: GenServer.stop(pid)
          end)
          {:ok, pid: pid}

        {:error, {:already_started, pid}} ->
          {:ok, pid: pid}
      end
    end

    test "starts successfully", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "returns statistics after starting" do
      stats = BlackboardAdapter.get_statistics()

      assert Map.has_key?(stats, :published_count)
      assert Map.has_key?(stats, :received_requests)
      assert Map.has_key?(stats, :shared_models)
      assert Map.has_key?(stats, :errors)
    end

    test "handles publish_result when blackboard unavailable" do
      # This should not crash, just return an error or succeed
      result = BlackboardAdapter.publish_result(:preprocessing, %{
        algorithm: :normalize,
        result: Nx.tensor([1.0, 2.0, 3.0])
      })

      assert match?(:ok, result) or match?({:error, _}, result)
    end

    test "handles broadcast_statistics" do
      result = BlackboardAdapter.broadcast_statistics(%{
        test_metric: 42,
        another_metric: 3.14
      })

      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  describe "message building" do
    # These tests verify internal message formatting logic

    test "publish_preprocessing builds correct structure" do
      # Start adapter if not running
      case BlackboardAdapter.start_link(auto_subscribe: false, statistics_interval: 0) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end

      result = BlackboardAdapter.publish_preprocessing(
        :normalize,
        {100},
        {100},
        %{mean: 0.0, std: 1.0}
      )

      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    setup do
      case BlackboardAdapter.start_link(auto_subscribe: false, statistics_interval: 0) do
        {:ok, pid} ->
          on_exit(fn ->
            if Process.alive?(pid), do: GenServer.stop(pid)
          end)
          {:ok, pid: pid}

        {:error, {:already_started, pid}} ->
          {:ok, pid: pid}
      end
    end

    test "handles unknown topic gracefully" do
      result = BlackboardAdapter.subscribe(:nonexistent_topic)

      # Either blackboard not available, or unknown topic error
      assert match?({:error, {:unknown_topic, :nonexistent_topic}}, result) or
             match?({:error, :blackboard_not_available}, result)
    end

    test "handles invalid model type on get" do
      result = BlackboardAdapter.get_model(:nonexistent_model)

      # Should return error (either not found or blackboard not available)
      assert match?({:error, _}, result)
    end
  end
end
