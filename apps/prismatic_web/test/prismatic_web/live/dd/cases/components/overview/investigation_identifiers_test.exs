defmodule PrismaticWeb.DD.Cases.Components.Overview.InvestigationIdentifiersTest do
  @moduledoc """
  Render-only tests for the Phase 13 / M5M Task 1 component
  `Components.Overview.InvestigationIdentifiers`. Locks down the
  empty-state contract (renders nothing when entities list is empty),
  the URL vs non-URL branch behaviour, the 5-entity / 5-identifier
  truncation cap, and the section header rendering.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.InvestigationIdentifiers

  defp entity(name, identifiers) do
    %{name: name, identifiers: identifiers}
  end

  describe "InvestigationIdentifiers — empty state" do
    test "renders nothing when entities list is empty" do
      html = render_component(&InvestigationIdentifiers.investigation_identifiers/1, entities: [])

      assert html == "" or html =~ ~r/^\s*$/
      refute html =~ "References & Links"
    end
  end

  describe "InvestigationIdentifiers — populated state" do
    test "renders the section header" do
      entities = [entity("Acme Corp", %{"linkedin" => "https://linkedin.com/acme"})]

      html =
        render_component(&InvestigationIdentifiers.investigation_identifiers/1,
          entities: entities
        )

      assert html =~ "References & Links"
    end

    test "renders URL identifiers as <a target=\"_blank\"> links with rel=\"noopener\"" do
      entities = [entity("Acme Corp", %{"web" => "https://acme.example"})]

      html =
        render_component(&InvestigationIdentifiers.investigation_identifiers/1,
          entities: entities
        )

      assert html =~ ~s(href="https://acme.example")
      assert html =~ ~s(target="_blank")
      assert html =~ ~s(rel="noopener noreferrer")
    end

    test "renders non-URL identifiers as static rows (no <a>)" do
      entities = [entity("John Doe", %{"phone" => "+420 123 456 789"})]

      html =
        render_component(&InvestigationIdentifiers.investigation_identifiers/1,
          entities: entities
        )

      assert html =~ "+420 123 456 789"
      assert html =~ "John Doe"
      refute html =~ ~s(href="+420)
    end
  end

  describe "InvestigationIdentifiers — truncation caps" do
    test "limits to 5 entities even if more are passed" do
      entities =
        for i <- 1..8 do
          entity("Entity #{i}", %{"phone" => "+420 #{i}"})
        end

      html =
        render_component(&InvestigationIdentifiers.investigation_identifiers/1,
          entities: entities
        )

      assert html =~ "Entity 1"
      assert html =~ "Entity 5"
      refute html =~ "Entity 6"
      refute html =~ "Entity 7"
      refute html =~ "Entity 8"
    end

    test "limits to 5 identifiers per entity" do
      entities = [
        entity("Big Corp", %{
          "a_phone" => "+421987654321",
          "b_email" => "x.y@example.com",
          "c_web" => "https://a.example",
          "d_telegram" => "@user_telegram",
          "e_linkedin" => "https://linkedin.example",
          "f_twitter" => "@user_twitter_handle",
          "g_other" => "extra_value_zz"
        })
      ]

      html =
        render_component(&InvestigationIdentifiers.investigation_identifiers/1,
          entities: entities
        )

      # First 5 (sorted alphabetically by key) should appear, last 2 should not
      assert html =~ "+421987654321"
      assert html =~ "x.y@example.com"
      assert html =~ "https://a.example"
      assert html =~ "@user_telegram"
      assert html =~ "https://linkedin.example"
      # Last 2 dropped (substrings unique enough not to collide with the first 5)
      refute html =~ "user_twitter_handle"
      refute html =~ "extra_value_zz"
    end
  end
end
