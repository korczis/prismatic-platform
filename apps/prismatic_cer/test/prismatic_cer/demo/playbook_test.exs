defmodule PrismaticCer.Demo.PlaybookTest do
  @moduledoc """
  Tests for `PrismaticCer.Demo.Playbook` entity loading. The demo entities are read from
  `priv/demo/demo_entities.json` and cached in `:cer_cache` for 24 hours; `Cache.put/4` takes
  seconds, and the module passed `:timer.hours(24)` (milliseconds), which kept them for about
  2.7 years (GitLab #2120).
  """

  # `async: false`: the demo entities live under one shared key in `:cer_cache`.
  use ExUnit.Case, async: false

  alias PrismaticCer.Cache
  alias PrismaticCer.Demo.Playbook

  setup do
    previous = Cache.get(:cer_cache, :demo_entities)
    Cache.delete(:cer_cache, :demo_entities)

    on_exit(fn ->
      case previous do
        {:ok, data} -> Cache.put(:cer_cache, :demo_entities, data)
        :miss -> Cache.delete(:cer_cache, :demo_entities)
      end
    end)
  end

  describe "get_entities/0" do
    test "reads the demo companies and persons from the bundled file" do
      assert {:ok, %{companies: [_ | _], persons: [_ | _]}} = Playbook.get_entities()
    end

    test "caches the loaded file for 24 hours, in seconds" do
      assert {:ok, _entities} = Playbook.get_entities()

      [{:demo_entities, _data, expires_at}] = :ets.lookup(:cer_cache, :demo_entities)
      remaining = expires_at - System.monotonic_time(:second)

      assert remaining <= 24 * 60 * 60
      assert remaining > 24 * 60 * 60 - 60
    end
  end

  describe "get_entity/1" do
    test "an unknown entity is :not_found" do
      assert Playbook.get_entity("no-such-demo-entity") == {:error, :not_found}
    end
  end
end
