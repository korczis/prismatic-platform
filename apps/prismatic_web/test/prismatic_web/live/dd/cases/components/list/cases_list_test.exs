defmodule PrismaticWeb.DD.Cases.Components.List.CasesListTest do
  @moduledoc """
  Render-only tests for the Phase 13 / M5M Task 2 component
  `Components.List.CasesList`. Locks both layouts (mobile cards
  + desktop table), the per-row navigate links, the delete-case
  events, and the sort indicator chevron rendered when the
  column matches `@sort_by`.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.List.CasesList

  defp case_fixture(overrides \\ %{}) do
    Map.merge(
      %{
        id: "ddcase_01HX1",
        name: "Acme Corp DD",
        description: "Quarterly diligence",
        status: :active,
        risk_level: :medium,
        entity_ids: ["e1", "e2", "e3"],
        updated_at: ~U[2026-04-01 12:00:00Z]
      },
      overrides
    )
  end

  defp default_assigns(cases, overrides \\ []) do
    Keyword.merge(
      [cases: cases, sort_by: :updated_at, sort_dir: :desc],
      overrides
    )
  end

  describe "CasesList — both layouts" do
    test "renders both mobile cards and desktop table" do
      html =
        render_component(&CasesList.cases_list/1, default_assigns([case_fixture()]))

      assert html =~ "sm:hidden"
      assert html =~ "hidden sm:block"
      assert html =~ "<table"
    end

    test "renders the case name in both layouts" do
      html =
        render_component(&CasesList.cases_list/1, default_assigns([case_fixture()]))

      # Name appears in mobile <h3> AND desktop <td><.link>
      occurrences = html |> String.split("Acme Corp DD") |> length() |> Kernel.-(1)
      assert occurrences == 2
    end
  end

  describe "CasesList — per-row events" do
    test "emits delete_case with phx-value-id in both layouts" do
      html =
        render_component(&CasesList.cases_list/1, default_assigns([case_fixture()]))

      # Two buttons (mobile + desktop) — both should bind delete_case
      delete_count =
        html
        |> String.split(~s(phx-click="delete_case"))
        |> length()
        |> Kernel.-(1)

      assert delete_count == 2
      assert html =~ ~s(phx-value-id="ddcase_01HX1")
    end

    test "renders navigate links to /hub/dd/cases/:id" do
      html =
        render_component(&CasesList.cases_list/1, default_assigns([case_fixture()]))

      assert html =~ ~s(href="/hub/dd/cases/ddcase_01HX1")
    end
  end

  describe "CasesList — sort indicator" do
    test "renders the sort chevron only on the column matching sort_by" do
      html =
        render_component(
          &CasesList.cases_list/1,
          default_assigns([case_fixture()], sort_by: :name, sort_dir: :asc)
        )

      # Four sortable columns; only one should render the chevron <svg class="w-3 h-3">
      chevron_count =
        html
        |> String.split(~s(<svg class="w-3 h-3"))
        |> length()
        |> Kernel.-(1)

      assert chevron_count == 1
    end

    test "ascending chevron differs from descending chevron" do
      asc_html =
        render_component(
          &CasesList.cases_list/1,
          default_assigns([case_fixture()], sort_by: :status, sort_dir: :asc)
        )

      desc_html =
        render_component(
          &CasesList.cases_list/1,
          default_assigns([case_fixture()], sort_by: :status, sort_dir: :desc)
        )

      # Ascending arrow path starts with M5 15
      assert asc_html =~ "M5 15l7-7 7 7"
      # Descending arrow path starts with M19 9
      assert desc_html =~ "M19 9l-7 7-7-7"
    end
  end

  describe "CasesList — empty cases" do
    test "renders both layout containers but zero rows when @cases == []" do
      html = render_component(&CasesList.cases_list/1, default_assigns([]))

      # Container divs still present
      assert html =~ "sm:hidden"
      assert html =~ "<table"
      # No data rows — no badges, no entities count
      refute html =~ "Acme Corp DD"
      refute html =~ "entities</span>"
    end
  end
end
