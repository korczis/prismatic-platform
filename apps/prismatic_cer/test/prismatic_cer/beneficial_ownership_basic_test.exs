defmodule PrismaticCer.BeneficialOwnershipBasicTest do
  @moduledoc """
  Basic tests for BeneficialOwnership module functionality.
  These tests focus on the module logic without external dependencies.
  """
  use ExUnit.Case, async: false

  alias PrismaticCer.BeneficialOwnership
  alias PrismaticCer.Cache

  describe "name normalization" do
    test "normalizes Czech names correctly" do
      assert BeneficialOwnership.normalize_name("Ing. Jan Novák, MBA") == "jan novak"
      assert BeneficialOwnership.normalize_name("  MUDr.  Jiří   Dvořák  ") == "jiri dvorak"
      assert BeneficialOwnership.normalize_name("PhDr. Věra Čechová, CSc.") == "vera cechova"
      assert BeneficialOwnership.normalize_name("prof. RNDr. Zdeněk Řezníček, Ph.D.") == "zdenek reznicek"
    end

    test "removes various titles" do
      assert BeneficialOwnership.normalize_name("Bc. Karel") == "karel"
      assert BeneficialOwnership.normalize_name("Mgr. Anna") == "anna"
      assert BeneficialOwnership.normalize_name("JUDr. Petr") == "petr"
      assert BeneficialOwnership.normalize_name("MUDr. Eva") == "eva"
      assert BeneficialOwnership.normalize_name("RNDr. Tomáš") == "tomas"
      assert BeneficialOwnership.normalize_name("Doc. Martin") == "martin"
      assert BeneficialOwnership.normalize_name("Prof. Lenka") == "lenka"
    end

    test "handles Czech diacritics" do
      assert BeneficialOwnership.normalize_name("Čáp") == "cap"
      assert BeneficialOwnership.normalize_name("Šťastný") == "stastny"
      assert BeneficialOwnership.normalize_name("Žížala") == "zizala"
      assert BeneficialOwnership.normalize_name("Řízek") == "rizek"
      assert BeneficialOwnership.normalize_name("Ďábel") == "dabel"
      assert BeneficialOwnership.normalize_name("Ňouma") == "nouma"
      assert BeneficialOwnership.normalize_name("Ťukálek") == "tukalek"
      assert BeneficialOwnership.normalize_name("Kůň") == "kun"
      assert BeneficialOwnership.normalize_name("Průša") == "prusa"
    end

    test "normalizes multiple spaces" do
      assert BeneficialOwnership.normalize_name("Jan    Novák") == "jan novak"
      assert BeneficialOwnership.normalize_name("   Marie   Svobodová   ") == "marie svobodova"
    end

    test "handles edge cases" do
      assert BeneficialOwnership.normalize_name(nil) == ""
      assert BeneficialOwnership.normalize_name("") == ""
      assert BeneficialOwnership.normalize_name("   ") == ""
    end

    test "handles combined titles and degrees" do
      assert BeneficialOwnership.normalize_name("Ing. Jan Novák, Ph.D., MBA") == "jan novak"
      assert BeneficialOwnership.normalize_name("prof. Ing. Marie Svobodová, CSc.") == "marie svobodova"
      assert BeneficialOwnership.normalize_name("MUDr. Bc. Pavel Černý, MBA") == "pavel cerny"
    end
  end

  describe "cache operations" do
    setup do
      # Ensure cache table exists
      Cache.ensure_table(:cer_ownership)
      :ok
    end

    test "clear_cache/1 clears cached data" do
      ico = "12345678"
      cache_key = "beneficial_ownership:#{ico}"

      # Put some test data in cache
      Cache.put(:cer_ownership, cache_key, %{test: "data"})

      # Verify it's there
      assert {:ok, %{test: "data"}} = Cache.get(:cer_ownership, cache_key)

      # Clear cache
      assert :ok = BeneficialOwnership.clear_cache(ico)

      # Verify it's gone
      assert :miss = Cache.get(:cer_ownership, cache_key)
    end

    test "cache key format is consistent" do
      ico1 = "12345678"
      ico2 = "87654321"

      # Clear both
      BeneficialOwnership.clear_cache(ico1)
      BeneficialOwnership.clear_cache(ico2)

      # Put test data with expected keys
      Cache.put(:cer_ownership, "beneficial_ownership:#{ico1}", %{ico: ico1})
      Cache.put(:cer_ownership, "beneficial_ownership:#{ico2}", %{ico: ico2})

      # Verify we can get them back
      assert {:ok, %{ico: ^ico1}} = Cache.get(:cer_ownership, "beneficial_ownership:#{ico1}")
      assert {:ok, %{ico: ^ico2}} = Cache.get(:cer_ownership, "beneficial_ownership:#{ico2}")
    end
  end

  describe "module structure" do
    test "module exports expected functions" do
      # Public functions
      assert function_exported?(BeneficialOwnership, :verify, 1)
      assert function_exported?(BeneficialOwnership, :verify, 2)
      assert function_exported?(BeneficialOwnership, :clear_cache, 1)
      assert function_exported?(BeneficialOwnership, :normalize_name, 1)
    end

    test "verify function accepts options" do
      # This will fail but we're testing the function accepts options
      result = BeneficialOwnership.verify("invalid",
        timeout: 1,
        cache: false,
        sources: []
      )

      # Should return error for empty sources
      assert {:error, :all_sources_failed} = result
    end
  end
end
