defmodule Prismatic.MCP.ExecPvmToolsTest do
  @moduledoc """
  Tests for the new PVM MCP tools added to Prismatic.MCP.Exec module.

  Tests the 6 new PVM tools:
  - pvm.compile
  - pvm.validate_macros
  - pvm.examples
  - pvm.tokenize
  - pvm.macro_registry
  - pvm.macro_suggestions
  """

  use ExUnit.Case, async: true
  alias Prismatic.MCP.Exec

  describe "pvm.compile tool" do
    test "compiles valid PVM bytecode" do
      args = %{"code" => "MACRO agent.think(prompt)"}

      result = Exec.execute("pvm.compile", args, [])

      assert {:ok, response} = result
      assert %{success: true} = response
      assert is_binary(response.ir_json)
      assert is_map(response.token_savings)
      assert is_integer(response.compilation_time_ms)
      assert is_list(response.macro_expansions)
      assert is_list(response.warnings)
    end

    test "handles invalid PVM bytecode" do
      args = %{"code" => "INVALID MACRO syntax"}

      result = Exec.execute("pvm.compile", args, [])

      case result do
        {:ok, %{success: false}} -> :ok
        {:error, %{type: "compilation_failed"}} -> :ok
        other -> flunk("Expected compilation failure, got: #{inspect(other)}")
      end
    end

    test "handles dry run mode" do
      args = %{"code" => "MACRO agent.think(prompt)"}

      result = Exec.execute("pvm.compile", args, dry_run: true)

      assert {:ok, response} = result
      assert response.tool == "pvm.compile"
      assert response.action == "Compile PVM bytecode to IR JSON"
    end
  end

  describe "pvm.validate_macros tool" do
    test "validates correct macro usage" do
      args = %{"code" => "MACRO agent.think(prompt)"}

      result = Exec.execute("pvm.validate_macros", args, [])

      assert {:ok, response} = result
      assert response.valid == true
      assert is_list(response.macros)
      assert is_integer(response.count)
    end

    test "rejects invalid macro usage" do
      args = %{"code" => "MACRO invalid.syntax("}

      result = Exec.execute("pvm.validate_macros", args, [])

      assert {:error, response} = result
      assert response.type == "validation_failed"
      assert response.valid == false
      assert is_binary(response.message)
    end
  end

  describe "pvm.examples tool" do
    test "returns example workflows" do
      result = Exec.execute("pvm.examples", %{}, [])

      assert {:ok, response} = result
      assert is_list(response.examples)
      assert is_integer(response.count)
      assert response.count == length(response.examples)
    end

    test "handles dry run mode" do
      result = Exec.execute("pvm.examples", %{}, dry_run: true)

      assert {:ok, response} = result
      assert response.tool == "pvm.examples"
    end
  end

  describe "pvm.tokenize tool" do
    test "estimates token count for text" do
      args = %{"text" => "This is a test prompt for tokenization"}

      result = Exec.execute("pvm.tokenize", args, [])

      assert {:ok, response} = result
      assert is_integer(response.text_length)
      assert is_integer(response.estimated_tokens)
      assert is_float(response.characters_per_token)
      assert response.text_length == String.length(args["text"])
      assert response.estimated_tokens > 0
      assert response.characters_per_token > 0
    end

    test "handles empty text" do
      args = %{"text" => ""}

      result = Exec.execute("pvm.tokenize", args, [])

      assert {:ok, response} = result
      assert response.text_length == 0
      # Should handle division by zero gracefully
    end
  end

  describe "pvm.macro_registry tool" do
    test "returns all available macros" do
      result = Exec.execute("pvm.macro_registry", %{}, [])

      assert {:ok, response} = result
      assert is_list(response.macros)
      assert is_integer(response.count)
      assert response.count == length(response.macros)
    end

    test "handles dry run mode" do
      result = Exec.execute("pvm.macro_registry", %{}, dry_run: true)

      assert {:ok, response} = result
      assert response.tool == "pvm.macro_registry"
    end
  end

  describe "pvm.macro_suggestions tool" do
    test "provides suggestions for partial macro input" do
      args = %{"partial" => "agent"}

      result = Exec.execute("pvm.macro_suggestions", args, [])

      assert {:ok, response} = result
      assert response.partial == "agent"
      assert is_list(response.suggestions)
      assert is_integer(response.count)
      assert response.count == length(response.suggestions)
    end

    test "handles empty partial input" do
      args = %{"partial" => ""}

      result = Exec.execute("pvm.macro_suggestions", args, [])

      assert {:ok, response} = result
      assert response.partial == ""
      assert is_list(response.suggestions)
    end

    test "handles non-matching partial input" do
      args = %{"partial" => "nonexistent"}

      result = Exec.execute("pvm.macro_suggestions", args, [])

      assert {:ok, response} = result
      assert response.partial == "nonexistent"
      assert is_list(response.suggestions)
      # Should return empty list for non-matching input
    end
  end

  describe "tool whitelist integration" do
    test "all pvm tools are whitelisted" do
      pvm_tools = [
        "pvm.compile",
        "pvm.validate_macros",
        "pvm.examples",
        "pvm.tokenize",
        "pvm.macro_registry",
        "pvm.macro_suggestions"
      ]

      for tool_name <- pvm_tools do
        assert Exec.tool_whitelisted?(tool_name),
               "Tool #{tool_name} should be whitelisted"
      end
    end

    test "pvm prefix is whitelisted" do
      assert Exec.tool_whitelisted?("pvm.any_tool_name")
    end
  end
end
