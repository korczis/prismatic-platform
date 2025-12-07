defmodule PrismaticWeb.CerDashboardLive.VetModalDataFormatTest do
  @moduledoc """
  Tests for VET modal template with both STRING and ATOM key formats.

  CRITICAL: Production data uses STRING keys ("name", "risk_level")
  but templates historically expected ATOM keys (:name, :risk_level).

  This test suite ensures the template handles BOTH formats correctly
  to prevent the VET-20251207-915696 production crash from recurring.

  Created: 2025-12-07 (MYCELIAL PATTERN - Post-Incident Prevention)
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.CerDashboardLive.VettingDataHelpers, as: Helpers

  @moduletag :vet_data_format

  describe "get_owner_name/1 helper function" do
    test "handles atom key :name" do
      owner = %{name: "Jan Novak", role: "CEO"}
      assert Helpers.get_owner_name(owner) == "Jan Novak"
    end

    test "handles string key \"name\"" do
      owner = %{"name" => "Jan Novak", "role" => "CEO"}
      assert Helpers.get_owner_name(owner) == "Jan Novak"
    end

    test "handles mixed keys (atom name)" do
      owner = %{:name => "Jan Novak", "role" => "CEO"}
      assert Helpers.get_owner_name(owner) == "Jan Novak"
    end

    test "handles mixed keys (string name)" do
      owner = %{"name" => "Jan Novak", :role => "CEO"}
      assert Helpers.get_owner_name(owner) == "Jan Novak"
    end

    test "returns nil for missing name" do
      owner = %{role: "CEO"}
      assert Helpers.get_owner_name(owner) == nil
    end

    test "handles non-map input gracefully" do
      assert Helpers.get_owner_name(nil) == nil
      assert Helpers.get_owner_name("invalid") == nil
      assert Helpers.get_owner_name([]) == nil
    end
  end

  describe "get_owner_share/1 helper function" do
    test "handles atom key :share" do
      owner = %{name: "Test", share: 75.5}
      assert Helpers.get_owner_share(owner) == 75.5
    end

    test "handles string key \"share\"" do
      owner = %{"name" => "Test", "share" => 75.5}
      assert Helpers.get_owner_share(owner) == 75.5
    end

    test "handles integer share" do
      owner = %{share: 100}
      assert Helpers.get_owner_share(owner) == 100
    end

    test "returns nil for missing share" do
      owner = %{name: "Test"}
      assert Helpers.get_owner_share(owner) == nil
    end

    test "handles non-map input" do
      assert Helpers.get_owner_share(nil) == nil
    end
  end

  describe "get_owner_ownership/1 helper function" do
    test "handles atom key :ownership_percentage" do
      owner = %{name: "Test", ownership_percentage: 50.0}
      assert Helpers.get_owner_ownership(owner) == 50.0
    end

    test "handles string key \"ownership_percentage\"" do
      owner = %{"name" => "Test", "ownership_percentage" => 50.0}
      assert Helpers.get_owner_ownership(owner) == 50.0
    end

    test "returns nil for missing ownership_percentage" do
      owner = %{name: "Test"}
      assert Helpers.get_owner_ownership(owner) == nil
    end

    test "handles non-map input" do
      assert Helpers.get_owner_ownership(nil) == nil
    end
  end

  describe "get_owner_role/1 helper function" do
    test "handles atom key :role" do
      owner = %{name: "Test", role: "CEO"}
      assert Helpers.get_owner_role(owner) == "CEO"
    end

    test "handles string key \"role\"" do
      owner = %{"name" => "Test", "role" => "CEO"}
      assert Helpers.get_owner_role(owner) == "CEO"
    end

    test "returns nil for missing role" do
      owner = %{name: "Test"}
      assert Helpers.get_owner_role(owner) == nil
    end

    test "handles non-map input" do
      assert Helpers.get_owner_role(nil) == nil
    end
  end

  describe "get_vetting_field/2 helper function" do
    test "handles atom key access" do
      vetting = %{risk_level: :high, risk_score: 0.75}
      assert Helpers.get_vetting_field(vetting, :risk_level) == :high
      assert Helpers.get_vetting_field(vetting, :risk_score) == 0.75
    end

    test "handles string key access" do
      vetting = %{"risk_level" => "high", "risk_score" => 0.75}
      assert Helpers.get_vetting_field(vetting, :risk_level) == "high"
      assert Helpers.get_vetting_field(vetting, :risk_score) == 0.75
    end

    test "handles nested map with atom keys" do
      vetting = %{
        nominee_risk_assessment: %{
          risk_level: :high,
          evidence: ["finding1"]
        }
      }

      assessment = Helpers.get_vetting_field(vetting, :nominee_risk_assessment)
      assert is_map(assessment)
      assert assessment[:risk_level] == :high
    end

    test "handles nested map with string keys" do
      vetting = %{
        "nominee_risk_assessment" => %{
          "risk_level" => "high",
          "evidence" => ["finding1"]
        }
      }

      assessment = Helpers.get_vetting_field(vetting, :nominee_risk_assessment)
      assert is_map(assessment)
      assert assessment["risk_level"] == "high"
    end

    test "returns nil for missing field" do
      vetting = %{risk_level: :low}
      assert Helpers.get_vetting_field(vetting, :nonexistent) == nil
    end

    test "handles nil input" do
      assert Helpers.get_vetting_field(nil, :field) == nil
    end
  end

  describe "safe_get_nested/3 helper function" do
    test "handles atom keys throughout" do
      vetting = %{
        nominee_risk_assessment: %{
          risk_level: :high,
          risk_score: 0.85
        }
      }

      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == :high
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_score) == 0.85
    end

    test "handles string keys throughout (PRODUCTION FORMAT)" do
      # This is the ACTUAL production data format that caused the crash
      vetting = %{
        "nominee_risk_assessment" => %{
          "risk_level" => "high",
          "risk_score" => 0.85,
          "evidence_against_nominee" => [
            %{"type" => "finding", "description" => "Test finding"}
          ],
          "recommendations" => ["Recommendation 1"],
          "missing_verifications" => ["Verification needed"]
        }
      }

      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == "high"
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_score) == 0.85
    end

    test "handles mixed keys (outer atom, inner string)" do
      vetting = %{
        nominee_risk_assessment: %{
          "risk_level" => "medium",
          "risk_score" => 0.45
        }
      }

      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == "medium"
    end

    test "handles mixed keys (outer string, inner atom)" do
      vetting = %{
        "nominee_risk_assessment" => %{
          risk_level: :medium,
          risk_score: 0.45
        }
      }

      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == :medium
    end

    test "returns nil for missing outer key" do
      vetting = %{risk_level: :low}
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == nil
    end

    test "returns nil for missing inner key" do
      vetting = %{nominee_risk_assessment: %{risk_level: :high}}
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :nonexistent) == nil
    end

    test "handles nil outer map" do
      assert Helpers.safe_get_nested(nil, :key1, :key2) == nil
    end

    test "handles nil nested map" do
      vetting = %{nominee_risk_assessment: nil}
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == nil
    end
  end

  describe "get_effective_ownership/1 helper function" do
    test "prefers share over ownership_percentage" do
      owner = %{share: 75.0, ownership_percentage: 50.0}
      assert Helpers.get_effective_ownership(owner) == 75.0
    end

    test "falls back to ownership_percentage when share is nil" do
      owner = %{share: nil, ownership_percentage: 100.0}
      assert Helpers.get_effective_ownership(owner) == 100.0
    end

    test "returns 0 when neither is present" do
      owner = %{name: "Test"}
      assert Helpers.get_effective_ownership(owner) == 0
    end

    test "handles nil input" do
      assert Helpers.get_effective_ownership(nil) == 0
    end
  end

  describe "sort_owners_by_share/1 helper function" do
    test "sorts owners by effective ownership descending" do
      owners = [
        %{name: "A", share: 25.0},
        %{name: "B", share: 75.0},
        %{name: "C", share: 50.0}
      ]

      sorted = Helpers.sort_owners_by_share(owners)
      names = Enum.map(sorted, &Helpers.get_owner_name/1)

      assert names == ["B", "C", "A"]
    end

    test "handles mixed share and ownership_percentage" do
      owners = [
        %{name: "A", share: 25.0},
        %{"name" => "B", "ownership_percentage" => 75.0},
        %{name: "C", ownership_percentage: 50.0}
      ]

      sorted = Helpers.sort_owners_by_share(owners)
      names = Enum.map(sorted, &Helpers.get_owner_name/1)

      assert names == ["B", "C", "A"]
    end

    test "handles empty list" do
      assert Helpers.sort_owners_by_share([]) == []
    end

    test "handles nil input" do
      assert Helpers.sort_owners_by_share(nil) == []
    end
  end

  describe "production data format scenarios" do
    @production_vetting_data %{
      "id" => "VET-20251207-915696",
      "ico" => "28536495",
      "company_name" => "Futuretics s.r.o.",
      "risk_level" => "minimal",
      "risk_score" => 0.024,
      "compliant" => true,
      "depth" => "comprehensive",
      "nominee_risk_assessment" => %{
        "risk_level" => "low",
        "risk_score" => 0.024,
        "evidence_against_nominee" => [],
        "recommendations" => [],
        "missing_verifications" => []
      },
      "beneficial_owners" => [
        %{
          "name" => "linh nguyen",
          "share" => nil,
          "ownership_percentage" => 100.0,
          "role" => "spolecnik",
          "confidence" => "low",
          "verified" => false,
          "sources" => ["commercial_register"]
        }
      ],
      "vetted_at" => "2025-12-07T10:00:00Z"
    }

    test "all helper functions work with production data format" do
      vetting = @production_vetting_data

      # get_vetting_field
      assert Helpers.get_vetting_field(vetting, :id) == "VET-20251207-915696"
      assert Helpers.get_vetting_field(vetting, :risk_level) == "minimal"

      # safe_get_nested
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == "low"
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_score) == 0.024

      # Owner functions
      [owner | _] = vetting["beneficial_owners"]
      assert Helpers.get_owner_name(owner) == "linh nguyen"
      assert Helpers.get_owner_ownership(owner) == 100.0
      assert Helpers.get_owner_role(owner) == "spolecnik"
      # share is nil, ownership_percentage is set
      assert Helpers.get_owner_share(owner) == nil
    end

    test "risk score calculation handles nil correctly" do
      vetting = @production_vetting_data

      risk_score = Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_score) || 0
      percentage = Float.round(risk_score * 100, 1)

      assert percentage == 2.4
    end

    test "evidence iteration works with empty production arrays" do
      vetting = @production_vetting_data

      evidence = Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :evidence_against_nominee) || []
      assert evidence == []
      assert Enum.empty?(evidence)
    end

    test "beneficial_owners iteration works with production data" do
      vetting = @production_vetting_data

      owners = Helpers.get_vetting_field(vetting, :beneficial_owners) || []
      assert length(owners) == 1

      sorted_owners = Helpers.sort_owners_by_share(owners)

      [first_owner | _] = sorted_owners
      assert Helpers.get_owner_name(first_owner) == "linh nguyen"
    end
  end

  describe "edge cases and error prevention" do
    test "handles completely empty vetting" do
      assert Helpers.get_vetting_field(%{}, :any_field) == nil
      assert Helpers.safe_get_nested(%{}, :key1, :key2) == nil
    end

    test "handles vetting with only atom keys (legacy format)" do
      legacy_vetting = %{
        id: "VET-LEGACY",
        nominee_risk_assessment: %{
          risk_level: :high,
          risk_score: 0.9
        },
        beneficial_owners: [
          %{name: "Legacy Owner", share: 100.0}
        ]
      }

      assert Helpers.get_vetting_field(legacy_vetting, :id) == "VET-LEGACY"
      assert Helpers.safe_get_nested(legacy_vetting, :nominee_risk_assessment, :risk_level) == :high

      [owner | _] = legacy_vetting.beneficial_owners
      assert Helpers.get_owner_name(owner) == "Legacy Owner"
    end

    test "handles deeply nested nil values" do
      vetting = %{
        "nominee_risk_assessment" => %{
          "risk_level" => nil,
          "risk_score" => nil
        }
      }

      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_level) == nil
      assert Helpers.safe_get_nested(vetting, :nominee_risk_assessment, :risk_score) == nil
    end
  end
end
