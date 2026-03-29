defmodule PrismaticDd.Schemas.DealTest do
  @moduledoc """
  Tests for Deal Ecto schema.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/schemas/deal.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.Deal

  describe "phases/0" do
    test "returns all phases in order" do
      assert Deal.phases() == ~w(preparation dataroom_live qa_active negotiation signing closing)
    end
  end

  describe "next_phase/1" do
    test "advances through lifecycle" do
      assert Deal.next_phase("preparation") == "dataroom_live"
      assert Deal.next_phase("dataroom_live") == "qa_active"
      assert Deal.next_phase("closing") == nil
    end
  end

  describe "changeset/2" do
    test "validates required name" do
      changeset = Deal.changeset(%Deal{}, %{})
      refute changeset.valid?
    end

    test "validates phase inclusion" do
      changeset = Deal.changeset(%Deal{}, %{name: "Test", phase: "invalid"})
      refute changeset.valid?
    end

    test "accepts valid deal" do
      changeset = Deal.changeset(%Deal{}, %{name: "Test Deal", locale: "cs"})
      assert changeset.valid?
    end
  end
end
