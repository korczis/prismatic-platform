defmodule PrismaticWeb.Components.PrismaticLayoutTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PrismaticLayout

  describe "inner_container/1" do
    test "renders all six variants with correct max-width classes" do
      variants_with_widths = [
        {:marketing_full, "max-w-none"},
        {:content, "max-w-screen-xl"},
        {:app, "max-w-screen-2xl"},
        {:dashboard, "max-w-none"},
        {:case_detail, "max-w-screen-xl"},
        {:docs_article, "max-w-3xl"}
      ]

      for {variant, expected_class} <- variants_with_widths do
        html = render_component(&inner_container/1, %{variant: variant, inner_block: []})
        assert html =~ expected_class, "variant=#{variant} missing #{expected_class}"
        assert html =~ ~s(data-prismatic-container="#{variant}")
      end
    end

    test "merges custom class attribute" do
      html =
        render_component(&inner_container/1, %{
          variant: :app,
          class: "extra-test-class",
          inner_block: []
        })

      assert html =~ "extra-test-class"
      assert html =~ "max-w-screen-2xl"
    end

    test "renders inner_block content" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.inner_container variant={:content}>
              <p>HELLO_INNER</p>
            </.inner_container>
            """
          end,
          %{}
        )

      assert html =~ "HELLO_INNER"
    end

    test "raises KeyError on unknown variant (NMND — no silent fallback)" do
      # The values: list on the attr makes Phoenix raise at render-time for invalid atoms
      assert_raise KeyError, fn ->
        render_component(&inner_container/1, %{variant: :bogus, inner_block: []})
      end
    end
  end

  describe "section/1" do
    test "renders eyebrow, title, subtitle when provided" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.section eyebrow="FINDINGS" title="Risk Profile" subtitle="High-impact items">
              body content
            </.section>
            """
          end,
          %{}
        )

      assert html =~ "FINDINGS"
      assert html =~ "Risk Profile"
      assert html =~ "High-impact items"
      assert html =~ "body content"
      assert html =~ "<h2"
    end

    test "skips header when no eyebrow/title/subtitle provided" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.section>just body</.section>
            """
          end,
          %{}
        )

      refute html =~ "<h2"
      assert html =~ "just body"
    end

    test "applies bordered class when bordered=true" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.section title="X" bordered>body</.section>
            """
          end,
          %{}
        )

      assert html =~ "border border-white/5"
    end

    test "applies panel bg classes when bg=:panel" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.section title="X" bg={:panel}>body</.section>
            """
          end,
          %{}
        )

      assert html =~ "bg-gray-950"
      assert html =~ "shadow-lg"
    end

    test "renders id attribute for anchor navigation" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.section id="anchor-test" title="X">body</.section>
            """
          end,
          %{}
        )

      assert html =~ ~s(id="anchor-test")
    end
  end

  describe "metadata_bar/1" do
    test "renders multiple item slot entries with labels" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.metadata_bar>
              <:item label="Updated">2h ago</:item>
              <:item label="Status">Active</:item>
              <:item label="Owner">tomas@example.com</:item>
            </.metadata_bar>
            """
          end,
          %{}
        )

      assert html =~ "Updated"
      assert html =~ "Status"
      assert html =~ "Owner"
      assert html =~ "2h ago"
      assert html =~ "Active"
      assert html =~ "tomas@example.com"
      # Definition list semantics
      assert html =~ "<dl"
      assert html =~ "<dt"
      assert html =~ "<dd"
    end
  end

  describe "cta_group/1" do
    test "renders primary slot as high-contrast button" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.cta_group>
              <:primary href="/test-target">Start case</:primary>
            </.cta_group>
            """
          end,
          %{}
        )

      assert html =~ "Start case"
      assert html =~ "/test-target"
      assert html =~ "bg-white"
    end

    test "renders secondary slot as low-contrast link" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.cta_group>
              <:secondary href="/glossary">What is DD?</:secondary>
            </.cta_group>
            """
          end,
          %{}
        )

      assert html =~ "What is DD?"
      assert html =~ "border border-white/10"
    end

    test "applies alignment class" do
      for {align, class} <- [{:left, "justify-start"}, {:center, "justify-center"}, {:right, "justify-end"}] do
        html =
          render_component(
            fn assigns ->
              ~H"""
              <.cta_group align={@align}>
                <:primary href="/x">CTA</:primary>
              </.cta_group>
              """
            end,
            %{align: align}
          )

        assert html =~ class, "align=#{align} missing #{class}"
      end
    end
  end

  describe "card/1" do
    test "renders eyebrow, title, meta when provided" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.card eyebrow="ENTITY" title="Acme Corp" meta="Updated 2h ago">
              body
            </.card>
            """
          end,
          %{}
        )

      assert html =~ "ENTITY"
      assert html =~ "Acme Corp"
      assert html =~ "Updated 2h ago"
      assert html =~ "body"
      assert html =~ "<h3"
    end

    test "renders as link when href provided" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.card title="Click me" href="/test-target" />
            """
          end,
          %{}
        )

      assert html =~ "/test-target"
      # Link variant uses <a>
      assert html =~ "<a"
    end

    test "renders as div when href absent" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.card title="Static card">body</.card>
            """
          end,
          %{}
        )

      # Should not be a link to nowhere
      refute html =~ ~s(href="")
    end

    test "applies tone classes" do
      tone_expectations = [
        {:default, "bg-gray-900"},
        {:success, "bg-emerald-950/30"},
        {:warning, "bg-amber-950/30"},
        {:danger, "bg-red-950/30"},
        {:info, "bg-blue-950/30"}
      ]

      for {tone, class} <- tone_expectations do
        html =
          render_component(
            fn assigns ->
              ~H"""
              <.card title="X" tone={@tone}>body</.card>
              """
            end,
            %{tone: tone}
          )

        assert html =~ class, "tone=#{tone} missing #{class}"
      end
    end
  end
end
