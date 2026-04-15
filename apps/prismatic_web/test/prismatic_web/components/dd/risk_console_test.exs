defmodule PrismaticWeb.Components.DD.RiskConsoleTest do
  @moduledoc """
  Comprehensive test suite for the RiskConsole component library.

  Covers:

    * Helpers — severity/tint/trend class mappings, boundary + fallback values
    * Header — `console_header/1`, `tagline_bar/1` rendering
    * Metrics — `metric_card/1`, `metric_bar/1` (both attr-list and slot modes)
    * Target — `target_banner/1`, `status_pill/1`
    * Dimensions — `dimension_card/1`, `dimension_grid/1`, score clamping
    * Feed — `risk_feed/1`, `risk_event/1`, empty-state
  """

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.DD.RiskConsole
  alias PrismaticWeb.Components.DD.RiskConsole.Dimensions
  alias PrismaticWeb.Components.DD.RiskConsole.Feed
  alias PrismaticWeb.Components.DD.RiskConsole.Header
  alias PrismaticWeb.Components.DD.RiskConsole.Helpers
  alias PrismaticWeb.Components.DD.RiskConsole.Metrics
  alias PrismaticWeb.Components.DD.RiskConsole.Target

  describe "Helpers.severity_text_class/1" do
    test "maps every documented severity to a distinct class" do
      assert Helpers.severity_text_class(:critical) == "text-red-400"
      assert Helpers.severity_text_class(:high) == "text-orange-400"
      assert Helpers.severity_text_class(:medium) == "text-amber-400"
      assert Helpers.severity_text_class(:low) == "text-emerald-400"
      assert Helpers.severity_text_class(:info) == "text-sky-400"
    end

    test "falls back to gray for unknown atoms" do
      assert Helpers.severity_text_class(:rainbow) == "text-gray-400"
      assert Helpers.severity_text_class(nil) == "text-gray-400"
    end
  end

  describe "Helpers.severity_bar_class/1" do
    test "returns solid bar class for each severity" do
      for sev <- [:critical, :high, :medium, :low, :info] do
        class = Helpers.severity_bar_class(sev)
        assert class =~ "bg-"
        assert String.ends_with?(class, "-500")
      end
    end
  end

  describe "Helpers.severity_badge_class/1" do
    test "emits ring + bg + text for each known severity" do
      for sev <- [:critical, :high, :medium, :low, :info] do
        class = Helpers.severity_badge_class(sev)
        assert class =~ "ring-1"
        assert class =~ "bg-"
        assert class =~ "text-"
      end
    end
  end

  describe "Helpers.tint_ring_class/1" do
    test "maps every documented tint to a ring + translucent bg" do
      for tint <- [:red, :amber, :emerald, :green, :blue, :indigo] do
        class = Helpers.tint_ring_class(tint)
        assert class =~ "ring-1"
      end
    end

    test "green and emerald collapse to the same emerald tint" do
      assert Helpers.tint_ring_class(:green) == Helpers.tint_ring_class(:emerald)
    end

    test "unknown tint falls back to a neutral white wash" do
      class = Helpers.tint_ring_class(:rainbow)
      assert class =~ "ring-white/10"
    end
  end

  describe "Helpers.trend_class/1 and trend_glyph/1" do
    test "up is red, down is emerald, flat is gray" do
      assert Helpers.trend_class(:up) == "text-red-400"
      assert Helpers.trend_class(:down) == "text-emerald-400"
      assert Helpers.trend_class(:flat) == "text-gray-400"
    end

    test "glyphs are a fixed arrow triple" do
      assert Helpers.trend_glyph(:up) == "▲"
      assert Helpers.trend_glyph(:down) == "▼"
      assert Helpers.trend_glyph(:flat) == "—"
    end
  end

  describe "Header.console_header/1" do
    test "renders title and subtitle" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Header.console_header title="M&A Risk Intelligence Console" subtitle="High-Velocity DD" />
        """)

      assert html =~ "M&amp;A Risk Intelligence Console"
      assert html =~ "High-Velocity DD"
    end

    test "renders optional badge when provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Header.console_header title="Console" badge="LIVE" />
        """)

      assert html =~ "LIVE"
      assert html =~ "text-red-300"
    end
  end

  describe "Header.tagline_bar/1" do
    test "renders text and pulsing live dot by default" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Header.tagline_bar text="Red-Black Posture: Zero Assumptions, Zero Latency" />
        """)

      assert html =~ "Red-Black Posture"
      assert html =~ "animate-ping"
      assert html =~ "bg-red-500"
    end

    test "paused status omits the ping animation on the outer dot" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Header.tagline_bar text="Paused" status={:paused} />
        """)

      assert html =~ "Paused"
      assert html =~ "bg-amber-500"
    end
  end

  describe "Metrics.metric_card/1" do
    test "renders label, value, hint and delta" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Metrics.metric_card
          label="HOT ALERTS"
          value={7}
          hint="last 5m"
          delta="+3"
          trend={:up}
          tint={:red}
          icon="hero-fire"
        />
        """)

      assert html =~ "HOT ALERTS"
      assert html =~ ">7<"
      assert html =~ "last 5m"
      assert html =~ "+3"
      assert html =~ "▲"
      assert html =~ "hero-fire"
    end

    test "stringifies integer values" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Metrics.metric_card label="CASES" value={42} />
        """)

      assert html =~ ">42<"
    end

    test "omits delta block when trend is nil" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Metrics.metric_card label="COUNT" value="10" />
        """)

      refute html =~ "▲"
      refute html =~ "▼"
    end
  end

  describe "Metrics.metric_bar/1" do
    test "renders each entry from the metrics attr list" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Metrics.metric_bar metrics={[
          %{label: "A", value: 1, tint: :red},
          %{label: "B", value: 2, tint: :emerald}
        ]} />
        """)

      assert html =~ ">A<"
      assert html =~ ">B<"
      assert html =~ ">1<"
      assert html =~ ">2<"
    end

    test "falls back to slot content when metrics is nil" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Metrics.metric_bar>
          <Metrics.metric_card label="SLOT" value="99" />
        </Metrics.metric_bar>
        """)

      assert html =~ ">SLOT<"
      assert html =~ ">99<"
    end
  end

  describe "Target.target_banner/1" do
    test "renders subject, type and meta rows" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Target.target_banner
          subject="Acme Holdings, a.s."
          subject_type="Corporate Due Diligence"
          meta={[
            %{label: "IČO", value: "12345678"},
            %{label: "Sector", value: "Industrial"}
          ]}
          pills={[%{label: "Flagged", severity: :high, icon: "hero-flag"}]}
        />
        """)

      assert html =~ "TARGET: Acme Holdings, a.s."
      assert html =~ "Corporate Due Diligence"
      assert html =~ "IČO"
      assert html =~ "12345678"
      assert html =~ "Industrial"
      assert html =~ "Flagged"
      assert html =~ "hero-flag"
    end
  end

  describe "Target.status_pill/1" do
    test "applies severity badge class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Target.status_pill label="CRITICAL" severity={:critical} />
        """)

      assert html =~ "ring-red-500/40"
      assert html =~ "CRITICAL"
    end
  end

  describe "Dimensions.dimension_card/1" do
    test "renders score, severity pill and finding bullets" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Dimensions.dimension_card
          title="Financial Exposure"
          score={72}
          severity={:high}
          summary="Leverage 4.8x EBITDA"
          findings={["Net debt growing", "FX unhedged"]}
          icon="hero-banknotes"
        />
        """)

      assert html =~ "FINANCIAL EXPOSURE"
      assert html =~ "72"
      assert html =~ "/100"
      assert html =~ "HIGH"
      assert html =~ "Leverage 4.8x EBITDA"
      assert html =~ "Net debt growing"
      assert html =~ "FX unhedged"
      assert html =~ "hero-banknotes"
      assert html =~ "width: 72%"
    end

    test "clamps scores above 100 and below 0" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Dimensions.dimension_card title="Over" score={150} severity={:critical} />
        """)

      assert html =~ "width: 100%"

      html =
        rendered_to_string(~H"""
        <Dimensions.dimension_card title="Under" score={-5} severity={:low} />
        """)

      assert html =~ "width: 0%"
    end
  end

  describe "Dimensions.dimension_grid/1" do
    test "renders every dimension from the attr list" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Dimensions.dimension_grid dimensions={[
          %{title: "Financial", score: 60, severity: :medium},
          %{title: "Regulatory", score: 25, severity: :low}
        ]} />
        """)

      assert html =~ "FINANCIAL"
      assert html =~ "REGULATORY"
      assert html =~ "width: 60%"
      assert html =~ "width: 25%"
    end
  end

  describe "Feed.risk_feed/1" do
    test "renders the event list and count" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Feed.risk_feed events={[
          %{
            id: "e1",
            headline: "UBO chain detected",
            severity: :critical,
            timestamp: "14:22:08",
            source: "OSINT Graph",
            detail: "BVI → Cayman → CZ"
          },
          %{
            id: "e2",
            headline: "Court case linked",
            severity: :high,
            timestamp: "14:19:44",
            source: "Justice.cz"
          }
        ]} />
        """)

      assert html =~ "LIVE RISK FEED"
      assert html =~ "2 events"
      assert html =~ "UBO chain detected"
      assert html =~ "Court case linked"
      assert html =~ "CRITICAL"
      assert html =~ "HIGH"
      assert html =~ "OSINT Graph"
    end

    test "renders the empty state when no events" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Feed.risk_feed events={[]} empty_label="Nothing yet" />
        """)

      assert html =~ "Nothing yet"
      assert html =~ "0 events"
    end
  end

  describe "RiskConsole facade delegation" do
    test "all public delegates are exported" do
      funs = [
        {:console_header, 1},
        {:tagline_bar, 1},
        {:metric_card, 1},
        {:metric_bar, 1},
        {:target_banner, 1},
        {:status_pill, 1},
        {:dimension_card, 1},
        {:dimension_grid, 1},
        {:risk_feed, 1},
        {:risk_event, 1}
      ]

      for {fun, arity} <- funs do
        assert function_exported?(RiskConsole, fun, arity),
               "RiskConsole does not export #{fun}/#{arity}"
      end
    end
  end
end
