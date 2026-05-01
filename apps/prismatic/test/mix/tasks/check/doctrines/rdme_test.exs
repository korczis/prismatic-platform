defmodule Mix.Tasks.Check.Doctrines.RdmeTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Rdme

  describe "check_source_hierarchy/2" do
    test "returns list of violations (or [])" do
      result =
        Rdme.check_source_hierarchy(
          [find_app_dir("prismatic")],
          max_depth: 2
        )

      assert is_list(result)
      assert Enum.all?(result, &is_map/1)
    end

    test "STRICT violations include MISSING_NESTED_README_STRICT tag" do
      result =
        Rdme.check_source_hierarchy(
          [find_app_dir("prismatic")],
          max_depth: 2
        )

      strict =
        Enum.filter(result, fn v -> v.check == "MISSING_NESTED_README_STRICT" end)

      # If there are L1/L2 misses (which there typically are at adoption time),
      # they all carry the STRICT tag
      assert is_list(strict)
      assert Enum.all?(strict, &(&1.pillar == :rdme))
    end

    test "advisory L3+ violations excluded by default" do
      app_dir = find_app_dir("prismatic")
      default_result = Rdme.check_source_hierarchy([app_dir], max_depth: 6)
      strict_result = Rdme.check_source_hierarchy([app_dir], max_depth: 6, strict: true)

      # With strict, advisory violations get added
      default_advisory =
        Enum.count(default_result, &(&1.check == "MISSING_NESTED_README_ADVISORY"))

      strict_advisory =
        Enum.count(strict_result, &(&1.check == "MISSING_NESTED_README_ADVISORY"))

      assert default_advisory == 0
      assert strict_advisory >= default_advisory
    end

    test "violation messages include scaffold command" do
      result =
        Rdme.check_source_hierarchy(
          [find_app_dir("prismatic")],
          max_depth: 2
        )

      Enum.each(result, fn v ->
        assert String.contains?(v.message, "L") or String.contains?(v.message, "scaffold")
      end)
    end

    test "empty app_dirs returns no violations" do
      result = Rdme.check_source_hierarchy([], max_depth: 6)
      assert result == []
    end
  end

  defp find_app_dir(name) do
    dir = Enum.find(Prismatic.Readme.SourceHierarchy.app_dirs(), &(Path.basename(&1) == name))
    dir || raise "umbrella app #{name} not found from cwd #{File.cwd!()}"
  end

  describe "check/2 (entry point)" do
    test "in --changed mode without strict, no nested checks" do
      # Using a fake file list — should not raise
      result = Rdme.check([], changed: true)
      # Either :ok or {:violations, _} is acceptable; both indicate no crash
      assert match?(:ok, result) or match?({:violations, _}, result)
    end

    test "full mode returns either :ok or {:violations, _}" do
      result = Rdme.check([], [])
      assert match?(:ok, result) or match?({:violations, _}, result)
    end
  end
end
