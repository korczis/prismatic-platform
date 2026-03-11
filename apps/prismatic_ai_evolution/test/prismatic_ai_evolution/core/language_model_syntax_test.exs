defmodule PrismaticAiEvolution.Core.LanguageModelSyntaxTest do
  @moduledoc """
  Regression test for language_model.ex syntax errors.

  This test ensures that the LanguageModel module compiles successfully
  without syntax errors, particularly related to @moduledoc string delimiters.

  Bug: Mismatched delimiter in @moduledoc code examples
  - Triple-quoted strings in documentation examples confused the Elixir parser
  - Parser expected 'end' keyword but found ')' at line 55:32
  - Caused compilation failure: "unexpected token: )"

  Fix: Refactored documentation examples to use escaped quotes
  - Changed inline triple-quote usage to variable assignment approach
  - Used escaped quotes (\"\"\") to prevent parser confusion

  Regression protection: Verify the module compiles and loads successfully.
  """
  use ExUnit.Case, async: true

  alias PrismaticAiEvolution.Core.LanguageModel

  @doc """
  Test that the LanguageModel module compiles successfully.

  This test would fail before the fix due to syntax errors in @moduledoc.
  """
  test "LanguageModel module compiles and loads successfully" do
    # Verify the module can be loaded without compilation errors
    assert Code.ensure_loaded?(LanguageModel)

    # Verify the module has the expected functions
    assert function_exported?(LanguageModel, :analyze_code, 2)
    assert function_exported?(LanguageModel, :generate_code, 2)
    assert function_exported?(LanguageModel, :infer_types, 2)
  end

  @doc """
  Test that @moduledoc can be retrieved without errors.

  This test verifies that the moduledoc string was parsed correctly.
  """
  test "LanguageModel @moduledoc is accessible" do
    # Get the module's documentation
    {:ok, moduledoc} = Code.fetch_docs(LanguageModel)

    # Verify moduledoc exists and contains expected content
    assert moduledoc != nil

    # The moduledoc should mention key concepts
    doc_content = elem(elem(moduledoc, 1), 1)
    assert is_binary(doc_content)
    assert String.contains?(doc_content, "Language Model interface")
    assert String.contains?(doc_content, "Usage Examples")
  end

  @doc """
  Test that code examples in documentation don't cause parsing issues.

  This validates that any code examples in the documentation are properly formatted.
  """
  test "documentation code examples are properly formatted" do
    # This test simply ensures the module loaded, which means
    # any documentation examples didn't cause syntax errors
    assert :erlang.module_loaded(LanguageModel)

    # Additional check: verify the module attributes are accessible
    module_info = LanguageModel.module_info(:attributes)
    assert is_list(module_info)

    # Verify that compile-time processing succeeded
    assert Keyword.has_key?(module_info, :moduledoc)
  end

  @doc """
  Test that the module can be compiled from source.

  This test verifies that the syntax is valid at the AST level.
  """
  test "module syntax is valid at AST level" do
    # Get the source file path
    module_file = LanguageModel.module_info(:compile)[:source]

    # Verify the file can be read and parsed
    assert File.exists?(module_file)

    # Parse the file to AST (this would fail on syntax errors)
    {:ok, content} = File.read(module_file)
    assert {:ok, _ast} = Code.string_to_quoted(content)
  end
end