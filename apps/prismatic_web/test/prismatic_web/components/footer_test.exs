defmodule PrismaticWeb.Components.FooterTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Phoenix.Component, only: [assign: 2]

  alias PrismaticWeb.Components.Footer

  defp render(assigns) do
    assigns =
      assigns
      |> Map.put_new(:__changed__, %{})
      |> assign([])

    assigns
    |> Footer.platform_footer()
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  describe "platform_footer/1" do
    test "renders footer with confidentiality notice" do
      html = render(%{glossary_href: "/hub/glossary"})

      assert html =~ "CONFIDENTIAL AND PROPRIETARY"
      assert html =~ "Property of Prismatic Platform"
      assert html =~ "GHL License"
    end

    test "renders with default glossary href" do
      html = render(%{})

      assert html =~ "/hub/glossary"
    end

    test "renders with custom glossary href" do
      html = render(%{glossary_href: "/glossary"})

      assert html =~ "/glossary"
      refute html =~ "/hub/glossary"
    end

    test "uses Tailwind classes, no inline styles" do
      html = render(%{})

      refute html =~ "style=\""
      assert html =~ "bg-gray-950"
      assert html =~ "border-t"
      assert html =~ "text-center"
      assert html =~ "text-xs"
    end

    test "renders within footer element" do
      html = render(%{})

      assert html =~ "<footer"
      assert html =~ "</footer>"
    end

    test "renders max-width container" do
      html = render(%{})

      assert html =~ "max-w-7xl"
      assert html =~ "mx-auto"
    end

    test "link has hover transition" do
      html = render(%{})

      assert html =~ "hover:text-indigo-400"
      assert html =~ "transition-colors"
    end
  end
end
