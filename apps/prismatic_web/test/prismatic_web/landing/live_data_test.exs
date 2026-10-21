defmodule PrismaticWeb.Landing.LiveDataTest do
  @moduledoc """
  Unit tests for the Landing LiveData aggregator.

  Exercises the public shape and fallback guarantees. Every external call
  is guarded, so fallbacks are maps with predictable shapes, and a count no
  subsystem reported is `nil` (rendered "unknown"), never a placeholder.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Landing.LiveData

  # Stand-ins for PrismaticOsintCore.ToolRegistry, passed to osint_stats/1.
  defmodule WarmRegistry do
    @moduledoc false
    def count_tools, do: 7

    def get_statistics do
      {:ok,
       %{
         total_tools: 7,
         category_distribution: %{global: 4, czech: 2, eu: 1},
         auth_stats: %{required: 1, free: 6},
         api_style_distribution: %{search: 7, provider: 0}
       }}
    end
  end

  defmodule ColdRegistry do
    @moduledoc false
    def count_tools, do: exit({:noproc, {GenServer, :call, [__MODULE__, :count_tools, 5000]}})
    def get_statistics, do: exit({:noproc, {GenServer, :call, [__MODULE__, :get_statistics, 15_000]}})
  end

  defmodule EmptyRegistry do
    @moduledoc false
    def count_tools, do: 0
    def get_statistics, do: {:ok, %{total_tools: 0, category_distribution: %{}}}
  end

  # The literals the landing page used to ship as "live" values (#2145).
  @skeleton_defaults ["128", "552", "94"]

  describe "skeleton/0 (dead render)" do
    test "carries no count: every count is nil and nothing claims a timestamp" do
      s = LiveData.skeleton()

      assert s.platform.ok? == false
      assert s.platform.apps == nil
      assert s.platform.commands == nil
      assert s.platform.source_files == nil
      assert s.platform.test_files == nil
      assert s.osint == %{ok?: false, total: nil, categories: [], by_category: %{}}
      assert s.blog.total == nil
      assert s.agents.total == nil
      assert s.updated_at == nil
    end

    test "headline cards and inline totals render unknown, never the old defaults" do
      s = LiveData.skeleton()
      values = for {_label, value, _href, _tint} <- LiveData.headline_cards(s), do: value

      assert values == List.duplicate(LiveData.unknown_label(), 6)
      assert LiveData.bundle_osint_total(s) == "unknown"
      assert LiveData.bundle_agent_total(s) == "unknown"
      assert LiveData.bundle_app_total(s) == "unknown"

      for literal <- @skeleton_defaults do
        refute literal in values
      end
    end

    test "charts carry no hand-written category split" do
      s = LiveData.skeleton()

      assert LiveData.osint_category_chart(s.osint).data.labels == []

      [dataset] = LiveData.surface_chart(s).data.datasets
      assert Enum.all?(dataset.data, &is_nil/1)
    end
  end

  describe "osint_stats/1 against a registry" do
    test "derives categories from :category_distribution, sorted by count" do
      stats = LiveData.osint_stats(WarmRegistry)

      assert stats.ok? == true
      assert stats.total == 7
      assert stats.categories == [{:global, 4}, {:czech, 2}, {:eu, 1}]
      assert stats.by_category == %{global: 4, czech: 2, eu: 1}
      assert LiveData.osint_domain_count(stats) == 3
    end

    test "a cold registry yields unknown, not the 128 default or a 62/47/12/4/3 split" do
      stats = LiveData.osint_stats(ColdRegistry)

      assert stats == %{ok?: false, total: nil, categories: [], by_category: %{}}
      assert LiveData.osint_domain_count(stats) == nil
      assert LiveData.bundle_osint_total(%{osint: stats}) == "unknown"
    end

    test "a registry with zero tools is treated as cold" do
      assert %{ok?: false, total: nil, categories: []} = LiveData.osint_stats(EmptyRegistry)
    end

    test "a module that is not loaded yields unknown" do
      assert %{ok?: false, total: nil} = LiveData.osint_stats(PrismaticWeb.Landing.NoSuchRegistry)
    end
  end

  describe "osint_categories/1" do
    test "reads only :category_distribution and drops non-positive counts" do
      assert LiveData.osint_categories(%{category_distribution: %{us: 1, uk: 1, czech: 0, eu: :x}}) ==
               [{:uk, 1}, {:us, 1}]
    end

    test "any other statistics shape yields no categories" do
      assert LiveData.osint_categories(%{by_category: %{global: 62}}) == []
      assert LiveData.osint_categories(%{categories: [global: 62]}) == []
      assert LiveData.osint_categories(%{}) == []
    end
  end

  describe "platform map shape" do
    # The page reads exactly these keys; :loc and :mix_tasks are gone, and a
    # template read of a missing key would raise KeyError (the #2144 class).
    test "skeleton/0 and platform_stats/0 carry the same platform keys" do
      keys = [:apps, :commands, :ok?, :source_files, :test_files]

      assert LiveData.skeleton().platform |> Map.keys() |> Enum.sort() == keys
      assert LiveData.platform_stats_from_truth(%{}) |> Map.keys() |> Enum.sort() == keys
      assert LiveData.skeleton().updated_at == nil
    end
  end

  describe "platform_stats_from_truth/1" do
    test "nil (PlatformTruth unavailable) yields nil counts" do
      assert LiveData.platform_stats_from_truth(nil) == %{
               ok?: false,
               apps: nil,
               commands: nil,
               source_files: nil,
               test_files: nil
             }
    end

    test "an empty or unrecognised snapshot is not reported as healthy" do
      for truth <- [%{}, %{apps: :n_a, unrelated: %{count: 3}}] do
        stats = LiveData.platform_stats_from_truth(truth)

        assert stats.ok? == false, inspect(truth)
        assert Enum.all?([stats.apps, stats.commands, stats.source_files, stats.test_files], &is_nil/1)
      end
    end

    test "reads counts from the snapshot and leaves missing ones nil" do
      truth = %{apps: %{count: 97}, commands: %{count: 233}, source_files: %{count: 0}}

      assert LiveData.platform_stats_from_truth(truth) == %{
               ok?: true,
               apps: 97,
               commands: 233,
               source_files: 0,
               test_files: nil
             }
    end
  end

  describe "degrade_on_cold/2" do
    import ExUnit.CaptureLog

    test "cold-start failures fall back and are logged" do
      cold = [
        fn -> raise UndefinedFunctionError, module: Missing, function: :get, arity: 0 end,
        fn -> raise ArgumentError, "the table identifier does not refer to an existing ETS table" end,
        fn -> raise File.Error, reason: :enoent, action: "list directory", path: "apps" end,
        fn -> exit(:noproc) end
      ]

      for reader <- cold do
        log =
          capture_log(fn ->
            assert LiveData.degrade_on_cold(reader, fn -> :fallback end) == :fallback
          end)

        assert log =~ "PlatformTruth reader degraded"
      end
    end

    test "a measured result passes through without a fallback" do
      assert LiveData.degrade_on_cold(fn -> %{apps: %{count: 3}} end, fn -> :fallback end) ==
               %{apps: %{count: 3}}
    end

    test "any other exception is a bug and propagates" do
      assert_raise KeyError, fn ->
        LiveData.degrade_on_cold(fn -> raise KeyError, key: :apps, term: %{} end, fn ->
          :fallback
        end)
      end

      assert_raise RuntimeError, fn ->
        LiveData.degrade_on_cold(fn -> raise "broken reader" end, fn -> :fallback end)
      end
    end
  end

  describe "format_count/1" do
    test "nil is unknown; integers keep the thousands rule" do
      assert LiveData.format_count(nil) == "unknown"
      assert LiveData.format_count(97) == "97"
      assert LiveData.format_count(12_345) == "12,345"
      assert LiveData.format_count(:other) == "—"
    end
  end

  describe "bundle/0" do
    test "returns a map with the four top-level data sections and an updated_at" do
      bundle = LiveData.bundle()

      assert is_map(bundle)
      assert Map.has_key?(bundle, :platform)
      assert Map.has_key?(bundle, :osint)
      assert Map.has_key?(bundle, :blog)
      assert Map.has_key?(bundle, :agents)
      assert %DateTime{} = bundle.updated_at
    end
  end

  describe "platform_stats/0" do
    test "returns the expected count fields, each a non-negative integer or nil" do
      stats = LiveData.platform_stats()

      assert is_boolean(stats.ok?)

      for key <- [:apps, :commands, :source_files, :test_files] do
        value = Map.fetch!(stats, key)
        assert is_nil(value) or (is_integer(value) and value >= 0), "#{key}: #{inspect(value)}"
      end
    end
  end

  describe "osint_stats/0" do
    # Without this, a renamed or unloaded default registry degrades into the
    # "unknown" state the test below accepts as valid, and nothing fails.
    test "the default registry is loaded and exports the functions osint_stats/1 calls" do
      registry = LiveData.default_registry()

      assert registry == PrismaticOsintCore.ToolRegistry
      assert Code.ensure_loaded?(registry)
      assert function_exported?(registry, :count_tools, 0)
      assert function_exported?(registry, :get_statistics, 0)
    end

    test "returns a measured total with sorted categories, or unknown when cold" do
      stats = LiveData.osint_stats()

      if stats.ok? do
        assert is_integer(stats.total) and stats.total > 0
        assert stats.categories != [], "a warm registry must report categories"
        counts = Enum.map(stats.categories, fn {_, n} -> n end)
        assert counts == Enum.sort(counts, :desc)
      else
        assert stats.total == nil
        assert stats.categories == []
      end
    end
  end

  describe "blog_stats/0" do
    test "returns the required shape — :total, :categories, :latest, :featured" do
      stats = LiveData.blog_stats()

      assert is_nil(stats.total) or (is_integer(stats.total) and stats.total >= 0)
      assert is_list(stats.categories)
      assert is_list(stats.latest)
      assert is_list(stats.featured)
    end
  end

  describe "agent_stats/0" do
    test "returns :total (positive integer or nil) and :status even on fallback" do
      stats = LiveData.agent_stats()

      assert is_nil(stats.total) or (is_integer(stats.total) and stats.total > 0)
      assert stats.ok? == is_integer(stats.total)
      assert is_atom(stats.status)
    end
  end

  describe "headline_cards/1" do
    test "returns six tuples of {label, value_string, href, tint}" do
      cards = LiveData.headline_cards(LiveData.bundle())

      assert length(cards) == 6

      for {label, value, href, tint} <- cards do
        assert is_binary(label)
        assert is_binary(value)
        assert is_binary(href) or is_nil(href)
        assert tint in [:red, :white]
      end
    end
  end

  describe "chart spec helpers" do
    setup do
      {:ok, bundle: LiveData.bundle()}
    end

    test "surface_chart/1 returns a Chart.js-shaped map", %{bundle: b} do
      spec = LiveData.surface_chart(b)

      assert spec.type == "bar"
      assert is_list(spec.data.labels)
      assert length(spec.data.datasets) == 1
      assert spec.options.scales.y.type == "logarithmic"
    end

    test "osint_category_chart/1 returns a horizontal bar with disabled legend", %{bundle: b} do
      spec = LiveData.osint_category_chart(b.osint)

      assert spec.type == "bar"
      assert spec.options.indexAxis == "y"
      assert spec.options.plugins.legend.display == false
    end

    test "blog_category_chart/1 returns a doughnut with right-side legend", %{bundle: b} do
      spec = LiveData.blog_category_chart(b.blog)

      assert spec.type == "doughnut"
      assert spec.options.plugins.legend.position == "right"
    end
  end

  describe "pre-formatted accessor helpers" do
    test "bundle_osint_total/1 + bundle_agent_total/1 + bundle_app_total/1 return strings" do
      b = LiveData.bundle()

      assert is_binary(LiveData.bundle_osint_total(b))
      assert is_binary(LiveData.bundle_agent_total(b))
      assert is_binary(LiveData.bundle_app_total(b))
    end

    test "accessors return em-dash placeholder when shape mismatches" do
      assert LiveData.bundle_osint_total(%{}) == "—"
      assert LiveData.bundle_agent_total(%{}) == "—"
      assert LiveData.bundle_app_total(%{}) == "—"
    end

    test "four-digit integers are returned without thousands separator" do
      # Regression: preserve number fidelity for small values
      bundle = %{
        platform: %{apps: 94},
        osint: %{total: 128},
        agents: %{total: 552}
      }

      assert LiveData.bundle_app_total(bundle) == "94"
      assert LiveData.bundle_osint_total(bundle) == "128"
      assert LiveData.bundle_agent_total(bundle) == "552"
    end

    test "five-plus-digit integers get thousands separators" do
      bundle = %{
        platform: %{apps: 15_334},
        osint: %{total: 10_200},
        agents: %{total: 100_000}
      }

      assert LiveData.bundle_app_total(bundle) == "15,334"
      assert LiveData.bundle_osint_total(bundle) == "10,200"
      assert LiveData.bundle_agent_total(bundle) == "100,000"
    end
  end

  describe "NCLB regression: stats backed by PlatformTruth (filesystem)" do
    @moduletag :nclb

    test "agent count matches PlatformTruth.compute_agents/0 (no hardcoded vanity)" do
      truth = Prismatic.NCLB.PlatformTruth.compute_agents()
      bundle = LiveData.bundle()

      assert is_integer(truth.count)
      assert truth.count > 100, "PlatformTruth must find >100 .agent.md files; got #{truth.count}"

      assert bundle.agents.total == truth.count,
             "LiveData.agents.total (#{bundle.agents.total}) must match " <>
               "PlatformTruth.compute_agents/0 (#{truth.count}). " <>
               "If they differ, LiveData has drifted from filesystem reality (NCLB violation)."
    end

    test "command count matches PlatformTruth.compute_commands/0 (no hardcoded vanity)" do
      truth = Prismatic.NCLB.PlatformTruth.compute_commands()
      bundle = LiveData.bundle()

      assert is_integer(truth.count)
      assert truth.count > 100, "PlatformTruth must find >100 .md files; got #{truth.count}"

      assert bundle.platform.commands == truth.count,
             "LiveData.platform.commands (#{bundle.platform.commands}) must match " <>
               "PlatformTruth.compute_commands/0 (#{truth.count}). " <>
               "If they differ, LiveData has drifted from filesystem reality (NCLB violation)."
    end

    test "app count matches PlatformTruth.compute_apps/0 (filesystem reality)" do
      truth = Prismatic.NCLB.PlatformTruth.compute_apps()
      bundle = LiveData.bundle()

      assert is_integer(truth.count)
      assert truth.count > 50, "PlatformTruth must find >50 umbrella apps; got #{truth.count}"

      assert bundle.platform.apps == truth.count,
             "LiveData.platform.apps (#{bundle.platform.apps}) must match " <>
               "PlatformTruth.compute_apps/0 (#{truth.count})."
    end

    test "source_files count matches PlatformTruth.compute_source_files/0" do
      truth = Prismatic.NCLB.PlatformTruth.compute_source_files()
      bundle = LiveData.bundle()

      assert is_integer(truth.count)

      assert bundle.platform.source_files == truth.count,
             "LiveData.platform.source_files (#{bundle.platform.source_files}) must match " <>
               "PlatformTruth.compute_source_files/0 (#{truth.count})."
    end
  end
end
