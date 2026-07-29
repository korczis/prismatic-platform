defmodule Prismatic.Mycelium.RealSourcesNetworkBranchTest do
  @moduledoc """
  Coverage for the measured (`:network`) branch of `RealSources.patterns/1`.

  🇨🇿 Proč tento test existuje:
    Meta-registry záměrně NENÍ dependencí `:prismatic` (deklarace by uzavřela cyklus
    prismatic_meta_registry -> prismatic_academy -> prismatic), takže se dosahuje
    reflektivně. Když ale běží suite tohoto appu samostatně, `Process.whereis/1` vrací
    vždy nil a `patterns/1` vždy skončí na `{:error, :unavailable}`. Testy, které tuhle
    větev berou jako průchod, pak celou funkci „wire mycelium to real data" nepokrývají
    vůbec — přejmenovaná funkce nebo změněný tvar návratu by prošly bez povšimnutí.

  This suite points `:mycelium_meta_registry` and `:mycelium_meta_registry_api` at a
  stub, so the measured branch runs for real and its arithmetic is asserted against
  hand-computed values.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.RealSources

  defmodule StubRegistryApi do
    @moduledoc false

    def get_all_entities(_opts) do
      {:ok,
       [
         # mean(2/2, 1/2) = 0.75
         %{slug: "beta", type: :analyzer, capabilities: [:common, :rare]},
         # mean(2/2) = 1.0
         %{slug: "alpha", type: :collector, capabilities: [:common]},
         # no capabilities -> honest 0.0
         %{slug: "gamma", type: :sink, capabilities: []}
       ]}
    end

    def get_statistics do
      {:ok, %{by_capability: %{common: 2, rare: 1}}}
    end
  end

  defmodule BrokenRegistryApi do
    @moduledoc false
    def get_all_entities(_opts), do: {:error, :boom}
    def get_statistics, do: {:ok, %{by_capability: %{}}}
  end

  setup do
    stub_name = :real_sources_stub_registry

    holder = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(holder, stub_name)

    Application.put_env(:prismatic, :mycelium_meta_registry, stub_name)
    Application.put_env(:prismatic, :mycelium_meta_registry_api, StubRegistryApi)

    on_exit(fn ->
      Application.delete_env(:prismatic, :mycelium_meta_registry)
      Application.delete_env(:prismatic, :mycelium_meta_registry_api)
      if Process.alive?(holder), do: Process.exit(holder, :kill)
    end)

    {:ok, stub_name: stub_name}
  end

  describe "patterns/1 measured branch" do
    test "returns patterns from the registry rather than the unavailable fallback" do
      assert {:ok, patterns} = RealSources.patterns()

      # The whole point: this must NOT be the {:error, :unavailable} path.
      assert length(patterns) == 3
      assert Enum.all?(patterns, &(&1.source == :meta_registry))
    end

    test "confidence is the mean capability frequency, normalised by the busiest one" do
      assert {:ok, patterns} = RealSources.patterns()

      by_slug = Map.new(patterns, &{&1.entity_slug, &1})

      # max_freq is 2 (:common). alpha has [:common] -> 2/2 = 1.0
      assert by_slug["alpha"].confidence == 1.0
      # beta has [:common, :rare] -> mean(2/2, 1/2) = 0.75
      assert by_slug["beta"].confidence == 0.75
      # gamma has no capabilities -> honest zero, not a placeholder
      assert by_slug["gamma"].confidence == 0.0
    end

    test "patterns are sorted by descending confidence" do
      assert {:ok, patterns} = RealSources.patterns()

      confidences = Enum.map(patterns, & &1.confidence)
      assert confidences == Enum.sort(confidences, :desc)
    end

    test "carries entity identity and capability count through" do
      assert {:ok, patterns} = RealSources.patterns()
      by_slug = Map.new(patterns, &{&1.entity_slug, &1})

      assert by_slug["beta"].type == :analyzer
      assert by_slug["beta"].capabilities == [:common, :rare]
      assert by_slug["beta"].participants == 2
      assert %DateTime{} = by_slug["beta"].detected_at
    end

    test "respects the limit option" do
      assert {:ok, patterns} = RealSources.patterns(limit: 2)
      assert length(patterns) == 2

      # The two highest-confidence entities survive the cut.
      assert Enum.map(patterns, & &1.entity_slug) == ["alpha", "beta"]
    end
  end

  describe "patterns/1 failure handling" do
    test "falls back to :unavailable when the registry API errors" do
      Application.put_env(:prismatic, :mycelium_meta_registry_api, BrokenRegistryApi)

      assert {:error, :unavailable} = RealSources.patterns()
    end

    test "falls back to :unavailable when the registry process is not running", %{
      stub_name: stub_name
    } do
      Process.unregister(stub_name)

      assert {:error, :unavailable} = RealSources.patterns()
    end
  end
end
