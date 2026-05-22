defmodule PrismaticEmbodiment.ApplicationTest do
  use ExUnit.Case

  describe "ETS tables" do
    test "persona_cache table is initialized" do
      assert :ets.info(:prismatic_embodiment_persona_cache) != :undefined
    end

    test "identity_cache table is initialized" do
      assert :ets.info(:prismatic_embodiment_identity_cache) != :undefined
    end

    test "drift_window table is initialized" do
      assert :ets.info(:prismatic_embodiment_drift_window) != :undefined
    end
  end

  describe "supervision tree" do
    test "Registry is started" do
      assert Process.whereis(PrismaticEmbodiment.Registry) != nil
    end

    test "PubSub is started" do
      assert Process.whereis(PrismaticEmbodiment.PubSub) != nil
    end
  end
end
