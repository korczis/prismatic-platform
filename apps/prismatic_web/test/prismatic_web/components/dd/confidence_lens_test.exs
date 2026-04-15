defmodule PrismaticWeb.Components.DD.ConfidenceLensTest do
  @moduledoc """
  Comprehensive test suite for the ConfidenceLens component library.

  Covers:

    * Helpers — severity thresholds, class maps, SVG geometry (sparkline +
      gauge math), clamping.
    * Hero — title + subtitle rendering, emphasis word substitution,
      doctrine caption pulse behavior.
    * Gauge — SVG rendering, severity-driven stroke, caption.
    * Probe — single tile, strip with attr list, slot fallback, sparkline.
    * Alert — pill variants, strip composition.
    * Drift — panel rendering, dual-accent pair with shared warning footer.
    * Brand — footer structure.
  """

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.DD.ConfidenceLens
  alias PrismaticWeb.Components.DD.ConfidenceLens.Alert
  alias PrismaticWeb.Components.DD.ConfidenceLens.Brand
  alias PrismaticWeb.Components.DD.ConfidenceLens.Drift
  alias PrismaticWeb.Components.DD.ConfidenceLens.Gauge
  alias PrismaticWeb.Components.DD.ConfidenceLens.Helpers
  alias PrismaticWeb.Components.DD.ConfidenceLens.Hero
  alias PrismaticWeb.Components.DD.ConfidenceLens.Probe

  describe "Helpers.score_severity/1 — inverted thresholds" do
    test ":critical at 95+" do
      assert Helpers.score_severity(95) == :critical
      assert Helpers.score_severity(98) == :critical
      assert Helpers.score_severity(100) == :critical
    end

    test ":warning in 80..94" do
      assert Helpers.score_severity(80) == :warning
      assert Helpers.score_severity(91) == :warning
      assert Helpers.score_severity(94) == :warning
    end

    test ":aligned below 80" do
      assert Helpers.score_severity(0) == :aligned
      assert Helpers.score_severity(79) == :aligned
      assert Helpers.score_severity(50) == :aligned
    end

    test "score_text_class/score_stroke_class delegate to severity" do
      assert Helpers.score_text_class(98) == "text-red-400"
      assert Helpers.score_stroke_class(50) == "stroke-emerald-500"
    end
  end

  describe "Helpers class maps" do
    test "severity_text_class covers every documented atom" do
      assert Helpers.severity_text_class(:critical) == "text-red-400"
      assert Helpers.severity_text_class(:warning) == "text-amber-400"
      assert Helpers.severity_text_class(:aligned) == "text-emerald-400"
      assert Helpers.severity_text_class(:rainbow) == "text-gray-400"
    end

    test "severity_stroke_class emits stroke-* classes" do
      for sev <- [:critical, :warning, :aligned] do
        class = Helpers.severity_stroke_class(sev)
        assert String.starts_with?(class, "stroke-")
      end
    end

    test "severity_pill_class bundles ring + bg + text" do
      for sev <- [:critical, :warning, :aligned] do
        class = Helpers.severity_pill_class(sev)
        assert class =~ "ring-1"
        assert class =~ "bg-"
        assert class =~ "text-"
      end
    end

    test "accent_* maps distinguish model vs reality" do
      assert Helpers.accent_text_class(:model) == "text-sky-300"
      assert Helpers.accent_text_class(:reality) == "text-red-300"
      assert Helpers.accent_stroke_class(:model) == "stroke-sky-400"
      assert Helpers.accent_stroke_class(:reality) == "stroke-red-500"

      assert Helpers.accent_ring_class(:model) =~ "ring-sky"
      assert Helpers.accent_ring_class(:reality) =~ "ring-red"
    end
  end

  describe "Helpers.clamp_score/1" do
    test "clamps into [0, 100]" do
      assert Helpers.clamp_score(-5) == 0
      assert Helpers.clamp_score(0) == 0
      assert Helpers.clamp_score(50) == 50
      assert Helpers.clamp_score(100) == 100
      assert Helpers.clamp_score(150) == 100
    end

    test "non-integers return 0" do
      assert Helpers.clamp_score(nil) == 0
      assert Helpers.clamp_score("90") == 0
      assert Helpers.clamp_score(99.9) == 0
    end
  end

  describe "Helpers.circumference/1 and dashoffset/2" do
    test "circumference is 2πr" do
      assert_in_delta Helpers.circumference(40), 251.327, 0.01
    end

    test "dashoffset is circumference at score 0 and 0 at score 100" do
      r = 40
      circ = Helpers.circumference(r)
      assert_in_delta Helpers.dashoffset(0, r), circ, 0.01
      assert_in_delta Helpers.dashoffset(100, r), 0.0, 0.01
    end

    test "dashoffset is half circumference at score 50" do
      r = 40
      assert_in_delta Helpers.dashoffset(50, r), Helpers.circumference(r) / 2, 0.01
    end

    test "dashoffset clamps over-100 scores" do
      assert_in_delta Helpers.dashoffset(150, 40), 0.0, 0.01
    end
  end

  describe "Helpers.sparkline_path/3" do
    test "flat segment for empty list" do
      path = Helpers.sparkline_path([], 100, 20)
      assert path == "M 0.0,10.0 L 100.0,10.0"
    end

    test "flat segment for single value" do
      path = Helpers.sparkline_path([42], 100, 20)
      assert path == "M 0.0,10.0 L 100.0,10.0"
    end

    test "known 3-point path" do
      assert Helpers.sparkline_path([0, 5, 10], 20, 10) == "M 0.0,10.0 L 10.0,5.0 L 20.0,0.0"
    end

    test "two-point path is M x,y L x,y" do
      path = Helpers.sparkline_path([1, 2], 10, 10)
      assert path =~ ~r{^M \d+\.\d+,\d+\.\d+ L \d+\.\d+,\d+\.\d+$}
    end

    test "ascending list ends below starting y (y decreases as value rises)" do
      path = Helpers.sparkline_path([0, 10], 10, 10)
      ["M", start, "L", stop] = String.split(path, " ", trim: true)
      {_sx, sy} = parse_point(start)
      {_ex, ey} = parse_point(stop)
      assert ey < sy
    end

    test "flat series is rendered as a horizontal line" do
      path = Helpers.sparkline_path([5, 5, 5], 20, 10)
      # With flat values, the helper's range fallback is 1.0 and every
      # value maps to y = height (bottom of box).
      assert path =~ "0.0,10.0"
      assert path =~ "20.0,10.0"
    end

    test "every segment after the first carries an explicit L prefix" do
      path = Helpers.sparkline_path([1, 2, 3, 4, 5], 40, 10)
      l_count = path |> String.graphemes() |> Enum.count(&(&1 == "L"))
      # 5 points → 1 M + 4 L
      assert l_count == 4
    end
  end

  describe "Hero.lens_hero/1" do
    test "renders title and subtitle" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Hero.lens_hero
          title="CONFIDENCE IS NOT TRUTH"
          subtitle="Models don't fail when they're wrong. They fail when they're not corrected."
        />
        """)

      assert html =~ "CONFIDENCE IS NOT TRUTH"
      assert html =~ "Models don&#39;t fail"
    end

    test "wraps emphasis word in a red span when present" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Hero.lens_hero
          title="CONFIDENCE IS NOT TRUTH"
          subtitle="They fail when they're not corrected."
          emphasis_word="not corrected"
        />
        """)

      assert html =~ ~s(<span class="text-red-400 font-semibold">not corrected</span>)
    end

    test "falls back to plain text when emphasis word is missing" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Hero.lens_hero title="X" subtitle="no emphasis here" emphasis_word="NOT PRESENT" />
        """)

      refute html =~ "text-red-400 font-semibold"
      assert html =~ "no emphasis here"
    end
  end

  describe "Hero.doctrine_caption/1" do
    test "pulses when emphasis? is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Hero.doctrine_caption text="NO FEEDBACK LOOP" emphasis?={true} />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "text-red-400"
      assert html =~ "NO FEEDBACK LOOP"
    end

    test "plain gray when emphasis? is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Hero.doctrine_caption text="NO FEEDBACK LOOP" />
        """)

      refute html =~ "animate-pulse"
      assert html =~ "text-gray-500"
    end
  end

  describe "Gauge.confidence_gauge/1" do
    test "renders the score, label, caption and a stroke-dasharray arc" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Gauge.confidence_gauge score={98} caption="NO FEEDBACK LOOP" />
        """)

      assert html =~ "98%"
      assert html =~ "CONFIDENCE"
      assert html =~ "NO FEEDBACK LOOP"
      assert html =~ "stroke-dasharray"
      assert html =~ "stroke-dashoffset"
      # severity: 98 is critical → red stroke
      assert html =~ "stroke-red-500"
      assert html =~ "text-red-400"
    end

    test "low score renders emerald stroke and text" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Gauge.confidence_gauge score={40} />
        """)

      assert html =~ "40%"
      assert html =~ "stroke-emerald-500"
      assert html =~ "text-emerald-400"
    end

    test "severity_override forces colour regardless of score" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Gauge.confidence_gauge score={40} severity_override={:critical} />
        """)

      assert html =~ "stroke-red-500"
    end

    test "clamps out-of-range scores" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Gauge.confidence_gauge score={150} />
        """)

      assert html =~ "100%"
      refute html =~ "150%"
    end
  end

  describe "Probe.probe_tile/1" do
    test "renders label, value, sub_label and a sparkline" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Probe.probe_tile
          label="ASSUMPTIONS"
          score={97}
          sparkline={[1, 2, 4, 6, 8]}
          sub_label="Probability"
        />
        """)

      assert html =~ "ASSUMPTIONS"
      assert html =~ ">97<"
      assert html =~ "Probability"
      assert html =~ "<svg"
      assert html =~ ~s(viewBox="0 0 120 28")
      # critical score → red stroke
      assert html =~ "stroke-red-500"
    end

    test "accent override wins over severity for sparkline stroke" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Probe.probe_tile label="X" score={98} sparkline={[1, 2, 3]} accent={:model} />
        """)

      assert html =~ "stroke-sky-400"
      refute html =~ "stroke-red-500"
    end

    test "omits sparkline when not provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Probe.probe_tile label="X" score={50} />
        """)

      refute html =~ "<svg"
    end
  end

  describe "Probe.probe_strip/1" do
    test "renders every probe from the attr list" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Probe.probe_strip probes={[
          %{label: "ONE", score: 10},
          %{label: "TWO", score: 20}
        ]} />
        """)

      assert html =~ ">ONE<"
      assert html =~ ">TWO<"
      assert html =~ ">10<"
      assert html =~ ">20<"
    end

    test "falls back to slot content" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Probe.probe_strip>
          <Probe.probe_tile label="SLOT" score={42} />
        </Probe.probe_strip>
        """)

      assert html =~ ">SLOT<"
      assert html =~ ">42<"
    end
  end

  describe "Alert.alert_pill/1" do
    test "renders label + icon + severity pill classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Alert.alert_pill label="UNVERIFIED SOURCE" severity={:critical} detail="82%" />
        """)

      assert html =~ "UNVERIFIED SOURCE"
      assert html =~ "hero-exclamation-triangle"
      assert html =~ "ring-red-500/40"
      assert html =~ "· 82%"
    end
  end

  describe "Alert.alert_strip/1" do
    test "renders every alert from the attr list" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Alert.alert_strip alerts={[
          %{label: "SELECTIVE DATA", severity: :warning},
          %{label: "UNVERIFIED SOURCE", severity: :critical}
        ]} />
        """)

      assert html =~ "SELECTIVE DATA"
      assert html =~ "UNVERIFIED SOURCE"
    end
  end

  describe "Drift.drift_panel/1" do
    test "renders title, svg path, footer_label, and warning" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Drift.drift_panel
          title="MODELED PREDICTION"
          values={[1, 3, 5, 7, 9]}
          accent={:model}
          footer_label="MODEL SAYS"
          warning_label="MODEL DRIFT"
          warning_severity={:critical}
        />
        """)

      assert html =~ "MODELED PREDICTION"
      assert html =~ "MODEL SAYS"
      assert html =~ "MODEL DRIFT"
      assert html =~ "stroke-sky-400"
      assert html =~ "ring-sky-500/30"
      # warning_severity drives footer color
      assert html =~ "text-red-400"
    end
  end

  describe "Drift.drift_pair/1" do
    test "renders both model and reality panels with shared warning" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Drift.drift_pair
          model={%{title: "MODELED PREDICTION", values: [1, 2, 3], footer_label: "MODEL SAYS"}}
          reality={%{title: "REALITY", values: [3, 2, 1], footer_label: "REALITY GOES"}}
          warning_label="NO FEEDBACK LOOP"
          warning_severity={:critical}
        />
        """)

      assert html =~ "MODELED PREDICTION"
      assert html =~ "REALITY"
      assert html =~ "MODEL SAYS"
      assert html =~ "REALITY GOES"
      assert html =~ "stroke-sky-400"
      assert html =~ "stroke-red-500"
      # warning_label appears twice (once per panel)
      occurrences = html |> String.split("NO FEEDBACK LOOP") |> length() |> Kernel.-(1)
      assert occurrences == 2
    end
  end

  describe "Brand.brand_footer/1" do
    test "renders wordmark + tagline + svg triangle" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Brand.brand_footer />
        """)

      assert html =~ "PRISMATIC"
      assert html =~ "Reality-Enforced Decision Infrastructure"
      assert html =~ "confidence-lens-brand-grad"
      assert html =~ "<svg"
    end

    test "custom wordmark and tagline" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Brand.brand_footer wordmark="CUSTOM" tagline="hello" />
        """)

      assert html =~ "CUSTOM"
      assert html =~ "hello"
    end
  end

  describe "ConfidenceLens facade delegation" do
    test "all public delegates are exported" do
      funs = [
        {:lens_hero, 1},
        {:doctrine_caption, 1},
        {:confidence_gauge, 1},
        {:probe_tile, 1},
        {:probe_strip, 1},
        {:alert_pill, 1},
        {:alert_strip, 1},
        {:drift_panel, 1},
        {:drift_pair, 1},
        {:brand_footer, 1}
      ]

      for {fun, arity} <- funs do
        assert function_exported?(ConfidenceLens, fun, arity),
               "ConfidenceLens does not export #{fun}/#{arity}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # helpers (local to this test file)
  # ---------------------------------------------------------------------------

  @spec parse_point(String.t()) :: {float(), float()}
  defp parse_point(point) do
    [x, y] = String.split(point, ",", parts: 2)
    {String.to_float(x), String.to_float(y)}
  end
end
