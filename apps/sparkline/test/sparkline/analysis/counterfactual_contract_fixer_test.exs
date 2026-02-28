defmodule Sparkline.Analysis.CounterfactualContractFixerTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.CounterfactualContractFixer

  describe "fix_counterfactuals_contract/1" do
    test "moves top-level counterfactuals to extensions.counterfactuals" do
      input = %{
        "counterfactuals" => [
          %{"content" => "Add more hashtags", "delta" => 0.3}
        ],
        "counterfactuals_all" => [
          %{"content" => "Add more hashtags", "delta" => 0.3},
          %{"content" => "Post at peak times", "delta" => 0.2}
        ],
        "meta" => %{}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Should be moved to extensions
      assert get_in(result, ["extensions", "counterfactuals", "items"]) |> length() == 1
      assert get_in(result, ["extensions", "counterfactuals", "items_all"]) |> length() == 2
      assert get_in(result, ["extensions", "counterfactuals", "total"]) == 2

      # Top-level should be removed
      refute Map.has_key?(result, "counterfactuals")
      refute Map.has_key?(result, "counterfactuals_all")
    end

    test "replaces empty strings with null and adds status fields" do
      input = %{
        "counterfactuals" => [
          %{
            "content" => "",
            "signal_key" => "",
            "signal_source" => "",
            "delta" => 0.3,
            "explanation" => "Good suggestion"
          }
        ],
        "meta" => %{}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)
      item = get_in(result, ["extensions", "counterfactuals", "items"]) |> List.first()

      # Empty strings should be null
      assert item["content"] == nil
      assert item["signal_key"] == nil
      assert item["signal_source"] == nil

      # Status fields should be added
      assert item["content_status"] == "not_generated"
      assert item["signal_status"] == "unknown"

      # Non-empty fields preserved
      assert item["explanation"] == "Good suggestion"
    end

    test "ensures processing_time_ms is integer in meta, not null" do
      input = %{
        # Top-level
        "processing_time_ms" => 1500,
        "meta" => %{
          # Null in meta
          "processing_time_ms" => nil
        },
        "result" => %{
          # In result
          "processing_time_ms" => 1200
        }
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Should use the valid top-level value
      assert get_in(result, ["meta", "processing_time_ms"]) == 1500

      # Top-level should be removed
      refute Map.has_key?(result, "processing_time_ms")

      # Result processing_time should be removed
      refute get_in(result, ["result", "processing_time_ms"])
    end

    test "handles missing processing_time_ms gracefully" do
      input = %{
        "meta" => %{},
        "counterfactuals" => []
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Should default to 0
      assert get_in(result, ["meta", "processing_time_ms"]) == 0
    end

    test "preserves existing extensions.counterfactuals if properly structured" do
      input = %{
        "extensions" => %{
          "counterfactuals" => %{
            "version" => "1.0.0",
            "items" => [
              %{"content" => "Use better hooks", "delta" => 0.5}
            ],
            "items_all" => [
              %{"content" => "Use better hooks", "delta" => 0.5},
              %{"content" => "Add visuals", "delta" => 0.3}
            ],
            "total" => 2,
            "source" => "engine_counterfactuals_v1"
          }
        },
        "meta" => %{"processing_time_ms" => 100}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Should preserve existing structure
      assert get_in(result, ["extensions", "counterfactuals", "version"]) == "1.0.0"
      assert get_in(result, ["extensions", "counterfactuals", "items"]) |> length() == 1
      assert get_in(result, ["extensions", "counterfactuals", "items_all"]) |> length() == 2

      assert get_in(result, ["extensions", "counterfactuals", "source"]) ==
               "engine_counterfactuals_v1"
    end

    test "ensures numeric fields are numbers, not strings" do
      input = %{
        "counterfactuals" => [
          %{
            "content" => "Add trending topics",
            # String
            "confidence" => "0.8",
            # Nil
            "delta" => nil
          }
        ],
        "meta" => %{}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)
      item = get_in(result, ["extensions", "counterfactuals", "items"]) |> List.first()

      # Should be converted to numbers
      assert is_number(item["confidence"])
      assert item["confidence"] == 0.8
      assert is_number(item["delta"])
      assert item["delta"] == 0.0
    end

    test "adds required fields if missing" do
      input = %{
        "counterfactuals" => [
          %{"content" => "Improve timing"}
        ],
        "meta" => %{}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)
      item = get_in(result, ["extensions", "counterfactuals", "items"]) |> List.first()

      # Required fields should be added with defaults
      assert Map.has_key?(item, "change")
      assert Map.has_key?(item, "confidence")
      assert Map.has_key?(item, "delta")
      assert Map.has_key?(item, "explanation")

      # Check default values
      assert is_number(item["confidence"])
      assert is_number(item["delta"])
    end

    test "handles stratified counterfactuals structure" do
      input = %{
        "extensions" => %{
          "counterfactuals" => %{
            "stratified" => %{
              "tier_1" => [
                %{"content" => "", "delta" => 0.4}
              ],
              "tier_2" => [
                %{"content" => "Strategic change", "delta" => 0.3}
              ],
              "all" => [
                %{"content" => "", "delta" => 0.4},
                %{"content" => "Strategic change", "delta" => 0.3}
              ]
            }
          }
        },
        "meta" => %{}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Should fix empty strings in all tiers
      tier1 =
        get_in(result, ["extensions", "counterfactuals", "stratified", "tier_1"]) |> List.first()

      assert tier1["content"] == nil
      assert tier1["content_status"] == "not_generated"

      # Non-empty content preserved
      tier2 =
        get_in(result, ["extensions", "counterfactuals", "stratified", "tier_2"]) |> List.first()

      assert tier2["content"] == "Strategic change"

      # All list should be fixed too
      all_items = get_in(result, ["extensions", "counterfactuals", "stratified", "all"])
      assert List.first(all_items)["content"] == nil
    end

    test "ensures extensions structure exists even if missing" do
      input = %{
        "meta" => %{"processing_time_ms" => 250}
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Should create empty extensions structure
      assert Map.has_key?(result, "extensions")
      assert Map.has_key?(result["extensions"], "counterfactuals")
      assert get_in(result, ["extensions", "counterfactuals", "version"]) == "1.0.0"
      assert get_in(result, ["extensions", "counterfactuals", "items"]) == []
      assert get_in(result, ["extensions", "counterfactuals", "total"]) == 0
    end

    test "recursively sanitizes empty strings throughout response" do
      input = %{
        "meta" => %{
          "warnings" => [""],
          "info" => ""
        },
        "nested" => %{
          "deep" => %{
            "value" => ""
          }
        }
      }

      result = CounterfactualContractFixer.fix_counterfactuals_contract(input)

      # Empty strings should become nil
      assert get_in(result, ["meta", "warnings"]) == [nil]
      assert get_in(result, ["meta", "info"]) == nil
      assert get_in(result, ["nested", "deep", "value"]) == nil
    end
  end
end
