defmodule PrismaticAiEvolution.MakeupElixirDependencyTest do
  @moduledoc """
  Regression test for makeup_elixir dependency version conflict.

  This test ensures that the makeup_elixir dependency can be properly loaded
  and used without version conflicts between umbrella apps.

  Bug: makeup_elixir version conflict between apps
  - prismatic_ai_evolution required ~> 0.16
  - prismatic_web required ~> 1.0

  Fix: Align both apps to use ~> 1.0

  Regression protection: Verify makeup_elixir can be loaded and used.
  """
  use ExUnit.Case, async: true

  @doc """
  Test that makeup_elixir can be successfully loaded.

  This test would fail before the fix due to dependency resolution conflicts.
  """
  test "makeup_elixir dependency loads successfully" do
    # Verify the module can be loaded
    assert Code.ensure_loaded?(Makeup.Formatters.HTML.HTMLFormatter)

    # Verify basic functionality works
    assert {:ok, _} = Application.ensure_all_started(:makeup_elixir)
  end

  @doc """
  Test that makeup_elixir can format Elixir code.

  This test verifies the dependency is not only loadable but functional.
  """
  test "makeup_elixir can format Elixir code" do
    elixir_code = """
    defmodule Test do
      def hello(name) do
        "Hello, #{name}!"
      end
    end
    """

    # This would fail if makeup_elixir version conflict prevented loading
    assert {:ok, formatted_html} = Makeup.highlight(elixir_code, lexer: Makeup.Lexers.ElixirLexer)
    assert is_binary(formatted_html)
    assert String.contains?(formatted_html, "defmodule")
  end

  @doc """
  Test version compatibility between apps.

  Verifies that both apps can use the same makeup_elixir version.
  """
  test "makeup_elixir version is compatible across umbrella apps" do
    # Get the loaded version
    {:ok, version} = :application.get_key(:makeup_elixir, :vsn)
    version_string = to_string(version)

    # Verify it's version 1.x (the aligned version)
    assert String.starts_with?(version_string, "1.")

    # Verify it meets the ~> 1.0 requirement
    [major, _] = String.split(version_string, ".", parts: 2)
    assert String.to_integer(major) >= 1
  end
end