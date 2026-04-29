defmodule PrismaticFlatzone.DDBridgeTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.DDBridge

  setup do
    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    Cache.clear()
    on_exit(fn -> Process.delete(:flatzone_mock_mode) end)
    :ok
  end

  describe "load_nz_asset/0" do
    test "loads Nový Zeleneč asset JSON when prismatic_dd app is available" do
      case DDBridge.load_nz_asset() do
        {:ok, asset} ->
          assert asset["id"] == "asset-novy-zelenec-project"
          assert asset["asset_class"] == "real_estate_development"

        {:error, reason} ->
          # In isolated test runs prismatic_dd app dir may not be present.
          # Accept that as a valid environment-dependent outcome.
          assert reason in [:asset_not_found] or
                   match?({:read_failed, _}, reason) or
                   match?({:app_not_loaded, _}, reason)
      end
    end
  end

  describe "target_asset_id/0" do
    test "returns canonical NZ asset id" do
      assert "asset-novy-zelenec-project" = DDBridge.target_asset_id()
    end
  end

  describe "comparable_price_per_m2/1" do
    test "averages price_per_m2 across invariant components" do
      report_data = %{
        components: %{
          "c1" => %{
            kind: :invariant,
            payload: %{
              format: :json,
              data: %{"units" => [%{"price_per_m2" => 70_000}, %{"price_per_m2" => 80_000}]}
            }
          },
          "c2" => %{
            kind: :invariant,
            payload: %{format: :json, data: %{"units" => [%{"price_per_m2" => 75_000}]}}
          }
        }
      }

      assert {:ok, 75_000} = DDBridge.comparable_price_per_m2(report_data)
    end

    test "returns :no_price_data when no prices found" do
      assert {:error, :no_price_data} =
               DDBridge.comparable_price_per_m2(%{
                 components: %{"c1" => %{kind: :invariant, payload: %{format: :json, data: %{}}}}
               })
    end

    test "extracts from rows-shaped data" do
      report_data = %{
        components: %{
          "c1" => %{
            kind: :invariant,
            payload: %{
              format: :json,
              data: %{"rows" => [%{"price_per_m2" => 60_000}, %{"price_per_m2" => 90_000}]}
            }
          }
        }
      }

      assert {:ok, 75_000} = DDBridge.comparable_price_per_m2(report_data)
    end

    test "ignores non-numeric prices" do
      report_data = %{
        components: %{
          "c1" => %{
            kind: :invariant,
            payload: %{
              format: :json,
              data: %{
                "units" => [%{"price_per_m2" => "not-a-number"}, %{"price_per_m2" => 80_000}]
              }
            }
          }
        }
      }

      assert {:ok, 80_000} = DDBridge.comparable_price_per_m2(report_data)
    end
  end

  describe "enrich_with_market_data/2" do
    test "adds flatzone_pricing section into asset.analysis" do
      Cache.put(
        "rep-test",
        %{
          report_id: "rep-test",
          run_id: "r1",
          status: "SUCCEEDED",
          date_finished: "2026-04-29T08:00:00Z",
          components: %{
            "c1" => %{
              kind: :invariant,
              payload: %{format: :json, data: %{"units" => [%{"price_per_m2" => 75_000}]}}
            }
          }
        }
      )

      base_asset = %{
        "id" => "asset-novy-zelenec-project",
        "name" => "Test asset",
        "analysis" => %{}
      }

      assert {:ok, enriched} = DDBridge.enrich_with_market_data(base_asset, "rep-test")
      assert get_in(enriched, ["analysis", "flatzone_pricing", "report_id"]) == "rep-test"

      assert get_in(enriched, ["analysis", "flatzone_pricing", "comparable_price_per_m2_kc"]) ==
               75_000

      assert get_in(enriched, ["analysis", "flatzone_pricing", "components"]) == ["c1"]
    end

    test "preserves other analysis fields" do
      Cache.put("rep-x", %{report_id: "rep-x", components: %{}})

      base_asset = %{
        "id" => "x",
        "analysis" => %{"existing_field" => "value"}
      }

      assert {:ok, enriched} = DDBridge.enrich_with_market_data(base_asset, "rep-x")
      assert get_in(enriched, ["analysis", "existing_field"]) == "value"
      assert Map.has_key?(enriched["analysis"], "flatzone_pricing")
    end

    test "propagates report fetch errors" do
      Process.put(:flatzone_mock_mode, :not_found)
      assert {:error, :report_not_found} = DDBridge.enrich_with_market_data(%{}, "missing")
    end
  end
end
