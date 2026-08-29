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

  describe "validate_and_compile/2" do
    # Regression coverage for issue #2023.
    #
    # do_validate_and_compile/3 reports a rejection as {:error, reason, state} —
    # three elements, carrying the state whose validations_failed counter it
    # just incremented. handle_call/3 matched only {:ok, _, _} and a 2-element
    # {:error, _}, so a rejection raised CaseClauseError inside the callback and
    # killed the generator. That was already reachable through the syntax-error
    # path before formal verification learned to refuse; making the formal check
    # gate the compile put a second route to it.

    test "refuses a formal verification it cannot perform" do
      {:ok, pid} = CodeGenerator.start_link(formal_verification: true)

      assert {:error, {:formal_verification_failed, :formal_verification_unavailable}} =
               CodeGenerator.validate_and_compile(valid_generated_code(), verify_formal: true),
             "no formal verifier is wired to this path; answering :ok would tell " <>
               "the caller its generated code had been proved"

      assert Process.alive?(pid),
             "a refusal is a reply, not a reason to take the generator down"
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
    end

    test "keeps the failure count from a refused verification" do
      {:ok, _pid} = CodeGenerator.start_link(formal_verification: true)

      assert {:error, _} =
               CodeGenerator.validate_and_compile(valid_generated_code(), verify_formal: true)

      assert {:ok, stats} = CodeGenerator.get_stats()
      assert stats.metrics.validations_failed == 1
      assert stats.metrics.compilations_successful == 0
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
    end

    test "compiles when no formal verification was asked for" do
      {:ok, _pid} = CodeGenerator.start_link(formal_verification: true)

      assert {:ok, module} = CodeGenerator.validate_and_compile(valid_generated_code(), [])
      assert is_atom(module)
      assert function_exported?(module, :answer, 0)

      assert {:ok, stats} = CodeGenerator.get_stats()
      assert stats.metrics.compilations_successful == 1
      assert stats.metrics.validations_failed == 0
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
    end

    test "source that does not parse is a refusal, not a crash" do
      {:ok, pid} = CodeGenerator.start_link([])

      broken = %{valid_generated_code() | source_code: "defmodule Unclosed do"}

      assert {:error, {:syntax_error, _line, _message, _token}} =
               CodeGenerator.validate_and_compile(broken, [])

      assert Process.alive?(pid),
             "unparseable input is the caller's problem, not the generator's death"

      assert {:ok, stats} = CodeGenerator.get_stats()
      assert stats.metrics.validations_failed == 1
    after
      safe_stop(CodeGenerator)
      cleanup_ets(:code_generation_cache)
    end
  end

  defp valid_generated_code do
    name = :"CodeGeneratorValidateFixture#{System.unique_integer([:positive])}"

    %{
      id: "gen-#{System.unique_integer([:positive])}",
      type: :module,
      name: name,
      ast: nil,
      source_code: "defmodule #{name} do\n  def answer, do: 42\nend\n",
      validation_status: :pending,
      quality_score: 1.0,
      generated_at: DateTime.utc_now(),
      metadata: %{}
    }
  end

  defp safe_stop(name) do
    GenServer.stop(name)
  rescue
    _ -> :ok
  catch
    :exit, _ -> :ok
  end

  defp cleanup_ets(table) do
    :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end
end
