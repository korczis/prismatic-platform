defmodule PrismaticReSources do
  @moduledoc """
  Real-estate market-data sources for the Prismatic DD (Residential RE) pillar.

  This umbrella app hosts pluggable connectors that pull *external market
  signals* — asking prices, comparable listings, area statistics — used to
  audit a Business Plan's land/sale-price assumptions during due diligence.

  ## Sources

    * `PrismaticReSources.Sreality` — live Sreality.cz listings around the
      project location, normalized to a `MarketObservation`-shaped map and
      aggregated into price-per-m² statistics.

  ## Design rules (genesis doctrine)

    * **Fail-closed** — on any fetch/parse failure a source returns
      `{:error, reason}`. It never fabricates a price to fill a gap.
    * **Asking-price honesty** — Sreality lists *nabídkové* (asking) prices,
      not realized transactions. Every observation carries `price_kind: :asking`
      and the source's epistemology (`source_profile/0`) biases toward
      overstatement so downstream scoring can discount it.

  All numbers are in CZK. Each source implements
  `PrismaticOsintCore.Behaviours.Source`.
  """

  @doc """
  Return the list of source modules registered in this app.

  ## Examples

      iex> PrismaticReSources.sources()
      [PrismaticReSources.Sreality]
  """
  @spec sources() :: [module()]
  def sources, do: [PrismaticReSources.Sreality]
end
