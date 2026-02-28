defmodule Sparkline.Analysis.CounterfactualContractFixerMetaSyncTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.CounterfactualContractFixer

  describe "meta.counterfactuals_total synchronization" do
    test "syncs meta.counterfactuals_total with stratified.all count" do
      response = %{
        "meta" => %{
          # Wrong value
          "counterfactuals_total" => 0,
          "engine_version" => "1.6.1"
        },
        "extensions" => %{
          "counterfactuals" => %{
            "stratified" => %{
              "all" => [
                %{"content" => "Item 1"},
                %{"content" => "Item 2"},
                %{"content" => "Item 3"}
              ],
              "tier_1" => [%{"content" => "Item 1"}],
              "tier_2" => [%{"content" => "Item 2"}],
              "tier_3" => [%{"content" => "Item 3"}]
            }
          }
        }
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should sync to stratified.all count
      assert fixed["meta"]["counterfactuals_total"] == 3
    end

    test "syncs with items_all when no stratified.all" do
      response = %{
        "meta" => %{
          # Wrong value
          "counterfactuals_total" => 10
        },
        "extensions" => %{
          "counterfactuals" => %{
            "items" => [
              %{"content" => "Item 1"},
              %{"content" => "Item 2"}
            ],
            "items_all" => [
              %{"content" => "Item 1"},
              %{"content" => "Item 2"},
              %{"content" => "Item 3"},
              %{"content" => "Item 4"},
              %{"content" => "Item 5"}
            ],
            "total" => 5
          }
        }
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should use items_all count when no stratified
      assert fixed["meta"]["counterfactuals_total"] == 5
    end

    test "syncs with items when only items present" do
      response = %{
        # No counterfactuals_total
        "meta" => %{},
        "extensions" => %{
          "counterfactuals" => %{
            "items" => [
              %{"content" => "Item 1"},
              %{"content" => "Item 2"}
            ]
          }
        }
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should use items count as fallback
      assert fixed["meta"]["counterfactuals_total"] == 2
    end

    test "sets to 0 when no counterfactuals present" do
      response = %{
        "meta" => %{
          # Wrong value
          "counterfactuals_total" => 99
        },
        "extensions" => %{
          "counterfactuals" => %{
            "version" => "1.0.0",
            "source" => "engine"
          }
        }
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should be 0 when no counterfactual arrays
      assert fixed["meta"]["counterfactuals_total"] == 0
    end

    test "creates meta if missing and sets counterfactuals_total" do
      response = %{
        # No meta at all
        "extensions" => %{
          "counterfactuals" => %{
            "stratified" => %{
              "all" => [
                %{"content" => "Item 1"},
                %{"content" => "Item 2"},
                %{"content" => "Item 3"},
                %{"content" => "Item 4"}
              ]
            }
          }
        }
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should create meta and set correct count
      assert fixed["meta"]["counterfactuals_total"] == 4
    end

    test "handles legacy top-level counterfactuals moved to extensions" do
      response = %{
        "meta" => %{
          "counterfactuals_total" => 0
        },
        "counterfactuals" => [
          %{"content" => "Legacy 1"},
          %{"content" => "Legacy 2"},
          %{"content" => "Legacy 3"}
        ],
        "counterfactuals_all" => [
          %{"content" => "Legacy 1"},
          %{"content" => "Legacy 2"},
          %{"content" => "Legacy 3"},
          %{"content" => "Legacy 4"},
          %{"content" => "Legacy 5"}
        ]
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should move to extensions and sync count
      assert fixed["extensions"]["counterfactuals"]
      # Uses items_all
      assert fixed["meta"]["counterfactuals_total"] == 5
      # Removed from top-level
      assert is_nil(fixed["counterfactuals"])
      # Removed from top-level
      assert is_nil(fixed["counterfactuals_all"])
    end

    test "preserves other meta fields while updating counterfactuals_total" do
      response = %{
        "meta" => %{
          "counterfactuals_total" => 0,
          "engine_version" => "1.6.1",
          "request_id" => "test-123",
          "processing_time_ms" => 150,
          "warnings" => ["test warning"]
        },
        "extensions" => %{
          "counterfactuals" => %{
            "stratified" => %{
              "all" => [
                %{"content" => "Item 1"},
                %{"content" => "Item 2"}
              ]
            }
          }
        }
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Should update counterfactuals_total but preserve other meta fields
      assert fixed["meta"]["counterfactuals_total"] == 2
      assert fixed["meta"]["engine_version"] == "1.6.1"
      assert fixed["meta"]["request_id"] == "test-123"
      assert fixed["meta"]["processing_time_ms"] == 150
      assert fixed["meta"]["warnings"] == ["test warning"]
    end
  end

  describe "integration with full contract fix" do
    test "complete contract fix including meta sync" do
      # Simulate a real response with various issues
      response = %{
        # Should move to meta
        "processing_time_ms" => 200,
        "meta" => %{
          # Wrong, should be 3
          "counterfactuals_total" => 0
        },
        # Should move to extensions
        "counterfactuals" => [
          %{
            # Empty string, should be nil
            "content" => "",
            # String, should be number
            "confidence" => "0.8"
          },
          %{"content" => "Real suggestion", "confidence" => 0.9},
          %{"content" => "Another suggestion", "confidence" => 0.7}
        ]
      }

      fixed = CounterfactualContractFixer.fix_counterfactuals_contract(response)

      # Check all fixes applied
      assert fixed["meta"]["processing_time_ms"] == 200
      assert is_nil(fixed["processing_time_ms"])

      # Counterfactuals moved to extensions
      assert fixed["extensions"]["counterfactuals"]
      assert is_nil(fixed["counterfactuals"])

      # Meta count should match actual items
      items = fixed["extensions"]["counterfactuals"]["items"]
      assert length(items) == 3
      assert fixed["meta"]["counterfactuals_total"] == 3

      # Empty strings replaced with nil
      first_item = Enum.at(items, 0)
      assert is_nil(first_item["content"])
      assert first_item["content_status"] == "not_generated"

      # Numeric fields normalized
      assert first_item["confidence"] == 0.8
      assert is_number(first_item["confidence"])
    end
  end
end
