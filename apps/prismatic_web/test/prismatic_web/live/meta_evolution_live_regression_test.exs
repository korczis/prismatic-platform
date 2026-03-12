defmodule PrismaticWeb.MetaEvolutionLiveRegressionTest do
  @moduledoc """
  Regression tests for MetaEvolutionLive HEEx template compilation.

  Validates that the HEEx template does not use invalid syntax patterns
  that previously caused compilation errors:
  - No `<.function_component>` pseudo-tags (not valid HEEx)
  - No bare `case ->` syntax inside `<% %>` tags
  """
  use ExUnit.Case, async: true

  @heex_path Path.join([
               __DIR__,
               "..",
               "..",
               "..",
               "lib",
               "prismatic_web",
               "live",
               "meta_evolution_live.html.heex"
             ])

  describe "meta_evolution_live.html.heex regression" do
    test "does not contain invalid <.function_component> pseudo-tags" do
      content = File.read!(@heex_path)

      refute content =~ ~r/<\.function_component/,
             "HEEx template must not use <.function_component> (not valid HEEx syntax)"
    end

    test "does not contain bare case -> syntax in separate <% %> tags" do
      content = File.read!(@heex_path)
      # Pattern: <% :atom -> "value" %> on its own line is invalid HEEx
      refute content =~ ~r/<% +:\w+ -> /,
             "HEEx template must not use bare `case ->` syntax in separate <% %> tags"
    end

    test "module compiles without errors" do
      # If this test runs, the module compiled successfully
      assert Code.ensure_loaded?(PrismaticWeb.MetaEvolutionLive)
    end
  end
end
