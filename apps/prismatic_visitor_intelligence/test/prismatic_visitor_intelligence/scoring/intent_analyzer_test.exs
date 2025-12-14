defmodule PrismaticVisitorIntelligence.Scoring.IntentAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Scoring.IntentAnalyzer

  describe "calculate/1" do
    test "returns low score for research pages" do
      event = %{page_url: "/blog/article", pages_visited: ["/blog", "/about"]}
      score = IntentAnalyzer.calculate(event)
      assert score < 0.3
    end

    test "returns higher score for pricing page" do
      event = %{page_url: "/pricing", pages_visited: ["/features"]}
      score = IntentAnalyzer.calculate(event)
      assert score > 0.2
    end

    test "returns high score for demo page" do
      event = %{page_url: "/demo", pages_visited: ["/pricing", "/features"]}
      score = IntentAnalyzer.calculate(event)
      assert score >= 0.3
    end

    test "returns very high score for multiple high-intent pages" do
      event = %{
        page_url: "/signup",
        pages_visited: ["/pricing", "/demo", "/contact", "/trial"]
      }
      score = IntentAnalyzer.calculate(event)
      assert score >= 0.5
    end

    test "applies recency modifier for recent activity" do
      recent = %{
        page_url: "/pricing",
        last_seen_at: DateTime.utc_now()
      }

      old = %{
        page_url: "/pricing",
        last_seen_at: DateTime.add(DateTime.utc_now(), -30 * 24 * 60 * 60, :second)
      }

      recent_score = IntentAnalyzer.calculate(recent)
      old_score = IntentAnalyzer.calculate(old)

      assert recent_score > old_score
    end

    test "applies frequency modifier for repeat visitors" do
      first_visit = %{page_url: "/pricing", visit_count: 1}
      frequent = %{page_url: "/pricing", visit_count: 5}

      first_score = IntentAnalyzer.calculate(first_visit)
      frequent_score = IntentAnalyzer.calculate(frequent)

      assert frequent_score > first_score
    end

    test "applies depth modifier for engaged visitors" do
      quick = %{page_url: "/pricing", page_views: 1, time_on_site_seconds: 10}
      engaged = %{page_url: "/pricing", page_views: 10, time_on_site_seconds: 600}

      quick_score = IntentAnalyzer.calculate(quick)
      engaged_score = IntentAnalyzer.calculate(engaged)

      assert engaged_score > quick_score
    end

    test "returns 0.0 for non-map input" do
      assert IntentAnalyzer.calculate(nil) == 0.0
      assert IntentAnalyzer.calculate("invalid") == 0.0
    end
  end

  describe "classify_intent/1" do
    test "classifies research phase" do
      assert IntentAnalyzer.classify_intent(0.1) == "research"
      assert IntentAnalyzer.classify_intent(0.15) == "research"
    end

    test "classifies awareness phase" do
      assert IntentAnalyzer.classify_intent(0.25) == "awareness"
      assert IntentAnalyzer.classify_intent(0.35) == "awareness"
    end

    test "classifies consideration phase" do
      assert IntentAnalyzer.classify_intent(0.45) == "consideration"
      assert IntentAnalyzer.classify_intent(0.55) == "consideration"
    end

    test "classifies decision phase" do
      assert IntentAnalyzer.classify_intent(0.65) == "decision"
      assert IntentAnalyzer.classify_intent(0.75) == "decision"
    end

    test "classifies ready_to_buy phase" do
      assert IntentAnalyzer.classify_intent(0.85) == "ready_to_buy"
      assert IntentAnalyzer.classify_intent(0.95) == "ready_to_buy"
      assert IntentAnalyzer.classify_intent(1.0) == "ready_to_buy"
    end

    test "handles boundary values" do
      assert IntentAnalyzer.classify_intent(0.0) == "research"
      assert IntentAnalyzer.classify_intent(0.2) == "awareness"
      assert IntentAnalyzer.classify_intent(0.4) == "consideration"
      assert IntentAnalyzer.classify_intent(0.6) == "decision"
      assert IntentAnalyzer.classify_intent(0.8) == "ready_to_buy"
    end
  end

  describe "recommended_actions/1" do
    test "returns awareness actions for low score" do
      actions = IntentAnalyzer.recommended_actions(0.15)
      assert is_list(actions)
      assert length(actions) >= 3
      assert Enum.any?(actions, &String.contains?(&1, "awareness"))
    end

    test "returns educational actions for awareness score" do
      actions = IntentAnalyzer.recommended_actions(0.25)
      assert Enum.any?(actions, &String.contains?(&1, "educational"))
    end

    test "returns nurture actions for consideration score" do
      actions = IntentAnalyzer.recommended_actions(0.5)
      assert Enum.any?(actions, &String.contains?(&1, "nurture"))
    end

    test "returns sales actions for decision score" do
      actions = IntentAnalyzer.recommended_actions(0.7)
      assert Enum.any?(actions, &String.contains?(String.downcase(&1), "demo") or String.contains?(String.downcase(&1), "sales"))
    end

    test "returns immediate actions for ready_to_buy score" do
      actions = IntentAnalyzer.recommended_actions(0.9)
      assert Enum.any?(actions, &String.contains?(String.downcase(&1), "immediate") or String.contains?(String.downcase(&1), "high priority"))
    end

    test "returns list of strings" do
      for score <- [0.1, 0.3, 0.5, 0.7, 0.9] do
        actions = IntentAnalyzer.recommended_actions(score)
        assert Enum.all?(actions, &is_binary/1)
      end
    end
  end
end
