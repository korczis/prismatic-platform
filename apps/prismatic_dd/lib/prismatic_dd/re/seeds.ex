defmodule PrismaticDd.RE.Seeds do
  @moduledoc """
  Static seed data for the RE domain — the authoritative BP v3 reference values.

  This module returns data only; it never writes to the database. Loaders
  (Phase 3b) consume these values, and the Zeleneč golden case (Phase 12)
  reconciles against them.

  Pricing assumptions originate from the BP v3 sheet cells
  `Assumptions & SA!B6..B10`; the price-growth assumption from the same block.
  Values are in CZK (per m² unless the label says per_unit).
  """

  @pricing_source_cells %{
    apartment: "Assumptions & SA!B6",
    house: "Assumptions & SA!B7",
    row_house: "Assumptions & SA!B8",
    cellar: "Assumptions & SA!B9",
    parking_per_unit: "Assumptions & SA!B10"
  }

  @price_growth_source_cell "Assumptions & SA!B11"

  @doc """
  Returns the authoritative BP v3 assumptions as a flat list of maps.

  Each map describes one assumption for one scenario, ready to be cast into a
  `PrismaticDd.RE.Schemas.BusinessPlanAssumption` changeset (minus the
  `:business_plan_version_id` FK, which the loader supplies).

  Pricing is per m² except `parking` which is per unit; `price_growth_pa` is a
  fractional annual growth rate.
  """
  @spec bp_v3_assumptions() :: [map()]
  def bp_v3_assumptions do
    pricing = [
      {:apartment, "Apartment price", "CZK/m2", :pricing, %{base: 140_000, bear: 135_000, bull: 145_000}},
      {:house, "House price", "CZK/m2", :pricing, %{base: 120_000, bear: 115_000, bull: 125_000}},
      {:row_house, "Row house price", "CZK/m2", :pricing, %{base: 120_000, bear: 115_000, bull: 125_000}},
      {:cellar, "Cellar price", "CZK/m2", :pricing, %{base: 90_000, bear: 85_000, bull: 95_000}},
      {:parking_per_unit, "Parking price per unit", "CZK/unit", :pricing,
       %{base: 800_000, bear: 750_000, bull: 850_000}}
    ]

    pricing_rows =
      for {product, label, unit, category, by_scenario} <- pricing,
          {scenario, value} <- by_scenario do
        %{
          category: category,
          label: label,
          product: product,
          value: value,
          unit: unit,
          scenario: scenario,
          source_cell: Map.fetch!(@pricing_source_cells, product)
        }
      end

    growth_rows =
      for {scenario, value} <- %{base: 0.06, bear: 0.05, bull: 0.07} do
        %{
          category: :market,
          label: "Price growth p.a.",
          product: nil,
          value: value,
          unit: "fraction_pa",
          scenario: scenario,
          source_cell: @price_growth_source_cell
        }
      end

    pricing_rows ++ growth_rows
  end

  @doc """
  Returns the canonical Nový Zeleneč project anchor for the golden case.
  """
  @spec project_zelenec() :: %{name: String.t(), lat: float(), lon: float(), district: String.t()}
  def project_zelenec do
    %{name: "Nový Zeleneč", lat: 50.1337, lon: 14.6608, district: "Praha-východ"}
  end
end
