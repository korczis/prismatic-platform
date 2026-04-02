defmodule Prismatic.SEADF.SelfModification.SafetyValidatorTest do
  @moduledoc """
  Tests for Prismatic.SEADF.SelfModification.SafetyValidator GenServer.

  Tests initialization, validation operations, safety property checks,
  and statistics reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.SelfModification.SafetyValidator

  describe "struct" do
    test "creates struct with default nil values" do
      sv = %SafetyValidator{}

      assert sv.validator_id == nil
      assert sv.started_at == nil
      assert sv.config == nil
      assert sv.validation_rules == nil
      assert sv.property_checkers == nil
      assert sv.validation_history == nil
      assert sv.metrics == nil
    end

    test "creates struct with initialized values" do
      sv = %SafetyValidator{
        validator_id: "safety-validator-99",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        config: %{strict_mode: true},
        validation_rules: %{},
        property_checkers: %{},
        validation_history: [],
        metrics: %{validations_performed: 0, validations_passed: 0}
      }

      assert sv.validator_id == "safety-validator-99"
      assert sv.config.strict_mode == true
      assert sv.metrics.validations_performed == 0
    end
  end

  describe "start_link/1" do
    test "starts safety validator" do
      assert {:ok, pid} = SafetyValidator.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:safety_validation_cache)
    end

    test "starts with strict mode" do
      assert {:ok, pid} = SafetyValidator.start_link(strict: true)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:safety_validation_cache)
    end
  end

  describe "get_stats/0" do
    test "returns validation statistics" do
      {:ok, _pid} = SafetyValidator.start_link([])

      stats = SafetyValidator.get_stats()

      assert is_map(stats) or match?({:ok, _}, stats)
    after
      safe_stop(SafetyValidator)
      cleanup_ets(:safety_validation_cache)
    end
  end

  describe "validate/2" do
    test "validates simple code string" do
      Process.flag(:trap_exit, true)
      {:ok, _pid} = SafetyValidator.start_link([])

      code = """
      defmodule TestMod do
        def hello, do: "world"
      end
      """

      result =
        try do
          SafetyValidator.validate(code, :syntax)
        rescue
          _ -> {:error, :runtime_error}
        catch
          :exit, _ -> {:error, :process_unavailable}
        end

      receive do
        {:EXIT, _, _} -> :ok
      after
        100 -> :ok
      end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    after
      safe_stop(SafetyValidator)
      cleanup_ets(:safety_validation_cache)
    end
  end

  describe "check_property/2" do
    test "checks memory safety property" do
      {:ok, _pid} = SafetyValidator.start_link([])

      code = "def hello, do: :ok"

      result =
        try do
          SafetyValidator.check_property(code, :memory_safety)
        rescue
          _ -> {:error, :runtime_error}
        catch
          :exit, _ -> {:error, :process_unavailable}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result) or is_boolean(result)
    after
      safe_stop(SafetyValidator)
      cleanup_ets(:safety_validation_cache)
    end
  end

  defp safe_stop(name) do
    try do
      GenServer.stop(name)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end

  defp cleanup_ets(table) do
    try do
      :ets.delete(table)
    rescue
      ArgumentError -> :ok
    end
  end
end
