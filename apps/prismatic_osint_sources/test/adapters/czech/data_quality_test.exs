defmodule PrismaticOsintSources.Adapters.Czech.DataQualityTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.DataQuality

  describe "validate_ico/1" do
    test "validates correct ICO with check digit" do
      # Known valid ICOs
      assert {:ok, true} = DataQuality.validate_ico("27082440")
    end

    test "rejects invalid ICO with wrong check digit" do
      assert {:ok, false} = DataQuality.validate_ico("12345678")
    end

    test "handles ICO with leading zeros" do
      # Short ICO should be padded
      result = DataQuality.validate_ico("1234567")
      assert {:ok, _valid} = result
    end

    test "rejects non-numeric ICO" do
      assert {:error, :invalid_format} = DataQuality.validate_ico("ABCDEFGH")
    end

    test "rejects all-zero ICO" do
      assert {:error, :invalid_ico} = DataQuality.validate_ico("00000000")
    end

    test "handles ICO with spaces" do
      # Spaces should be stripped
      result = DataQuality.validate_ico("270 824 40")
      assert {:ok, _valid} = result
    end

    test "rejects non-string input" do
      assert {:error, :invalid_format} = DataQuality.validate_ico(12_345_678)
    end
  end

  describe "validate_dic/1" do
    test "validates DIC with CZ prefix and valid ICO" do
      result = DataQuality.validate_dic("CZ27082440")
      assert {:ok, _} = result
    end

    test "rejects DIC without CZ prefix" do
      assert {:error, :invalid_prefix} = DataQuality.validate_dic("DE12345678")
    end

    test "handles lowercase prefix" do
      result = DataQuality.validate_dic("cz27082440")
      assert {:ok, _} = result
    end

    test "rejects invalid format" do
      assert {:error, :invalid_format} = DataQuality.validate_dic("CZ123")
    end
  end

  describe "normalize_company_name/1" do
    test "extracts legal form from company name" do
      assert {:ok, result} = DataQuality.normalize_company_name("Navigara AI, s.r.o.")
      assert result.legal_form == "s.r.o."
      assert result.normalized == "Navigara AI"
    end

    test "handles a.s. legal form" do
      assert {:ok, result} = DataQuality.normalize_company_name("ČEZ, a.s.")
      assert result.legal_form == "a.s."
    end

    test "normalizes all-caps names" do
      assert {:ok, result} = DataQuality.normalize_company_name("NAVIGARA AI, s.r.o.")
      assert result.normalized == "Navigara AI"
    end

    test "preserves mixed case names" do
      assert {:ok, result} = DataQuality.normalize_company_name("MyCompany, s.r.o.")
      assert result.normalized == "MyCompany"
    end

    test "generates searchable form without diacritics" do
      assert {:ok, result} = DataQuality.normalize_company_name("Česká Spořitelna, a.s.")
      assert is_binary(result.searchable)
      # Searchable should not contain diacritics
      refute String.contains?(result.searchable, "č")
      refute String.contains?(result.searchable, "ř")
    end

    test "preserves original" do
      original = "Test Company, s.r.o."
      assert {:ok, result} = DataQuality.normalize_company_name(original)
      assert result.original == original
    end

    test "rejects empty name" do
      assert {:error, :empty_name} = DataQuality.normalize_company_name("")
    end

    test "rejects non-string input" do
      assert {:error, :invalid_input} = DataQuality.normalize_company_name(123)
    end
  end

  describe "normalize_address/1" do
    test "normalizes PSC format" do
      assert {:ok, result} =
               DataQuality.normalize_address(%{
                 street: "Václavské náměstí 1",
                 city: "Praha 1",
                 psc: "11000"
               })

      assert result.psc_formatted == "110 00"
      assert result.psc_valid == true
      assert result.country == "CZ"
    end

    test "handles PSC with spaces" do
      assert {:ok, result} =
               DataQuality.normalize_address(%{
                 street: "Test",
                 city: "Brno",
                 psc: "602 00"
               })

      assert result.psc == "60200"
      assert result.psc_valid == true
    end

    test "detects invalid PSC" do
      assert {:ok, result} =
               DataQuality.normalize_address(%{
                 street: "Test",
                 city: "Test",
                 psc: "123"
               })

      assert result.psc_valid == false
    end

    test "builds full address" do
      assert {:ok, result} =
               DataQuality.normalize_address(%{
                 street: "Karlova 5",
                 city: "Praha 1",
                 psc: "11000"
               })

      assert is_binary(result.full_address)
      assert String.contains?(result.full_address, "Karlova 5")
    end
  end

  describe "quality_score/1" do
    test "scores complete data highly" do
      data = %{
        ico: "27082440",
        name: "Test Company s.r.o.",
        status: "active",
        address: %{street: "Test 1", city: "Praha", psc: "11000"},
        legal_form: "s.r.o.",
        incorporation_date: "2020-01-01",
        last_updated: DateTime.utc_now()
      }

      assert {:ok, quality} = DataQuality.quality_score(data)
      assert quality.score > 0.5
      assert is_binary(quality.grade)
      assert is_list(quality.issues)
    end

    test "penalizes missing required fields" do
      data = %{name: "Test"}

      assert {:ok, quality} = DataQuality.quality_score(data)
      assert quality.score < 0.7

      # Should have issues for missing ICO and status
      missing_fields = Enum.filter(quality.issues, fn i -> i.code == "MISSING_REQUIRED" end)
      assert length(missing_fields) > 0
    end

    test "detects invalid ICO" do
      data = %{
        ico: "INVALID",
        name: "Test",
        status: "active"
      }

      assert {:ok, quality} = DataQuality.quality_score(data)
      invalid_ico_issues = Enum.filter(quality.issues, fn i -> i.code == "INVALID_ICO_FORMAT" end)
      assert length(invalid_ico_issues) > 0
    end

    test "returns field-level scores" do
      data = %{ico: "27082440", name: "Test", status: "active"}

      assert {:ok, quality} = DataQuality.quality_score(data)
      assert is_map(quality.field_scores)
      assert Map.has_key?(quality.field_scores, :completeness)
      assert Map.has_key?(quality.field_scores, :validity)
      assert Map.has_key?(quality.field_scores, :freshness)
      assert Map.has_key?(quality.field_scores, :consistency)
    end
  end

  describe "cross_registry_check/2" do
    test "detects name discrepancies" do
      source1 = %{name: "Navigara AI s.r.o.", status: "active", ico: "21893641"}
      source2 = %{name: "Different Company a.s.", status: "active", ico: "21893641"}

      assert {:ok, discrepancies} = DataQuality.cross_registry_check(source1, source2)
      name_issues = Enum.filter(discrepancies, fn d -> d.field == :name end)
      assert length(name_issues) > 0
    end

    test "detects status discrepancies" do
      source1 = %{name: "Test s.r.o.", status: "active", ico: "21893641"}
      source2 = %{name: "Test s.r.o.", status: "dissolved", ico: "21893641"}

      assert {:ok, discrepancies} = DataQuality.cross_registry_check(source1, source2)
      status_issues = Enum.filter(discrepancies, fn d -> d.field == :status end)
      assert length(status_issues) > 0
      assert List.first(status_issues).severity == :error
    end

    test "returns empty for matching data" do
      source1 = %{name: "Test s.r.o.", status: "active", ico: "21893641"}
      source2 = %{name: "Test s.r.o.", status: "active", ico: "21893641"}

      assert {:ok, discrepancies} = DataQuality.cross_registry_check(source1, source2)
      assert discrepancies == []
    end
  end
end
