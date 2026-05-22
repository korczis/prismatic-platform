defmodule PrismaticEmbodiment.PersonaCacheTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.PersonaCache
  alias PrismaticEmbodiment.PersonaSignature

  setup do
    # Clear ETS table before each test
    :ets.delete_all_objects(:prismatic_embodiment_persona_cache)
    :ok
  end

  describe "get/1" do
    test "returns :miss for unknown avatar" do
      assert PersonaCache.get(9999) == :miss
    end

    test "returns cached persona signature" do
      sig = PersonaSignature.default_czech()
      PersonaCache.put(1, sig, :infinity)

      assert {:ok, ^sig} = PersonaCache.get(1)
    end
  end

  describe "put/3" do
    test "inserts persona with default TTL" do
      sig = PersonaSignature.default_czech()
      PersonaCache.put(2, sig)

      assert {:ok, _} = PersonaCache.get(2)
    end

    test "inserts persona with :infinity TTL" do
      sig = PersonaSignature.default_czech()
      PersonaCache.put(3, sig, :infinity)

      # Should still be available after immediate re-read
      assert {:ok, ^sig} = PersonaCache.get(3)
    end

    test "respects TTL expiration" do
      sig = PersonaSignature.default_czech()
      PersonaCache.put(4, sig, 50)

      # Wait for TTL to expire with generous safety margin (5x TTL)
      # to avoid scheduler-jitter flakiness on loaded CI
      :timer.sleep(250)

      assert PersonaCache.get(4) == :miss
    end
  end

  describe "invalidate/1" do
    test "deletes cached persona" do
      sig = PersonaSignature.default_czech()
      PersonaCache.put(5, sig, :infinity)

      assert {:ok, _} = PersonaCache.get(5)

      PersonaCache.invalidate(5)

      assert PersonaCache.get(5) == :miss
    end
  end

  describe "clear_expired/0" do
    test "removes expired entries" do
      sig = PersonaSignature.default_czech()

      # Insert expired entry with safety margin (5x TTL)
      PersonaCache.put(6, sig, 50)
      :timer.sleep(250)

      # Insert non-expired entry
      PersonaCache.put(7, sig, :infinity)

      count = PersonaCache.clear_expired()

      assert count >= 1
      assert PersonaCache.get(6) == :miss
      assert {:ok, _} = PersonaCache.get(7)
    end
  end
end
