defmodule PrismaticWeb.DD.Cases.QueriesTest do
  @moduledoc """
  Tests for `PrismaticWeb.DD.Cases.Queries` — the data layer extracted
  from the LiveView in Phase 3. `build_timeline/1` is exercised
  against synthetic case data; `case_page_title/2` and
  `case_og_description/3` are pure transforms.

  `load_case_investigations/1` is intentionally NOT covered here — it
  hits PrismaticDd.Persistence which requires the full app stack and
  is exercised via the existing integration tests / the rescue path.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Cases.Queries

  describe "build_timeline/1" do
    test "minimal case (no entities, no notes) yields created + status entries" do
      case_data = %{
        name: "Test Case",
        notes: "",
        status: :draft,
        risk_level: :low,
        entity_ids: [],
        created_at: ~U[2026-01-01 12:00:00Z],
        updated_at: ~U[2026-01-02 12:00:00Z]
      }

      entries = Queries.build_timeline(case_data)
      types = Enum.map(entries, & &1.type)

      assert :created in types
      assert :status in types
      refute :note in types
      refute :entity_added in types
    end

    test "case with notes yields a :note entry" do
      case_data = %{
        name: "C",
        notes: "Important investigation finding",
        status: :active,
        risk_level: :medium,
        entity_ids: [],
        created_at: ~U[2026-01-01 00:00:00Z],
        updated_at: ~U[2026-01-02 00:00:00Z]
      }

      entries = Queries.build_timeline(case_data)
      note = Enum.find(entries, &(&1.type == :note))
      assert note != nil
      assert note.description =~ "Important"
    end

    test "long notes are truncated at 120 chars + ellipsis" do
      long_note = String.duplicate("x", 200)

      case_data = %{
        name: "C",
        notes: long_note,
        status: :draft,
        risk_level: :low,
        entity_ids: [],
        created_at: ~U[2026-01-01 00:00:00Z],
        updated_at: ~U[2026-01-02 00:00:00Z]
      }

      entries = Queries.build_timeline(case_data)
      note = Enum.find(entries, &(&1.type == :note))
      assert String.ends_with?(note.description, "...")
      assert String.length(note.description) == 123
    end
  end

  describe "case_page_title/2" do
    test "different tabs produce different titles" do
      case_data = %{name: "Acme"}
      assert Queries.case_page_title(case_data, :overview) == "Acme - Due Diligence"
      assert Queries.case_page_title(case_data, :entities) == "Entities - Acme - DD"
      assert Queries.case_page_title(case_data, :graph) == "Relationship Graph - Acme - DD"
      assert Queries.case_page_title(case_data, :readme) == "README - Acme - DD"
      assert Queries.case_page_title(case_data, :agents) == "AGENTS - Acme - DD"
      assert Queries.case_page_title(case_data, :timeline) == "Timeline - Acme - DD"
    end

    test "unknown tab falls back to overview format" do
      assert Queries.case_page_title(%{name: "Acme"}, :unknown) == "Acme - Due Diligence"
    end
  end

  describe "case_og_description/3" do
    test "produces summary including entity counts and labels" do
      case_data = %{name: "Acme", status: :active, risk_level: :medium}
      entities = [%{type: :person}, %{type: :company}, %{type: :company}]

      out = Queries.case_og_description(case_data, entities, :overview)

      assert out =~ "Acme"
      assert out =~ "3 entities"
      assert out =~ "1 persons"
      assert out =~ "2 companies"
    end
  end
end
