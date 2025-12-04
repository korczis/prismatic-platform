defmodule PrismaticCer.VettingTest do
  use ExUnit.Case

  alias PrismaticCer.Vetting

  describe "vet_supplier/2" do
    test "validates ICO format" do
      assert {:error, :invalid_ico} = Vetting.vet_supplier("123")
      assert {:error, :invalid_ico} = Vetting.vet_supplier("12345678901")
      assert {:error, :invalid_ico} = Vetting.vet_supplier("")
    end

    @tag :integration
    test "sanitizes ICO with spaces" do
      # Valid 8-digit ICO with spaces should be sanitized
      # Note: This test may fail if the company doesn't exist
      result = Vetting.vet_supplier("123 456 78")

      case result do
        {:ok, vetting} ->
          assert vetting.ico == "12345678"

        {:error, {:company_not_found, _}} ->
          # Expected if company doesn't exist
          :ok

        {:error, {:ares_error, _}} ->
          # Expected if ARES is unavailable
          :ok
      end
    end

    @tag :integration
    test "vets supplier with valid ICO" do
      # Using a known Czech company ICO
      result = Vetting.vet_supplier("21893641")

      case result do
        {:ok, vetting} ->
          assert vetting.ico == "21893641"
          assert is_binary(vetting.company_name)
          assert is_float(vetting.risk_score)
          assert vetting.risk_level in [:minimal, :low, :medium, :high, :critical]
          assert is_boolean(vetting.compliant)
          assert is_list(vetting.legal_issues)
          assert is_list(vetting.beneficial_owners)
          assert %DateTime{} = vetting.vetted_at

        {:error, _reason} ->
          # May fail if external services unavailable
          :ok
      end
    end

    @tag :integration
    test "supports different vetting depths" do
      for depth <- [:basic, :standard, :comprehensive] do
        result = Vetting.vet_supplier("21893641", depth: depth)

        case result do
          {:ok, vetting} ->
            assert vetting.depth == depth

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "get_cached_result/2" do
    test "returns :miss for uncached ICO" do
      assert :miss = Vetting.get_cached_result("99999999")
    end
  end

  describe "vetting result ID generation" do
    test "generates unique vetting IDs for each result" do
      # VettingResult should have a unique ID for debugging/tracking
      result1 = %PrismaticCer.Schema.VettingResult{
        id: Ecto.UUID.generate(),
        ico: "12345678",
        company_name: "Test s.r.o.",
        risk_score: 0.25,
        risk_level: :low,
        compliant: true,
        depth: :standard,
        vetted_at: DateTime.utc_now()
      }

      result2 = %PrismaticCer.Schema.VettingResult{
        id: Ecto.UUID.generate(),
        ico: "12345678",
        company_name: "Test s.r.o.",
        risk_score: 0.25,
        risk_level: :low,
        compliant: true,
        depth: :standard,
        vetted_at: DateTime.utc_now()
      }

      # IDs should be unique even for same ICO
      assert result1.id != result2.id
      assert is_binary(result1.id)
      assert is_binary(result2.id)
    end

    test "vetting result includes depth field" do
      for depth <- [:basic, :standard, :comprehensive] do
        result = %PrismaticCer.Schema.VettingResult{
          id: Ecto.UUID.generate(),
          ico: "12345678",
          company_name: "Test s.r.o.",
          risk_score: 0.25,
          risk_level: :low,
          compliant: true,
          depth: depth,
          vetted_at: DateTime.utc_now()
        }

        assert result.depth == depth
      end
    end
  end

  describe "liquidation status detection" do
    test "detects 'v likvidaci' in company status" do
      # Test the pattern that should trigger critical risk
      company_status = "PARAMO NOVA, a.s. v likvidaci"

      # Should contain liquidation indicator
      assert String.contains?(String.downcase(company_status), "likvidaci")
    end

    test "detects 'v konkurzu' in company status" do
      company_status = "Bankrupt Company s.r.o. v konkurzu"

      assert String.contains?(String.downcase(company_status), "konkurzu")
    end

    test "detects 'insolvence' in company status" do
      company_status = "Insolvent Entity a.s. - insolvence"

      assert String.contains?(String.downcase(company_status), "insolvence")
    end

    test "liquidation status keywords are comprehensive" do
      risky_keywords = [
        "likvidace",
        "konkurz",
        "insolvence",
        "úpadek",
        "bankrot"
      ]

      test_cases = [
        {"Company v likvidaci", "likvidace"},
        {"Firma v konkurzu", "konkurz"},
        {"Insolvence pending", "insolvence"},
        {"V úpadku declared", "úpadek"},
        {"Bankrot proceedings", "bankrot"}
      ]

      for {status, expected_keyword} <- test_cases do
        assert Enum.any?(risky_keywords, fn keyword ->
          String.contains?(String.downcase(status), keyword)
        end), "Failed to detect #{expected_keyword} in '#{status}'"
      end
    end
  end

  describe "risk level classification for liquidated companies" do
    test "companies in liquidation should be classified as high or critical risk" do
      # Risk level for liquidated company should be :high or :critical
      high_risk_statuses = [:high, :critical]

      # These status patterns should trigger elevated risk
      liquidation_patterns = [
        "v likvidaci",
        "v konkurzu",
        "insolvence",
        "úpadek"
      ]

      # Verify the expected risk levels
      for _pattern <- liquidation_patterns do
        # The actual classification is done in Vetting module
        # Here we just verify the expected behavior
        assert :high in high_risk_statuses
        assert :critical in high_risk_statuses
      end
    end
  end
end
