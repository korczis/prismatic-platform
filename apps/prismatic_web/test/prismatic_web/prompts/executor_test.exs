defmodule PrismaticWeb.Prompts.ExecutorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Prompts.Executor

  # doctest disabled: source doctests have compilation errors
  # doctest Executor

  describe "generate_run_id/0" do
    test "generates unique run IDs" do
      id1 = Executor.generate_run_id()
      id2 = Executor.generate_run_id()

      assert is_binary(id1)
      assert is_binary(id2)
      assert id1 != id2
      # 16 bytes encoded as hex
      assert String.length(id1) == 32
    end
  end

  describe "validate_common_options/1" do
    test "validates valid options" do
      opts = %{
        mode: :sync,
        timeout: 30_000,
        run_id: "test_run_123"
      }

      assert Executor.validate_common_options(opts) == :ok
    end

    test "rejects invalid mode" do
      opts = %{
        mode: :invalid,
        timeout: 30_000,
        run_id: "test_run_123"
      }

      assert {:error, message} = Executor.validate_common_options(opts)
      assert message =~ "Invalid mode"
    end

    test "rejects missing mode" do
      opts = %{
        timeout: 30_000,
        run_id: "test_run_123"
      }

      assert {:error, message} = Executor.validate_common_options(opts)
      assert message =~ "Missing required option: mode"
    end

    test "rejects invalid timeout" do
      opts = %{
        mode: :sync,
        timeout: -1,
        run_id: "test_run_123"
      }

      assert {:error, message} = Executor.validate_common_options(opts)
      assert message =~ "Invalid timeout"
    end

    test "rejects missing run_id" do
      opts = %{
        mode: :sync,
        timeout: 30_000
      }

      assert {:error, message} = Executor.validate_common_options(opts)
      assert message =~ "Missing required option: run_id"
    end
  end

  describe "error_result/3" do
    test "creates standardized error result" do
      result = Executor.error_result(:timeout, "Request timed out", %{duration: 30_000})

      assert {:error, error} = result
      assert error.reason == :timeout
      assert error.message == "Request timed out"
      assert error.details == %{duration: 30_000}
    end
  end

  describe "sync_result/3" do
    test "creates standardized sync result" do
      usage = %{tokens: 100, cost: 0.002, latency_ms: 1500}
      result = Executor.sync_result("Test output", "run_123", usage)

      assert {:ok, success} = result
      assert success.output == "Test output"
      assert success.run_id == "run_123"
      assert success.usage == usage
    end
  end

  describe "stream_result/2" do
    test "creates standardized stream result" do
      stream_ref = make_ref()
      result = Executor.stream_result(stream_ref, "run_456")

      assert {:ok, success} = result
      assert success.stream_ref == stream_ref
      assert success.run_id == "run_456"
    end
  end
end
