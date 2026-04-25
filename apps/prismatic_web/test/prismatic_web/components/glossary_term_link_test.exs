defmodule PrismaticWeb.Components.GlossaryTermLinkTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.GlossaryTermLink

  describe "glossary_term_link/1" do
    test "renders link to /glossary/:slug with humanized text by default" do
      assigns = %{}
      html = rendered_to_string(~H|<.glossary_term_link slug="actor-model" />|)

      assert html =~ ~s(href="/glossary/actor-model")
      assert html =~ "Actor model"
    end

    test "uses explicit text when provided" do
      assigns = %{}
      html = rendered_to_string(~H|<.glossary_term_link slug="due-diligence" text="DD" />|)

      assert html =~ ~s(href="/glossary/due-diligence")
      assert html =~ "DD"
      refute html =~ "Due diligence"
    end

    test "wires hover hook by default" do
      assigns = %{}
      html = rendered_to_string(~H|<.glossary_term_link slug="osint" />|)

      assert html =~ ~s(data-glossary-hover="osint")
      assert html =~ ~s(phx-hook="GlossaryHover")
    end

    test "omits hover wiring when hover={false}" do
      assigns = %{}
      html = rendered_to_string(~H|<.glossary_term_link slug="kyc" hover={false} />|)

      refute html =~ "data-glossary-hover"
      refute html =~ "phx-hook"
      assert html =~ ~s(href="/glossary/kyc")
    end

    test "appends custom class to defaults" do
      assigns = %{}
      html = rendered_to_string(~H|<.glossary_term_link slug="aml" class="font-bold" />|)

      assert html =~ "font-bold"
      assert html =~ "text-teal-400"
    end
  end
end
