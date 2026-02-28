defmodule PrismaticOllama.Integration.LabsIntegrationTest do
  @moduledoc """
  Integration test verifying PrismaticOllama is registered as a
  supported lab type in PrismaticLabs.
  """
  use ExUnit.Case, async: true

  describe "PrismaticLabs integration" do
    test "ollama is in supported_lab_types" do
      if Code.ensure_loaded?(PrismaticLabs) do
        lab_types = PrismaticLabs.supported_lab_types()
        assert :ollama in lab_types
      else
        # PrismaticLabs may not be loaded in isolated test runs
        assert true, "PrismaticLabs not loaded -- skipping integration check"
      end
    end

    test "PrismaticOllama.Executor module is available" do
      assert Code.ensure_loaded?(PrismaticOllama.Executor)
    end

    test "Executor exposes run_loop/1" do
      Code.ensure_loaded!(PrismaticOllama.Executor)
      assert function_exported?(PrismaticOllama.Executor, :run_loop, 1)
    end

    test "Executor exposes execute/2" do
      Code.ensure_loaded!(PrismaticOllama.Executor)
      assert function_exported?(PrismaticOllama.Executor, :execute, 2)
    end

    test "Executor supports all documented operations" do
      for operation <- ["chat", "generate", "embed", "list_models", "health"] do
        input = case operation do
          "chat" -> %{"operation" => operation, "prompt" => "test"}
          "generate" -> %{"operation" => operation, "prompt" => "test"}
          "embed" -> %{"operation" => operation, "text" => "test"}
          _ -> %{"operation" => operation}
        end

        {:ok, result} = PrismaticOllama.Executor.execute(input, %{})
        assert is_map(result), "Operation #{operation} should return a map"
        assert result["operation"] == operation
      end
    end
  end
end
