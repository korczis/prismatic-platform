defmodule Mix.Tasks.Performance.CheckTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Performance.Check

  describe "routes/0" do
    test "returns a non-empty list of route tuples" do
      routes = Check.routes()
      assert is_list(routes)
      assert length(routes) > 0
    end

    test "each route has {path, budget_ms, category} shape" do
      for {path, budget_ms, category} <- Check.routes() do
        assert is_binary(path)
        assert is_integer(budget_ms)
        assert budget_ms > 0
        assert is_atom(category)
      end
    end

    test "includes health check route with tighter budget" do
      health_routes =
        Check.routes()
        |> Enum.filter(fn {path, _, _} -> String.contains?(path, "health") end)

      assert length(health_routes) >= 1

      for {_path, budget_ms, _cat} <- health_routes do
        assert budget_ms <= 10
      end
    end

    test "includes OSINT toolbox routes" do
      osint_routes =
        Check.routes()
        |> Enum.filter(fn {path, _, _} -> String.starts_with?(path, "/osint") end)

      assert length(osint_routes) >= 3
      paths = Enum.map(osint_routes, fn {path, _, _} -> path end)
      assert "/osint/toolbox" in paths
      assert "/osint/toolbox/czech" in paths
      assert "/osint/toolbox/global" in paths
    end

    test "includes perimeter routes" do
      perimeter_routes =
        Check.routes()
        |> Enum.filter(fn {_, _, category} -> category == :perimeter end)

      assert length(perimeter_routes) >= 4
    end

    test "all categories are known atoms" do
      known_categories = [
        :health,
        :dashboard,
        :perimeter,
        :dd,
        :osint,
        :platform,
        :learning,
        :tools
      ]

      for {_path, _budget, category} <- Check.routes() do
        assert category in known_categories,
               "Unknown category: #{category}"
      end
    end

    test "no duplicate paths" do
      paths = Enum.map(Check.routes(), fn {path, _, _} -> path end)
      assert length(paths) == length(Enum.uniq(paths))
    end
  end
end
