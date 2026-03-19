# TACH:EXEMPT - Regression test for HEEx parse error fix
defmodule PrismaticWeb.OsintAnalyzeHeexRegressionTest do
  @moduledoc """
  Regression test: HEEx template inline comment causes ParseError.

  Bug: An Elixir comment `# REAL:DOCTEST_OK` was placed on an HEEx
  attribute line (placeholder="example.com" # REAL:DOCTEST_OK) which
  the HEEx tokenizer interpreted as invalid attribute syntax, blocking
  compilation of the entire prismatic_web app.

  Fix: Removed inline comment from HEEx template attribute in
  osint_analyze_live.ex:2765.
  """
  use ExUnit.Case, async: true

  describe "osint_analyze_live.ex HEEx template" do
    test "compiles without ParseError (regression: inline comment in placeholder attribute)" do
      # The module should be loaded and available - if this test runs,
      # compilation succeeded, meaning the HEEx parse error is fixed.
      assert Code.ensure_loaded?(PrismaticWeb.OsintAnalyzeLive)
    end

    test "module defines mount/3 callback" do
      assert function_exported?(PrismaticWeb.OsintAnalyzeLive, :mount, 3)
    end

    test "module defines render/1 callback" do
      assert function_exported?(PrismaticWeb.OsintAnalyzeLive, :render, 1)
    end
  end
end
