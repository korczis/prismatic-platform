# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Helpers

  @moduletag :unit

  doctest Helpers, only: [line_scoped_skip?: 3]

  describe "line_scoped_skip?/3" do
    test "false on empty line list" do
      refute Helpers.line_scoped_skip?([], 1, "# ZERO:BARE_RESCUE_OK")
    end

    test "false on negative line number" do
      refute Helpers.line_scoped_skip?(["foo"], -1, "# ZERO:BARE_RESCUE_OK")
    end

    test "matches marker on the same line as the violation" do
      lines = ["a", "rescue _ -> :ok # ZERO:BARE_RESCUE_OK", "b"]
      assert Helpers.line_scoped_skip?(lines, 2, "# ZERO:BARE_RESCUE_OK")
    end

    test "matches marker up to 3 lines after the violation (multi-line rescue)" do
      lines = ["rescue", "  # ZERO:BARE_RESCUE_OK", "  _ -> :ok"]
      assert Helpers.line_scoped_skip?(lines, 1, "# ZERO:BARE_RESCUE_OK")
    end

    test "does not match marker more than 3 lines away" do
      lines = ["# ZERO:BARE_RESCUE_OK"] ++ List.duplicate("body", 5) ++ ["rescue _ -> :ok"]
      # marker at line 1, violation at line 7 → distance 6 → no match
      refute Helpers.line_scoped_skip?(lines, 7, "# ZERO:BARE_RESCUE_OK")
    end
  end
end
