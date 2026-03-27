defmodule PrismaticWeb.Components.FeatureCardsTest do
  @moduledoc false
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.FeatureCards

  describe "feature_card/1" do
    test "renders card with required attributes" do
      html =
        render_component(&feature_card/1,
          title: "Email Analysis",
          description: "Investigate email addresses",
          icon: "envelope",
          href: "/hub/osint/analyze/email",
          features: ["Identity resolution", "Breach detection"]
        )

      assert html =~ "Email Analysis"
      assert html =~ "Investigate email addresses"
      assert html =~ "hero-envelope"
      assert html =~ "/hub/osint/analyze/email"
      assert html =~ "Identity resolution"
      assert html =~ "Breach detection"
      assert html =~ "hero-check-circle"
    end

    test "renders default gradient color" do
      html =
        render_component(&feature_card/1,
          title: "Test",
          description: "Desc",
          icon: "star",
          href: "/test",
          features: []
        )

      assert html =~ "from-blue-600 to-blue-700"
    end

    test "renders custom gradient color" do
      html =
        render_component(&feature_card/1,
          title: "Test",
          description: "Desc",
          icon: "star",
          href: "/test",
          features: [],
          color: "from-red-600 to-red-700"
        )

      assert html =~ "from-red-600 to-red-700"
    end

    test "renders multiple features as list items" do
      features = ["Feature A", "Feature B", "Feature C"]

      html =
        render_component(&feature_card/1,
          title: "Test",
          description: "Desc",
          icon: "star",
          href: "/test",
          features: features
        )

      for f <- features do
        assert html =~ f
      end
    end

    test "renders empty features list without errors" do
      html =
        render_component(&feature_card/1,
          title: "Test",
          description: "Desc",
          icon: "star",
          href: "/test",
          features: []
        )

      assert html =~ "Test"
    end
  end

  describe "stat_badge_card/1" do
    test "renders card with count and status badge" do
      html =
        render_component(&stat_badge_card/1,
          title: "Social Media",
          count: "7",
          status: :active,
          description: "Profiles discovered"
        )

      assert html =~ "Social Media"
      assert html =~ "7"
      assert html =~ "Active"
      assert html =~ "Profiles discovered"
      assert html =~ "bg-blue-500/10"
    end

    test "renders warning status" do
      html =
        render_component(&stat_badge_card/1,
          title: "Breaches",
          count: "2",
          status: :warning,
          description: "Found in breaches"
        )

      assert html =~ "Alert"
      assert html =~ "bg-red-500/10"
    end

    test "renders info status" do
      html =
        render_component(&stat_badge_card/1,
          title: "Links",
          count: "3",
          status: :info,
          description: "Associations"
        )

      assert html =~ "Info"
      assert html =~ "bg-purple-500/10"
    end

    test "renders success status" do
      html =
        render_component(&stat_badge_card/1,
          title: "Geo",
          count: "5",
          status: :success,
          description: "Locations"
        )

      assert html =~ "Good"
      assert html =~ "bg-green-500/10"
    end
  end

  describe "status_card/1" do
    test "renders healthy status" do
      html =
        render_component(&status_card/1,
          title: "DNS Health",
          status: :healthy,
          description: "DNS configuration OK"
        )

      assert html =~ "DNS Health"
      assert html =~ "Healthy"
      assert html =~ "DNS configuration OK"
      assert html =~ "bg-green-500/10"
    end

    test "renders secure status" do
      html =
        render_component(&status_card/1,
          title: "SSL Security",
          status: :secure,
          description: "Certificate valid"
        )

      assert html =~ "Secure"
      assert html =~ "bg-blue-500/10"
    end

    test "renders clean status" do
      html =
        render_component(&status_card/1,
          title: "Security",
          status: :clean,
          description: "No threats"
        )

      assert html =~ "Clean"
      assert html =~ "bg-green-500/10"
    end

    test "renders checking status" do
      html =
        render_component(&status_card/1,
          title: "Scanning",
          status: :checking,
          description: "In progress"
        )

      assert html =~ "Checking"
      assert html =~ "bg-yellow-500/10"
    end
  end
end
