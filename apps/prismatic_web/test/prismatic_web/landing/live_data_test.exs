defmodule PrismaticWeb.Landing.LiveDataTest do
  @moduledoc """
  Unit tests for the Landing LiveData aggregator.

  Exercises the public shape and fallback guarantees. The whole point of
  this module is that every external call is guarded, so fallbacks must
  be honest maps with predictable shapes — never bare `nil`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Landing.LiveData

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
    test "returns a map with the expected numeric fields even under fallback" do
      stats = LiveData.platform_stats()

      assert is_boolean(stats.ok?)
      assert is_integer(stats.apps) and stats.apps > 0
      assert is_integer(stats.loc) and stats.loc >= 0
      assert is_integer(stats.commands) and stats.commands >= 0
      assert is_integer(stats.source_files) and stats.source_files >= 0
      assert is_integer(stats.test_files) and stats.test_files >= 0
    end
  end

  describe "osint_stats/0" do
    test "always returns :total plus sorted categories" do
      stats = LiveData.osint_stats()

      assert is_integer(stats.total) and stats.total > 0
      assert is_list(stats.categories)
      assert stats.categories != []

      # Categories are sorted by count descending.
      counts = Enum.map(stats.categories, fn {_, n} -> n end)
      assert counts == Enum.sort(counts, :desc)
    end
  end

  describe "blog_stats/0" do
    test "returns the required shape — :total, :categories, :latest, :featured" do
      stats = LiveData.blog_stats()

      assert is_integer(stats.total) and stats.total >= 0
      assert is_list(stats.categories)
      assert is_list(stats.latest)
      assert is_list(stats.featured)
    end
  end

  describe "agent_stats/0" do
    test "returns :total and :status fields even on fallback" do
      stats = LiveData.agent_stats()

      assert is_integer(stats.total) and stats.total > 0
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
      assert truth.count > 100, "PlatformTruth must find >100 .cmd.md files; got #{truth.count}"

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
