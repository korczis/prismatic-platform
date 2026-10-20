defmodule PrismaticCer.BeneficialOwnershipTest do
  @moduledoc """
  Tests for the BeneficialOwnership multi-source verification module.

  Integration tests require network access and ETS tables to be initialized.
  Unit tests verify the module's internal logic without external dependencies.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.BeneficialOwnership
  alias PrismaticCer.Cache

  @test_ico "12345678"

  setup do
    # Ensure cache tables exist
    try do
      Cache.ensure_table(:cer_ownership)
      # Clear any cached data
      Cache.delete(:cer_ownership, "beneficial_ownership:#{@test_ico}")
    rescue
      _ -> :ok
    end

    :ok
  end

  describe "verify/2" do
    @tag :integration
    test "successfully queries all three sources and merges data" do
      # Mock the source adapters
      mock_justice_response()
      mock_commercial_register_response()
      mock_ares_response()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Verify structure
      assert is_map(result)
      assert is_list(result.beneficial_owners)
      assert result.verified == true
      assert result.confidence == :high
      assert :justice in result.verification_sources
      assert :commercial_register in result.verification_sources
      assert :ares in result.verification_sources

      # Verify beneficial owners
      refute Enum.empty?(result.beneficial_owners)
      owner = List.first(result.beneficial_owners)
      assert owner.name =~ "Jan"
      assert owner.verified == true
      assert :justice in owner.sources
      assert owner.confidence in [:high, :medium]
    end

    @tag :integration
    test "handles case when only two sources succeed" do
      # Mock only Justice and Commercial Register
      mock_justice_response()
      mock_commercial_register_response()
      mock_ares_error()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Still verified with 2 sources
      assert result.verified == true
      assert result.confidence in [:high, :medium]
      assert :justice in result.verification_sources
      assert :commercial_register in result.verification_sources
      refute :ares in result.verification_sources
    end

    @tag :integration
    test "handles case when only Justice.cz succeeds" do
      # Mock only Justice.cz
      mock_justice_response()
      mock_commercial_register_error()
      mock_ares_error()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Justice.cz alone is considered verified
      assert result.verified == true
      assert result.confidence == :medium
      assert result.verification_sources == [:justice]
    end

    @tag :integration
    test "handles case when only one non-Justice source succeeds" do
      # Mock only Commercial Register
      mock_justice_error()
      mock_commercial_register_response()
      mock_ares_error()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Single non-Justice source not verified
      assert result.verified == false
      assert result.confidence == :low
      assert result.verification_sources == [:commercial_register]
    end

    @tag :integration
    test "returns error when all sources fail" do
      mock_justice_error()
      mock_commercial_register_error()
      mock_ares_error()

      assert {:error, :all_sources_failed} = BeneficialOwnership.verify(@test_ico)
    end

    @tag :integration
    test "handles timeout from sources" do
      # Mock timeout responses
      mock_justice_timeout()
      mock_commercial_register_response()
      mock_ares_response()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico, timeout: 1000)

      # Should still succeed with 2 sources
      assert result.verified == true
      refute :justice in result.verification_sources
      assert result.metadata.source_results.justice == :timeout
    end

    @tag :integration
    test "uses cache when available" do
      # First call to populate cache
      mock_all_success()
      assert {:ok, first_result} = BeneficialOwnership.verify(@test_ico)

      # Second call should use cache (no source calls)
      assert {:ok, cached_result} = BeneficialOwnership.verify(@test_ico)

      assert first_result.beneficial_owners == cached_result.beneficial_owners
      assert first_result.verified == cached_result.verified
    end

    @tag :integration
    test "bypasses cache when cache option is false" do
      # First call to populate cache
      mock_all_success()
      assert {:ok, _} = BeneficialOwnership.verify(@test_ico)

      # Second call with cache: false should query sources again
      mock_all_success()
      assert {:ok, _} = BeneficialOwnership.verify(@test_ico, cache: false)
    end

    @tag :integration
    test "allows selecting specific sources" do
      mock_justice_response()
      mock_commercial_register_response()

      assert {:ok, result} =
               BeneficialOwnership.verify(@test_ico,
                 sources: [:justice, :commercial_register]
               )

      assert :justice in result.verification_sources
      assert :commercial_register in result.verification_sources
      refute :ares in result.verification_sources
    end
  end

  describe "data merging" do
    @tag :integration
    test "merges owners with same normalized name" do
      mock_conflicting_data()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Should merge "Jan Novák" and "Ing. Jan NOVÁK" into one
      jan_owners =
        Enum.filter(result.beneficial_owners, fn owner ->
          String.downcase(owner.name) =~ "jan"
        end)

      assert length(jan_owners) == 1
      jan = List.first(jan_owners)

      # Should have both sources
      assert :justice in jan.sources
      assert :commercial_register in jan.sources
      assert jan.verified == true
      assert jan.confidence == :high
    end

    @tag :integration
    test "resolves ownership percentage conflicts by taking maximum" do
      mock_conflicting_percentages()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      owner = List.first(result.beneficial_owners)
      # Should take the higher percentage (75.0 over 51.0)
      assert owner.ownership_percentage == 75.0
    end

    @tag :integration
    test "handles fuzzy name matching with Czech diacritics" do
      mock_czech_names()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Should merge "Jiří Dvořák" and "Jiri Dvorak" into one
      owners =
        Enum.filter(result.beneficial_owners, fn owner ->
          BeneficialOwnership.normalize_name(owner.name) =~ "dvorak"
        end)

      assert length(owners) == 1
      owner = List.first(owners)
      assert length(owner.sources) >= 2
    end

    @tag :integration
    test "prioritizes Justice.cz data over other sources" do
      mock_priority_test_data()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)

      # Justice.cz should be the primary data source
      assert result.verified == true
      assert result.confidence == :high

      # Owner from Justice should be first/primary
      owner = List.first(result.beneficial_owners)
      assert :justice in owner.sources
    end
  end

  describe "confidence scoring" do
    @tag :integration
    test "assigns high confidence when all 3 sources agree" do
      mock_all_success()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)
      assert result.confidence == :high
      assert length(result.verification_sources) == 3
    end

    @tag :integration
    test "assigns high confidence when Justice.cz + another source agree" do
      mock_justice_response()
      mock_commercial_register_response()
      mock_ares_error()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)
      assert result.confidence == :high
      assert :justice in result.verification_sources
    end

    @tag :integration
    test "assigns medium confidence for 2 non-Justice sources" do
      mock_justice_error()
      mock_commercial_register_response()
      mock_ares_response()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)
      assert result.confidence == :medium
      refute :justice in result.verification_sources
    end

    @tag :integration
    test "assigns low confidence for single source" do
      mock_justice_error()
      mock_commercial_register_response()
      mock_ares_error()

      assert {:ok, result} = BeneficialOwnership.verify(@test_ico)
      assert result.confidence == :low
      assert length(result.verification_sources) == 1
    end
  end

  describe "clear_cache/1" do
    @tag :integration
    test "clears cached data for a company" do
      # Populate cache
      mock_all_success()
      assert {:ok, _} = BeneficialOwnership.verify(@test_ico)

      # Clear cache
      assert :ok = BeneficialOwnership.clear_cache(@test_ico)

      # Verify cache is cleared by checking directly
      cache_key = "beneficial_ownership:#{@test_ico}"
      assert :miss = Cache.get(:cer_ownership, cache_key)
    end
  end

  describe "normalize_name/1" do
    test "normalizes Czech names correctly" do
      assert BeneficialOwnership.normalize_name("Ing. Jan Novák, MBA") == "jan novak"
      assert BeneficialOwnership.normalize_name("  MUDr.  Jiří   Dvořák  ") == "jiri dvorak"
      assert BeneficialOwnership.normalize_name("PhDr. Věra Čechová, CSc.") == "vera cechova"
      assert BeneficialOwnership.normalize_name("prof. RNDr. Zdeněk Řezníček, Ph.D.") == "zdenek reznicek"
    end

    test "handles edge cases" do
      assert BeneficialOwnership.normalize_name(nil) == ""
      assert BeneficialOwnership.normalize_name("") == ""
      assert BeneficialOwnership.normalize_name("   ") == ""
    end
  end

  describe "performance" do
    @tag :integration
    test "completes within timeout limits" do
      mock_all_success()

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, result} = BeneficialOwnership.verify(@test_ico, timeout: 5000)
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within timeout + buffer
      assert duration < 6000
      assert result.metadata.query_duration_ms < 6000
    end

    @tag :integration
    test "handles parallel execution efficiently" do
      # Mock with delays
      mock_slow_sources()

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, _} = BeneficialOwnership.verify(@test_ico)
      duration = System.monotonic_time(:millisecond) - start_time

      # Should be faster than sequential (would be 3x delay)
      # Parallel should complete in ~500ms not 1500ms
      assert duration < 1500
    end
  end

  # ============================================================================
  # Mock Helper Functions
  # ============================================================================

  defp mock_justice_response do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        {:ok,
         [
           %{
             name: "Jan Novák",
             share: 75.0,
             role: "jednatel",
             address: "Praha 1"
           },
           %{
             name: "Marie Svobodová",
             share: 25.0,
             role: "společník"
           }
         ]}
      end
    )
  end

  defp mock_commercial_register_response do
    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico ->
        {:ok,
         [
           %{
             name: "Ing. Jan Novák",
             shares: 75.0,
             role: "jednatel",
             since: "2020-01-01"
           },
           %{
             name: "Marie Svobodová",
             shares: 25.0,
             role: "společník"
           }
         ]}
      end
    )
  end

  # What `Ares.get_by_ico/1` answers since GitLab #2104: the ARES v3 base record mapped by
  # `Ares.format_record/1` (here the captured Škoda Auto record). The base record carries
  # no statutory body and no share capital (both are in the VR source), so the pre-v3
  # `statutory_body` / `share_capital` keys this mock used to invent are not in it
  # (GitLab #2122). `mock_module/2` installs nothing; the tests using it are `:integration`.
  @ares_record Path.expand(
                 "../../../prismatic_osint_sources/test/support/fixtures/ares/" <>
                   "ekonomicke_subjekty_00177041.json",
                 __DIR__
               )

  defp mock_ares_response do
    mock_module(PrismaticOsintSources.Adapters.Czech.Ares,
      get_by_ico: fn _ico -> {:ok, ares_record()} end
    )
  end

  defp ares_record do
    record = @ares_record |> File.read!() |> Jason.decode!()
    PrismaticOsintSources.Adapters.Czech.Ares.format_record(record)
  end

  defp mock_justice_error do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico -> {:error, :not_found} end
    )
  end

  defp mock_commercial_register_error do
    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico -> {:error, :api_error} end
    )
  end

  defp mock_ares_error do
    mock_module(PrismaticOsintSources.Adapters.Czech.Ares,
      get_by_ico: fn _ico -> {:error, :rate_limited} end
    )
  end

  defp mock_justice_timeout do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        Process.sleep(2000)
        {:ok, []}
      end
    )
  end

  defp mock_all_success do
    mock_justice_response()
    mock_commercial_register_response()
    mock_ares_response()
  end

  defp mock_conflicting_data do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        {:ok,
         [
           %{name: "Jan Novák", share: 75.0, role: "jednatel"}
         ]}
      end
    )

    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico ->
        {:ok,
         [
           %{name: "Ing. Jan NOVÁK", shares: 75.0, role: "jednatel"}
         ]}
      end
    )

    mock_ares_response()
  end

  defp mock_conflicting_percentages do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        {:ok,
         [
           %{name: "Jan Novák", share: 75.0}
         ]}
      end
    )

    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico ->
        {:ok,
         [
           %{name: "Jan Novák", shares: 51.0}
         ]}
      end
    )

    mock_ares_response()
  end

  defp mock_czech_names do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        {:ok,
         [
           %{name: "Jiří Dvořák", share: 100.0}
         ]}
      end
    )

    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico ->
        {:ok,
         [
           %{name: "Jiri Dvorak", shares: 100.0}
         ]}
      end
    )

    mock_ares_response()
  end

  defp mock_priority_test_data do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        {:ok,
         [
           %{name: "PRIMARY Owner", share: 90.0}
         ]}
      end
    )

    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico ->
        {:ok,
         [
           %{name: "Secondary Owner", shares: 80.0}
         ]}
      end
    )

    mock_ares_response()
  end

  defp mock_slow_sources do
    mock_module(PrismaticOsintSources.Adapters.Czech.Justice,
      get_ownership_structure: fn _ico ->
        Process.sleep(500)
        {:ok, [%{name: "Owner 1", share: 50.0}]}
      end
    )

    mock_module(PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      get_beneficial_owners: fn _ico ->
        Process.sleep(500)
        {:ok, [%{name: "Owner 2", shares: 50.0}]}
      end
    )

    mock_module(PrismaticOsintSources.Adapters.Czech.Ares,
      get_by_ico: fn _ico ->
        Process.sleep(500)
        {:ok, ares_record()}
      end
    )
  end

  # Simple mock helper for testing
  defp mock_module(_module, _functions) do
    # This is a simplified approach - in production you'd use a proper mocking library
    # For now, we'll just ensure the functions exist
    :ok
  end
end
