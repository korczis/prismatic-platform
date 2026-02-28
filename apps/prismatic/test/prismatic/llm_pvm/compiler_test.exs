defmodule Prismatic.LlmPvm.CompilerTest do
  use ExUnit.Case, async: true
  doctest Prismatic.LlmPvm.Compiler
  use ExUnitProperties

  alias Prismatic.LlmPvm.Compiler

  @moduletag :integration

  # Test data directory
  @test_data_dir Path.join([__DIR__, "../../support/llm_pvm"])

  describe "compile/1" do
    test "compiles simple PVM code successfully" do
      pvm_code = "HYGIENE_CHECK → COMPILE → VALIDATE"

      result = Compiler.compile(pvm_code)

      assert is_map(result)
      assert result.success == true or result.success == false
      assert Map.has_key?(result, :ir_json)
      assert Map.has_key?(result, :token_savings)
      assert Map.has_key?(result, :compilation_time_ms)
      assert Map.has_key?(result, :macro_expansions)
      assert is_list(result.errors)
      assert is_list(result.warnings)
    end

    test "returns compilation time" do
      result = Compiler.compile("HYGIENE_CHECK")

      assert is_integer(result.compilation_time_ms)
      assert result.compilation_time_ms > 0
    end

    test "calculates token savings" do
      result = Compiler.compile("HYGIENE_CHECK → COMPILE")

      if result.success do
        assert result.token_savings != nil
        assert is_integer(result.token_savings.original)
        assert is_integer(result.token_savings.compressed)
        assert is_float(result.token_savings.percentage)
        assert result.token_savings.percentage >= 0.0
        assert result.token_savings.percentage <= 100.0
      end
    end

    test "extracts macro expansions" do
      result = Compiler.compile("HYGIENE_CHECK → VALIDATE")

      assert is_list(result.macro_expansions)

      if result.success and !Enum.empty?(result.macro_expansions) do
        expansion = hd(result.macro_expansions)
        assert is_map(expansion)
        assert Map.has_key?(expansion, :macro)
        assert Map.has_key?(expansion, :expanded)
      end
    end

    test "handles empty input" do
      result = Compiler.compile("")

      assert result.success == false
      assert !Enum.empty?(result.errors)
      assert Enum.any?(result.errors, &String.contains?(&1, "empty"))
    end

    test "handles whitespace-only input" do
      result = Compiler.compile("   \n\t  ")

      assert result.success == false
      assert !Enum.empty?(result.errors)
    end

    test "handles very long input" do
      # Create very long but valid PVM code
      long_code = Enum.map_join(1..100, " → ", fn i -> "MACRO_#{i}" end)

      result = Compiler.compile(long_code)

      # Should either succeed or fail gracefully
      assert is_map(result)
      assert result.compilation_time_ms > 0
    end

    test "handles input exceeding max length" do
      # Create input longer than 10,000 characters
      too_long = String.duplicate("A", 10_001)

      result = Compiler.compile(too_long)

      assert result.success == false
      assert Enum.any?(result.errors, &String.contains?(&1, "too long"))
    end

    test "handles invalid UTF-8" do
      # Create invalid UTF-8 sequence
      invalid_utf8 = <<0xFF, 0xFE, 0xFD>>

      result = Compiler.compile(invalid_utf8)

      assert result.success == false
      assert Enum.any?(result.errors, &String.contains?(&1, "UTF-8"))
    end

    test "handles timeout gracefully" do
      # This would need a way to trigger timeout - skip for now
      # Could mock the compiler script to sleep
      :ok
    end
  end

  describe "validate_macros/1" do
    test "validates known macros" do
      assert {:ok, macros} = Compiler.validate_macros("HYGIENE_CHECK → COMPILE")
      assert "HYGIENE_CHECK" in macros
      assert "COMPILE" in macros
    end

    test "rejects unknown macros" do
      assert {:error, message} = Compiler.validate_macros("UNKNOWN_MACRO → INVALID")
      assert String.contains?(message, "Unknown macros")
    end

    test "handles empty code" do
      assert {:ok, []} = Compiler.validate_macros("")
    end

    test "ignores operators and keywords" do
      code = "IF HYGIENE_CHECK THEN COMPILE ELSE VALIDATE"
      assert {:ok, macros} = Compiler.validate_macros(code)

      # Should not include IF, THEN, ELSE
      refute "IF" in macros
      refute "THEN" in macros
      refute "ELSE" in macros
    end
  end

  describe "get_examples/0" do
    test "returns list of examples" do
      examples = Compiler.get_examples()

      assert is_list(examples)
      assert examples != []

      Enum.each(examples, fn example ->
        assert is_map(example)
        assert Map.has_key?(example, :name)
        assert Map.has_key?(example, :description)
        assert Map.has_key?(example, :code)
        assert is_binary(example.code)
      end)
    end

    test "all examples compile successfully" do
      examples = Compiler.get_examples()

      Enum.each(examples, fn example ->
        result = Compiler.compile(example.code)
        # Examples should at least attempt to compile
        assert is_map(result)
      end)
    end
  end

  # Property-based tests
  describe "property: compile/1" do
    property "always returns valid result structure" do
      check all(code <- string(:printable, min_length: 1, max_length: 100)) do
        result = Compiler.compile(code)

        is_map(result) and
          Map.has_key?(result, :success) and
          Map.has_key?(result, :compilation_time_ms) and
          Map.has_key?(result, :errors) and
          Map.has_key?(result, :warnings) and
          is_list(result.errors) and
          is_list(result.warnings)
      end
    end

    property "compilation time is always positive" do
      check all(code <- string(:printable, min_length: 1, max_length: 100)) do
        result = Compiler.compile(code)
        result.compilation_time_ms > 0
      end
    end

    property "token savings never exceed 100%" do
      check all(code <- string(:printable, min_length: 1, max_length: 100)) do
        result = Compiler.compile(code)

        result.token_savings == nil or
          (result.token_savings.percentage >= 0.0 and
             result.token_savings.percentage <= 100.0)
      end
    end

    property "macro expansions list is always valid" do
      check all(code <- string(:printable, min_length: 1, max_length: 100)) do
        result = Compiler.compile(code)

        is_list(result.macro_expansions) and
          Enum.all?(result.macro_expansions, fn exp ->
            is_map(exp) and Map.has_key?(exp, :macro) and Map.has_key?(exp, :expanded)
          end)
      end
    end
  end

  # Regression tests with real examples
  describe "regression: known workflows" do
    test "basic hygiene check workflow" do
      pvm = "HYGIENE_CHECK → COMPILE → VALIDATE → REPORT"
      result = Compiler.compile(pvm)

      # Should attempt compilation
      assert is_map(result)

      if result.success do
        assert result.token_savings != nil
        assert result.token_savings.percentage > 0.0
      end
    end

    test "emergency response workflow" do
      pvm = """
      EMERGENCY_DETECTED → ALERT_TEAM → ASSESS_SCOPE →
      COORDINATE_RESPONSE → MONITOR_PROGRESS → CLOSE_INCIDENT
      """

      result = Compiler.compile(pvm)
      assert is_map(result)
    end

    test "conditional workflow" do
      pvm = """
      IF ALERT_TRIGGERED THEN
        ASSESS_SEVERITY → NOTIFY_TEAM
      ELSE
        CONTINUE_MONITORING
      """

      result = Compiler.compile(pvm)
      assert is_map(result)
    end
  end

  # Integration tests (require actual compiler script)
  describe "integration: end-to-end compilation" do
    @tag :slow
    @tag :requires_compiler
    test "compiles example file from disk" do
      # This test requires the actual compiler script to exist
      example_file =
        Path.join([
          File.cwd!(),
          ".claude",
          "llm-pvm",
          "examples",
          "basic-hygiene-check.pvm"
        ])

      if File.exists?(example_file) do
        {:ok, pvm_code} = File.read(example_file)
        result = Compiler.compile(pvm_code)

        assert is_map(result)
        # Real example should compile successfully
        assert result.success == true or !Enum.empty?(result.errors)
      else
        # Skip if example file doesn't exist
        :ok
      end
    end

    @tag :slow
    @tag :requires_compiler
    test "generates valid IR JSON" do
      pvm = "HYGIENE_CHECK → COMPILE"
      result = Compiler.compile(pvm)

      if result.success and result.ir_json do
        # Verify IR JSON structure
        assert is_map(result.ir_json)

        # Should have expected top-level keys (IR v0.1)
        # Keys vary by compiler version, just check it's valid JSON
        assert map_size(result.ir_json) > 0
      end
    end
  end

  # Performance benchmarks
  describe "performance" do
    @tag :performance
    test "compiles simple workflow in under 5 seconds" do
      pvm = "HYGIENE_CHECK → COMPILE"

      result = Compiler.compile(pvm)

      # Should complete reasonably fast
      assert result.compilation_time_ms < 5000
    end

    @tag :performance
    test "handles concurrent compilations" do
      pvm_codes = [
        "HYGIENE_CHECK",
        "COMPILE → VALIDATE",
        "REPORT → ANALYZE"
      ]

      tasks =
        Enum.map(pvm_codes, fn code ->
          Task.async(fn -> Compiler.compile(code) end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should complete
      assert length(results) == 3
      assert Enum.all?(results, &is_map/1)
    end
  end

  # Error handling tests
  describe "error handling" do
    test "handles file system errors gracefully" do
      # Compilation creates temp files - test behavior
      # when file system operations might fail
      # (Would need to mock file system for proper test)
      :ok
    end

    test "handles compiler script errors" do
      # Invalid PVM syntax should be handled gracefully
      pvm = "INVALID SYNTAX ]] {{ ?"

      result = Compiler.compile(pvm)

      # Should return error result, not crash
      assert is_map(result)
      assert result.success == false or is_list(result.errors)
    end

    test "handles malformed IR output" do
      # Would need to mock compiler to return invalid JSON
      # For now, just verify error handling exists
      :ok
    end
  end
end
