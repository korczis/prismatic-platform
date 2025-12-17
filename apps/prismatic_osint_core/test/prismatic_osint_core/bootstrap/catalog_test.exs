defmodule PrismaticOsintCore.Bootstrap.CatalogTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.Catalog

  describe "all/0" do
    test "returns a list of tool definitions" do
      tools = Catalog.all()
      assert is_list(tools)
      assert length(tools) > 0
    end

    test "each tool has required fields" do
      required_fields = [:name, :version, :binary_name, :category, :install_method]

      for tool <- Catalog.all() do
        for field <- required_fields do
          assert Map.has_key?(tool, field), "Tool #{tool[:name]} missing field #{field}"
        end
      end
    end

    test "all tool names are unique" do
      names = Catalog.all() |> Enum.map(& &1[:name])
      assert length(names) == length(Enum.uniq(names))
    end

    test "all binary names are unique" do
      binary_names = Catalog.all() |> Enum.map(& &1[:binary_name])
      assert length(binary_names) == length(Enum.uniq(binary_names))
    end
  end

  describe "by_category/1" do
    test "returns tools for core_reality category" do
      tools = Catalog.by_category(:core_reality)
      assert length(tools) > 0
      assert Enum.all?(tools, &(&1[:category] == :core_reality))
    end

    test "returns tools for infrastructure category" do
      tools = Catalog.by_category(:infrastructure)
      assert length(tools) > 0
      assert Enum.all?(tools, &(&1[:category] == :infrastructure))
    end

    test "returns tools for identity category" do
      tools = Catalog.by_category(:identity)
      assert length(tools) > 0
      assert Enum.all?(tools, &(&1[:category] == :identity))
    end

    test "returns tools for glue category" do
      tools = Catalog.by_category(:glue)
      assert length(tools) > 0
      assert Enum.all?(tools, &(&1[:category] == :glue))
    end

    test "returns empty list for unknown category" do
      tools = Catalog.by_category(:nonexistent)
      assert tools == []
    end
  end

  describe "find/1" do
    test "finds httpx tool" do
      tool = Catalog.find("httpx")
      assert tool != nil
      assert tool[:name] == "httpx"
      assert tool[:category] == :core_reality
    end

    test "finds nuclei tool" do
      tool = Catalog.find("nuclei")
      assert tool != nil
      assert tool[:name] == "nuclei"
      assert tool[:category] == :infrastructure
    end

    test "returns nil for unknown tool" do
      assert Catalog.find("nonexistent_tool") == nil
    end
  end

  describe "auto_installable/0" do
    test "returns only auto-installable tools" do
      tools = Catalog.auto_installable()
      auto_methods = [:github_release, :github_release_zip, :github_release_binary]

      for tool <- tools do
        assert tool[:install_method] in auto_methods,
               "Tool #{tool[:name]} has non-auto method #{tool[:install_method]}"
      end
    end

    test "includes httpx" do
      tools = Catalog.auto_installable()
      names = Enum.map(tools, & &1[:name])
      assert "httpx" in names
    end
  end

  describe "manual_install/0" do
    test "returns only manual install tools" do
      tools = Catalog.manual_install()
      manual_methods = [:pip_install, :system, :manual]

      for tool <- tools do
        assert tool[:install_method] in manual_methods,
               "Tool #{tool[:name]} has non-manual method #{tool[:install_method]}"
      end
    end

    test "includes sherlock (pip)" do
      tools = Catalog.manual_install()
      names = Enum.map(tools, & &1[:name])
      assert "sherlock" in names
    end

    test "includes nmap (system)" do
      tools = Catalog.manual_install()
      names = Enum.map(tools, & &1[:name])
      assert "nmap" in names
    end
  end

  describe "summary/0" do
    test "returns catalog summary" do
      summary = Catalog.summary()

      assert is_map(summary)
      assert Map.has_key?(summary, :total)
      assert Map.has_key?(summary, :by_category)
      assert Map.has_key?(summary, :by_install_method)
      assert Map.has_key?(summary, :auto_installable)
      assert Map.has_key?(summary, :manual_required)
    end

    test "total matches actual count" do
      summary = Catalog.summary()
      assert summary.total == length(Catalog.all())
    end

    test "auto_installable matches function" do
      summary = Catalog.summary()
      assert summary.auto_installable == length(Catalog.auto_installable())
    end

    test "manual_required matches function" do
      summary = Catalog.summary()
      assert summary.manual_required == length(Catalog.manual_install())
    end

    test "category counts sum to total" do
      summary = Catalog.summary()
      category_sum = summary.by_category |> Map.values() |> Enum.sum()
      assert category_sum == summary.total
    end
  end

  describe "tool definitions quality" do
    test "github release tools have repo field" do
      github_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :github_release))

      for tool <- github_tools do
        assert Map.has_key?(tool, :repo),
               "GitHub release tool #{tool[:name]} missing :repo field"
      end
    end

    test "tools have valid versions" do
      for tool <- Catalog.all() do
        version = tool[:version]
        assert is_binary(version), "Tool #{tool[:name]} has invalid version"
        assert String.length(version) > 0, "Tool #{tool[:name]} has empty version"
      end
    end

    test "tools have hints for manual installation" do
      manual_tools = Catalog.manual_install()

      for tool <- manual_tools do
        assert Map.has_key?(tool, :hint),
               "Manual tool #{tool[:name]} should have :hint field"
      end
    end
  end
end
