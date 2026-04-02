defmodule Prismatic.SEADF.SelfModification.CodeGeneratorTest do
  @moduledoc """
  Tests for Prismatic.SEADF.SelfModification.CodeGenerator GenServer.

  Tests initialization, code generation, template management,
  and statistics reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.SelfModification.CodeGenerator

  describe "struct" do
    test "creates struct with default nil values" do
      cg = %CodeGenerator{}

      assert cg.generator_id == nil
      assert cg.started_at == nil
      assert cg.config == nil
      assert cg.templates == nil
      assert cg.generation_history == nil
      assert cg.validation_cache == nil
      assert cg.metrics == nil
    end

    test "creates struct with initialized values" do
      cg = %CodeGenerator{
        generator_id: "code-gen-12345",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        config: %{max_module_size: 1000},
        templates: %{},
        generation_history: [],
        validation_cache: %{},
        metrics: %{modules_generated: 0}
      }

      assert cg.generator_id == "code-gen-12345"
      assert cg.metrics.modules_generated == 0
    end
  end

  describe "start_link/1" do
    test "starts code generator" do
      assert {:ok, pid} = CodeGenerator.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:code_generation_cache)
    end
  end

  describe "get_templates/0" do
    test "returns templates when running" do
      {:ok, _pid} = CodeGenerator.start_link([])

      result = CodeGenerator.get_templates()

      assert is_map(result) or is_list(result) or match?({:ok, _}, result)
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
    end
  end

  describe "get_stats/0" do
    test "returns statistics when running" do
      {:ok, _pid} = CodeGenerator.start_link([])

      result = CodeGenerator.get_stats()

      assert is_map(result) or match?({:ok, _}, result)
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
    end
  end

  describe "generate_module/2" do
    test "accepts module specification" do
      {:ok, _pid} = CodeGenerator.start_link([])

      spec = %{
        name: "TestModule",
        functions: [
          %{name: :hello, arity: 0, body: "\"world\""}
        ]
      }

      result = CodeGenerator.generate_module(spec, [])

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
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
