defmodule PrismaticWeb.Components.ProgressBarTest do
  @moduledoc false
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.ProgressBar

  describe "progress_bar/1" do
    test "renders with integer value" do
      html = render_component(&ProgressBar.progress_bar/1, value: 75)

      assert html =~ ~s(style="width: 75.0%")
      assert html =~ ~s(aria-valuenow="75.0")
      assert html =~ "bg-blue-500"
    end

    test "renders with float value" do
      html = render_component(&ProgressBar.progress_bar/1, value: 33.3)

      assert html =~ ~s(style="width: 33.3%")
    end

    test "renders with zero value" do
      html = render_component(&ProgressBar.progress_bar/1, value: 0)

      assert html =~ ~s(style="width: 0.0%")
    end

    test "clamps value above 100" do
      html = render_component(&ProgressBar.progress_bar/1, value: 150)

      assert html =~ ~s(style="width: 100.0%")
    end

    test "clamps negative value to 0" do
      html = render_component(&ProgressBar.progress_bar/1, value: -10)

      assert html =~ ~s(style="width: 0.0%")
    end

    test "handles nil value gracefully" do
      html = render_component(&ProgressBar.progress_bar/1, value: nil)

      assert html =~ ~s(style="width: 0.0%")
    end

    test "handles string value" do
      html = render_component(&ProgressBar.progress_bar/1, value: "42.5")

      assert html =~ ~s(style="width: 42.5%")
    end

    test "respects max parameter" do
      html = render_component(&ProgressBar.progress_bar/1, value: 3, max: 10)

      assert html =~ ~s(style="width: 30.0%")
    end

    test "renders green color" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50, color: "green")

      assert html =~ "bg-green-500"
    end

    test "renders red color" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50, color: "red")

      assert html =~ "bg-red-500"
    end

    test "renders small size" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50, size: "sm")

      assert html =~ "h-1.5"
    end

    test "renders large size" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50, size: "lg")

      assert html =~ "h-3"
    end

    test "renders label when provided" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50, label: "Processing...")

      assert html =~ "Processing..."
      assert html =~ ~s(aria-label="Processing...")
    end

    test "does not render label when nil" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50)

      refute html =~ "<span"
    end

    test "includes accessibility attributes" do
      html = render_component(&ProgressBar.progress_bar/1, value: 75)

      assert html =~ ~s(role="progressbar")
      assert html =~ ~s(aria-valuemin="0")
      assert html =~ ~s(aria-valuemax="100")
    end

    test "applies custom class" do
      html = render_component(&ProgressBar.progress_bar/1, value: 50, class: "mt-4")

      assert html =~ "mt-4"
    end
  end
end
