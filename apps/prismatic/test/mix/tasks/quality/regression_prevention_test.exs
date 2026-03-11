defmodule Mix.Tasks.Quality.RegressionPreventionTest do
  use ExUnit.Case, async: true

  describe "run/1 option parsing" do
    test "handles keyword list from OptionParser without BadMapError" do
      # Regression test: OptionParser.parse returns keyword list, not map.
      # Previously raised BadMapError when Map.get was called on keyword list.
      # This test verifies the fix converts keyword list to map correctly.
      assert_no_raise(fn ->
        Mix.Tasks.Quality.RegressionPrevention.run(["--mode", "critical_only", "--count-only"])
      end)
    end

    test "handles empty args without error" do
      assert_no_raise(fn ->
        Mix.Tasks.Quality.RegressionPrevention.run([])
      end)
    end

    test "handles boolean flags correctly with && operator" do
      # Regression: 'and not' with nil values from Map.get raised BadBooleanError
      # Fix uses '&& !' with defaults
      assert_no_raise(fn ->
        Mix.Tasks.Quality.RegressionPrevention.run(["--scan-history", "--count-only"])
      end)
    end
  end

  defp assert_no_raise(fun) do
    fun.()
    :ok
  rescue
    BadMapError -> flunk("BadMapError raised - keyword list not converted to map")
    BadBooleanError -> flunk("BadBooleanError raised - boolean operators need defaults")
  end
end
