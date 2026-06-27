defmodule PrismaticDd.RE.Schemas.MarketObservationTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.MarketObservation`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.MarketObservation

  describe "changeset/2 — validity" do
    test "valid with required source_id + price_kind" do
      cs =
        MarketObservation.changeset(%MarketObservation{}, %{
          source_id: "sreality",
          price_kind: :asking,
          price_per_m2: Decimal.new("92000"),
          segment: "byty",
          lat: 50.1337,
          lon: 14.6608,
          confidence: 0.9
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = MarketObservation.changeset(%MarketObservation{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :source_id)
      assert Keyword.has_key?(cs.errors, :price_kind)
    end

    test "out-of-range lat ⇒ invalid" do
      cs =
        MarketObservation.changeset(%MarketObservation{}, %{
          source_id: "x",
          price_kind: :asking,
          lat: 120.0
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :lat)
    end

    test "confidence above 1.0 ⇒ invalid" do
      cs =
        MarketObservation.changeset(%MarketObservation{}, %{
          source_id: "x",
          price_kind: :asking,
          confidence: 2.0
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :confidence)
    end

    test "unknown price_kind ⇒ invalid" do
      cs = MarketObservation.changeset(%MarketObservation{}, %{source_id: "x", price_kind: :rumor})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :price_kind)
    end
  end

  describe "introspection" do
    test "price_kinds/0 covers the documented kinds" do
      kinds = MarketObservation.price_kinds()
      assert :asking in kinds
      assert :achievable in kinds
      assert :institutional_estimate in kinds
    end

    test "__schema__ source + fields" do
      assert MarketObservation.__schema__(:source) == "re_market_observations"
      fields = MarketObservation.__schema__(:fields)
      assert :price_per_m2 in fields
      assert :observed_at in fields
      assert :velocity in fields
    end
  end
end
