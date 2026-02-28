defmodule PrismaticSupervisor.AutoDiscoveryTest do
  use ExUnit.Case, async: true

  alias PrismaticSupervisor.AutoDiscovery

  describe "classify_app/1" do
    test "classifies core modules" do
      assert AutoDiscovery.classify_app(:prismatic) == :core
      assert AutoDiscovery.classify_app(:prismatic_3nl) == :core
      assert AutoDiscovery.classify_app(:prismatic_nabla) == :core
      assert AutoDiscovery.classify_app(:prismatic_core) == :core
      assert AutoDiscovery.classify_app(:prismatic_kernel) == :core
      assert AutoDiscovery.classify_app(:prismatic_traits) == :core
    end

    test "classifies storage modules" do
      assert AutoDiscovery.classify_app(:prismatic_storage_ets) == :storage
      assert AutoDiscovery.classify_app(:prismatic_storage_ecto) == :storage
      assert AutoDiscovery.classify_app(:prismatic_storage_core) == :storage
      assert AutoDiscovery.classify_app(:prismatic_ets) == :storage
      assert AutoDiscovery.classify_app(:prismatic_ecto) == :storage
    end

    test "classifies web modules" do
      assert AutoDiscovery.classify_app(:prismatic_web) == :web
      assert AutoDiscovery.classify_app(:prismatic_api) == :web
      assert AutoDiscovery.classify_app(:prismatic_tidewave) == :web
    end

    test "classifies modules ending with _web as web" do
      assert AutoDiscovery.classify_app(:some_app_web) == :web
      assert AutoDiscovery.classify_app(:custom_web) == :web
    end

    test "classifies intelligence modules" do
      assert AutoDiscovery.classify_app(:prismatic_osint_email) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_osint_domain) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_dd) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_hawkeye) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_visitor_intelligence) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_property_intelligence) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_quality_intelligence) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_detection_engine) == :intelligence
      assert AutoDiscovery.classify_app(:prismatic_signals) == :intelligence
    end

    test "classifies AI modules" do
      assert AutoDiscovery.classify_app(:prismatic_claude) == :ai
      assert AutoDiscovery.classify_app(:prismatic_ollama) == :ai
      assert AutoDiscovery.classify_app(:prismatic_agents) == :ai
      assert AutoDiscovery.classify_app(:prismatic_lean) == :ai
      assert AutoDiscovery.classify_app(:prismatic_lean4) == :ai
      assert AutoDiscovery.classify_app(:prismatic_monte_carlo) == :ai
      assert AutoDiscovery.classify_app(:prismatic_mycelial_nx) == :ai
      assert AutoDiscovery.classify_app(:app_ai_drift) == :ai
      assert AutoDiscovery.classify_app(:app_ai_custom) == :ai
    end

    test "classifies security modules" do
      assert AutoDiscovery.classify_app(:prismatic_auth) == :security
      assert AutoDiscovery.classify_app(:prismatic_safety) == :security
      assert AutoDiscovery.classify_app(:prismatic_compliance) == :security
      assert AutoDiscovery.classify_app(:prismatic_dark) == :security
      assert AutoDiscovery.classify_app(:prismatic_evil) == :security
      assert AutoDiscovery.classify_app(:prismatic_perimeter) == :security
      assert AutoDiscovery.classify_app(:prismatic_perimeter_core) == :security
      assert AutoDiscovery.classify_app(:prismatic_audit) == :security
    end

    test "classifies social modules" do
      assert AutoDiscovery.classify_app(:app_social_twitter) == :social
      assert AutoDiscovery.classify_app(:app_social_linkedin) == :social
      assert AutoDiscovery.classify_app(:social_feeds) == :social
      assert AutoDiscovery.classify_app(:social_analytics) == :social
    end

    test "classifies remaining prismatic_ apps as platform" do
      assert AutoDiscovery.classify_app(:prismatic_supervisor) == :platform
      assert AutoDiscovery.classify_app(:prismatic_some_utility) == :platform
      assert AutoDiscovery.classify_app(:prismatic_whatever) == :platform
    end

    test "classifies unknown apps as platform" do
      assert AutoDiscovery.classify_app(:completely_unknown) == :platform
      assert AutoDiscovery.classify_app(:random_app) == :platform
    end
  end

  describe "discover/0" do
    test "returns {:ok, apps} list" do
      {:ok, apps} = AutoDiscovery.discover()
      assert is_list(apps)
      assert length(apps) > 0
    end

    test "each app has required fields" do
      {:ok, apps} = AutoDiscovery.discover()

      Enum.each(apps, fn app ->
        assert is_atom(app.name), "name should be atom: #{inspect(app)}"
        assert is_atom(app.domain), "domain should be atom: #{inspect(app)}"
        assert is_binary(app.path), "path should be string: #{inspect(app)}"
        assert is_list(app.dependencies), "dependencies should be list: #{inspect(app)}"
      end)
    end

    test "apps are sorted by name" do
      {:ok, apps} = AutoDiscovery.discover()
      names = Enum.map(apps, & &1.name)
      assert names == Enum.sort(names)
    end

    test "includes prismatic_supervisor itself" do
      {:ok, apps} = AutoDiscovery.discover()
      names = Enum.map(apps, & &1.name)
      assert :prismatic_supervisor in names
    end

    test "prismatic_supervisor has correct domain classification" do
      {:ok, apps} = AutoDiscovery.discover()
      sup = Enum.find(apps, &(&1.name == :prismatic_supervisor))
      assert sup.domain == :platform
    end

    test "discovers real umbrella dependencies" do
      {:ok, apps} = AutoDiscovery.discover()
      sup = Enum.find(apps, &(&1.name == :prismatic_supervisor))
      assert :prismatic_core in sup.dependencies
    end

    test "all paths point to existing directories" do
      {:ok, apps} = AutoDiscovery.discover()

      Enum.each(apps, fn app ->
        assert File.dir?(app.path),
               "#{app.name} path #{app.path} should be a directory"
      end)
    end
  end

  describe "build_graph/0" do
    test "returns {:ok, graph} map" do
      {:ok, graph} = AutoDiscovery.build_graph()
      assert is_map(graph)
    end

    test "graph keys are app names" do
      {:ok, graph} = AutoDiscovery.build_graph()

      Enum.each(graph, fn {key, deps} ->
        assert is_atom(key)
        assert is_list(deps)
        Enum.each(deps, fn dep -> assert is_atom(dep) end)
      end)
    end

    test "graph includes prismatic_supervisor" do
      {:ok, graph} = AutoDiscovery.build_graph()
      assert Map.has_key?(graph, :prismatic_supervisor)
    end
  end

  describe "domain_summary/0" do
    test "returns list of {domain, count} tuples" do
      summary = AutoDiscovery.domain_summary()
      assert is_list(summary)

      Enum.each(summary, fn {domain, count} ->
        assert is_atom(domain)
        assert is_integer(count)
        assert count > 0
      end)
    end

    test "results are sorted by domain name" do
      summary = AutoDiscovery.domain_summary()
      domains = Enum.map(summary, fn {domain, _} -> domain end)
      assert domains == Enum.sort(domains)
    end

    test "all expected domains are present" do
      summary = AutoDiscovery.domain_summary()
      domain_names = Enum.map(summary, fn {d, _} -> d end)

      # At minimum, platform and core should exist
      assert :platform in domain_names
      assert :core in domain_names
    end

    test "total count matches discover count" do
      {:ok, apps} = AutoDiscovery.discover()
      summary = AutoDiscovery.domain_summary()
      total = summary |> Enum.map(fn {_, count} -> count end) |> Enum.sum()
      assert total == length(apps)
    end
  end
end
