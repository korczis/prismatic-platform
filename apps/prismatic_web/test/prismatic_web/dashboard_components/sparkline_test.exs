defmodule PrismaticWeb.DashboardComponents.SparklineTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DashboardComponents.Sparkline

  describe "sparkline/1" do
    test "renders canvas element with required attrs" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-1",
          data: [1, 2, 3, 4, 5]
        )

      assert html =~ ~s|<canvas|
      assert html =~ ~s|id="spark-1"|
      assert html =~ "phx-hook=\"DashboardSparkline\""
    end

    test "encodes data as JSON in data-sparkline attribute" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-2",
          data: [10, 20, 30]
        )

      assert html =~ "data-sparkline=\"[10,20,30]\""
    end

    test "uses status_color for each variant" do
      for variant <- [:info, :healthy, :warning, :critical, :neutral] do
        html =
          render_component(&Sparkline.sparkline/1,
            id: "spark-#{variant}",
            data: [1, 2, 3],
            variant: variant
          )

        assert html =~ "data-color=\"#"
        assert html =~ ~s|id="spark-#{variant}"|
      end
    end

    test "respects width and height attrs" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-size",
          data: [1, 2, 3],
          width: 200,
          height: 50
        )

      assert html =~ ~s|width="200"|
      assert html =~ ~s|height="50"|
    end

    test "fill attribute toggles data-fill" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-fill",
          data: [1, 2, 3],
          fill: true
        )

      assert html =~ "data-fill=\"true\""
    end

    test "accepts aria_label for accessibility" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-a11y",
          data: [1, 2, 3],
          aria_label: "Custom trend description"
        )

      assert html =~ "aria-label=\"Custom trend description\""
    end

    test "defaults aria-label to generic description when not provided" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-default-a11y",
          data: [1, 2, 3]
        )

      assert html =~ "aria-label=\"Trend sparkline chart\""
    end

    test "renders role=img for accessibility" do
      html =
        render_component(&Sparkline.sparkline/1,
          id: "spark-role",
          data: [1, 2, 3]
        )

      assert html =~ "role=\"img\""
    end

    test "raises on invalid variant" do
      assert_raise ArgumentError, ~r/expected.*to be one of/, fn ->
        render_component(&Sparkline.sparkline/1,
          id: "spark-bad",
          data: [1, 2, 3],
          variant: :bogus
        )
      end
    end
  end
end
