defmodule PrismaticHydra.Pipeline.ProcessorTest do
  use ExUnit.Case

  alias PrismaticHydra.Change.Detector
  alias PrismaticHydra.Flow.Backpressure
  alias PrismaticHydra.Flow.DeadLetter
  alias PrismaticHydra.Pipeline.Processor

  setup do
    Detector.clear()
    DeadLetter.purge(max_age_hours: 0)
    Process.sleep(10)
    :ok
  end

  describe "process/1 with successful adapter" do
    test "returns success with change classification" do
      # Use a module that exports search/2
      message = build_message(
        adapter_module: PrismaticHydra.Pipeline.ProcessorTest.SuccessAdapter,
        adapter_key: "test_success",
        entity_key: "entity1",
        category: :test_processor
      )

      Backpressure.reset_circuit(:test_processor)

      result = Processor.process(message)

      assert {:ok, data} = result
      assert data.adapter_key == "test_success"
      assert data.entity_key == "entity1"
      assert data.classification == :new
      assert is_binary(data.fingerprint)
      assert is_integer(data.duration_ms)
    end

    test "classifies unchanged data as confirmed on second call" do
      message = build_message(
        adapter_module: PrismaticHydra.Pipeline.ProcessorTest.SuccessAdapter,
        adapter_key: "test_confirmed",
        entity_key: "entity_stable",
        category: :test_processor2
      )

      Backpressure.reset_circuit(:test_processor2)

      {:ok, _} = Processor.process(message)
      {:ok, result} = Processor.process(message)

      assert result.classification == :confirmed
    end
  end

  describe "process/1 with failing adapter" do
    test "records failure and returns error" do
      message = build_message(
        adapter_module: PrismaticHydra.Pipeline.ProcessorTest.FailAdapter,
        adapter_key: "test_fail",
        entity_key: "entity_fail",
        category: :test_fail_cat,
        attempt: 1,
        max_attempts: 3
      )

      Backpressure.reset_circuit(:test_fail_cat)

      result = Processor.process(message)
      assert {:error, :adapter_error, :simulated_failure} = result
    end

    test "dead-letters when max attempts exceeded" do
      message = build_message(
        adapter_module: PrismaticHydra.Pipeline.ProcessorTest.FailAdapter,
        adapter_key: "test_dl",
        entity_key: "entity_dl",
        category: :test_dl_cat,
        attempt: 3,
        max_attempts: 3
      )

      Backpressure.reset_circuit(:test_dl_cat)

      result = Processor.process(message)
      assert {:error, :dead_lettered, dl_id} = result
      assert is_binary(dl_id)

      # Verify it's in the dead letter queue
      {:ok, entry} = DeadLetter.get(dl_id)
      assert entry.adapter_key == "test_dl"
      assert entry.error == :simulated_failure
    end
  end

  describe "process/1 with circuit open" do
    test "returns circuit_open error" do
      category = :circuit_open_test

      # Open the circuit
      for _i <- 1..5 do
        Backpressure.record_failure(category, :error)
      end

      Process.sleep(50)

      message = build_message(
        adapter_module: PrismaticHydra.Pipeline.ProcessorTest.SuccessAdapter,
        adapter_key: "test_circuit",
        entity_key: "entity1",
        category: category
      )

      result = Processor.process(message)
      assert {:error, :circuit_open} = result
    end
  end

  # -- Test Helpers --

  defp build_message(opts) do
    %{
      adapter_key: Keyword.fetch!(opts, :adapter_key),
      adapter_module: Keyword.fetch!(opts, :adapter_module),
      category: Keyword.fetch!(opts, :category),
      entity_key: Keyword.fetch!(opts, :entity_key),
      operation: Keyword.get(opts, :operation, :search),
      params: Keyword.get(opts, :params, %{query: "test"}),
      priority: Keyword.get(opts, :priority, 5),
      scheduled_at: DateTime.utc_now(),
      attempt: Keyword.get(opts, :attempt, 1),
      max_attempts: Keyword.get(opts, :max_attempts, 3)
    }
  end

  # -- Test Adapter Modules --

  defmodule SuccessAdapter do
    @moduledoc false
    def search(_query, _opts) do
      {:ok, %{name: "Test Entity", status: "active", ico: "12345678"}}
    end
  end

  defmodule FailAdapter do
    @moduledoc false
    def search(_query, _opts) do
      {:error, :simulated_failure}
    end
  end
end
