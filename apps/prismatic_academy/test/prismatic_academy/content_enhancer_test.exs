defmodule PrismaticAcademy.ContentEnhancerTest do
  use ExUnit.Case

  alias PrismaticAcademy.ContentAnalytics
  alias PrismaticAcademy.ContentEnhancer
  alias PrismaticAcademy.ContentEnhancer.ContentMetrics
  alias PrismaticAcademy.ContentEnhancer.Enhancement

  @ets_table :prismatic_academy_content_metrics

  setup do
    # Clean up ETS table if it exists
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete(@ets_table)
    end

    ContentAnalytics.init()

    # Start GenServer with a unique name to avoid conflicts
    name = :"content_enhancer_#{System.unique_integer([:positive])}"

    {:ok, pid} =
      GenServer.start_link(ContentEnhancer, [auto_scan: false], name: name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)

      if :ets.whereis(@ets_table) != :undefined do
        :ets.delete(@ets_table)
      end
    end)

    %{pid: pid, name: name}
  end

  # -- ContentMetrics struct --

  describe "ContentMetrics struct" do
    test "creates struct with content_id as required key" do
      metrics = %ContentMetrics{content_id: "test-content"}
      assert metrics.content_id == "test-content"
    end

    test "has correct default values" do
      metrics = %ContentMetrics{content_id: "test"}
      assert metrics.view_count == 0
      assert metrics.unique_viewers == 0
      assert metrics.completion_rate == 0.0
      assert metrics.avg_time_spent == 0
      assert metrics.median_time_spent == 0
      assert metrics.bounce_rate == 0.0
      assert metrics.engagement_score == 0.0
      assert metrics.confusion_points == []
      assert metrics.success_indicators == []
      assert metrics.feedback_sentiment == 0.5
      assert metrics.scroll_depth_avg == 0.0
      assert metrics.interaction_count == 0
      assert metrics.help_request_count == 0
      assert metrics.content_health_score == 0.0
      assert metrics.updated_at == nil
    end

    test "enforces content_id as required" do
      assert_raise ArgumentError, fn ->
        struct!(ContentMetrics, %{})
      end
    end
  end

  # -- ContentMetrics.calculate_health_score/1 --

  describe "ContentMetrics.calculate_health_score/1" do
    test "returns 0.0 for worst-case metrics" do
      metrics = %ContentMetrics{
        content_id: "bad",
        completion_rate: 0.0,
        engagement_score: 0.0,
        feedback_sentiment: 0.0,
        bounce_rate: 1.0,
        confusion_points: build_confusion_points(100),
        view_count: 10
      }

      score = ContentMetrics.calculate_health_score(metrics)
      assert score == 0.0
    end

    test "returns high score for excellent metrics" do
      metrics = %ContentMetrics{
        content_id: "great",
        completion_rate: 1.0,
        engagement_score: 1.0,
        feedback_sentiment: 1.0,
        bounce_rate: 0.0,
        confusion_points: [],
        view_count: 100
      }

      score = ContentMetrics.calculate_health_score(metrics)
      # 1.0*0.30 + 1.0*0.25 + 1.0*0.20 + 1.0*0.15 + 1.0*0.10 = 1.0
      assert score == 1.0
    end

    test "correctly weights completion_rate at 30%" do
      base = %ContentMetrics{
        content_id: "t",
        completion_rate: 1.0,
        engagement_score: 0.0,
        feedback_sentiment: 0.0,
        bounce_rate: 1.0,
        confusion_points: [],
        view_count: 0
      }

      score = ContentMetrics.calculate_health_score(base)
      # 1.0*0.30 + 0.0*0.25 + 0.0*0.20 + (1-1.0)*0.15 + (1-0)*0.10 = 0.4
      assert score == 0.4
    end

    test "correctly weights engagement_score at 25%" do
      metrics = %ContentMetrics{
        content_id: "t",
        completion_rate: 0.0,
        engagement_score: 1.0,
        feedback_sentiment: 0.0,
        bounce_rate: 1.0,
        confusion_points: [],
        view_count: 0
      }

      score = ContentMetrics.calculate_health_score(metrics)
      # 0 + 0.25 + 0 + 0 + 0.1 = 0.35
      assert score == 0.35
    end

    test "accounts for confusion density" do
      # Many confusion points with few views => high density
      metrics = %ContentMetrics{
        content_id: "t",
        completion_rate: 0.0,
        engagement_score: 0.0,
        feedback_sentiment: 0.0,
        bounce_rate: 0.0,
        confusion_points: build_confusion_points(20),
        view_count: 10
      }

      score = ContentMetrics.calculate_health_score(metrics)
      # confusion_density = min(1.0, 20/10) = 1.0
      # 0 + 0 + 0 + 0.15 + (1-1.0)*0.10 = 0.15
      assert score == 0.15
    end

    test "confusion density is 0.0 when view_count is 0" do
      metrics = %ContentMetrics{
        content_id: "t",
        completion_rate: 0.0,
        engagement_score: 0.0,
        feedback_sentiment: 0.0,
        bounce_rate: 0.0,
        confusion_points: build_confusion_points(5),
        view_count: 0
      }

      score = ContentMetrics.calculate_health_score(metrics)
      # confusion_density = 0.0 (view_count == 0 branch)
      # 0 + 0 + 0 + 0.15 + (1-0)*0.10 = 0.25
      assert score == 0.25
    end

    test "score is always between 0.0 and 1.0" do
      for _ <- 1..20 do
        metrics = %ContentMetrics{
          content_id: "rand",
          completion_rate: :rand.uniform() * 1.5,
          engagement_score: :rand.uniform() * 1.5,
          feedback_sentiment: :rand.uniform() * 1.5,
          bounce_rate: :rand.uniform(),
          confusion_points: build_confusion_points(:rand.uniform(30)),
          view_count: :rand.uniform(100)
        }

        score = ContentMetrics.calculate_health_score(metrics)
        assert score >= 0.0
        assert score <= 1.0
      end
    end

    test "score is rounded to 4 decimal places" do
      metrics = %ContentMetrics{
        content_id: "t",
        completion_rate: 0.333,
        engagement_score: 0.666,
        feedback_sentiment: 0.111,
        bounce_rate: 0.222,
        confusion_points: build_confusion_points(3),
        view_count: 7
      }

      score = ContentMetrics.calculate_health_score(metrics)
      str = Float.to_string(score)
      parts = String.split(str, ".")

      if length(parts) == 2 do
        decimal_part = Enum.at(parts, 1)
        assert String.length(decimal_part) <= 4
      end
    end
  end

  # -- Enhancement struct --

  describe "Enhancement struct" do
    test "Enhancement.new/4 creates enhancement with generated ID" do
      enh = Enhancement.new("content-1", :clarity, "Add examples", 0.9)

      assert String.starts_with?(enh.id, "enh_")
      assert String.length(enh.id) == 4 + 24
      assert enh.content_id == "content-1"
      assert enh.enhancement_type == :clarity
      assert enh.suggestion == "Add examples"
      assert enh.confidence_score == 0.9
      assert enh.priority == :medium
      assert enh.supporting_data == %{}
      assert enh.status == :pending
      assert %DateTime{} = enh.created_at
    end

    test "Enhancement.new/5 accepts keyword options" do
      enh =
        Enhancement.new("content-1", :engagement, "Add hook", 0.85,
          priority: :critical,
          supporting_data: %{bounce_rate: 0.7}
        )

      assert enh.priority == :critical
      assert enh.supporting_data == %{bounce_rate: 0.7}
    end

    test "two calls to new/4 generate different IDs" do
      enh1 = Enhancement.new("c", :clarity, "s1", 0.5)
      enh2 = Enhancement.new("c", :clarity, "s2", 0.5)

      assert enh1.id != enh2.id
    end
  end

  # -- detect_needed_enhancements/1 --

  describe "detect_needed_enhancements/1" do
    test "returns empty list for healthy content" do
      metrics = %ContentMetrics{
        content_id: "healthy",
        view_count: 100,
        bounce_rate: 0.1,
        completion_rate: 0.9,
        engagement_score: 0.8,
        feedback_sentiment: 0.7,
        scroll_depth_avg: 0.9,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      assert enhancements == []
    end

    test "detects high bounce rate engagement issue" do
      metrics = %ContentMetrics{
        content_id: "bouncy",
        view_count: 50,
        bounce_rate: 0.7,
        completion_rate: 0.8,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :engagement in types
    end

    test "bounce rate > 0.6 gets :critical priority" do
      metrics = %ContentMetrics{
        content_id: "very-bouncy",
        view_count: 50,
        bounce_rate: 0.8,
        completion_rate: 0.8,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      engagement_enh = Enum.find(enhancements, &(&1.enhancement_type == :engagement))
      assert engagement_enh.priority == :critical
    end

    test "detects low completion rate with sufficient views" do
      metrics = %ContentMetrics{
        content_id: "incomplete",
        view_count: 20,
        bounce_rate: 0.2,
        completion_rate: 0.3,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :structure in types
    end

    test "does not detect completion issue with insufficient views" do
      metrics = %ContentMetrics{
        content_id: "few-views",
        view_count: 5,
        bounce_rate: 0.2,
        completion_rate: 0.3,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      # completion_rate < 0.6 but view_count < 10, so no :structure from completion detection
      # (structure from scroll_depth might fire but only if scroll_depth_avg < 0.5)
      refute :structure in types
    end

    test "detects clarity issues with >= 3 confusion points" do
      metrics = %ContentMetrics{
        content_id: "confusing",
        view_count: 50,
        bounce_rate: 0.2,
        completion_rate: 0.8,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: build_confusion_points(5),
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :clarity in types
    end

    test "does not detect clarity issues with < 3 confusion points" do
      metrics = %ContentMetrics{
        content_id: "slightly-confusing",
        view_count: 50,
        bounce_rate: 0.2,
        completion_rate: 0.8,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: build_confusion_points(2),
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      refute :clarity in types
    end

    test "detects difficulty too hard - low sentiment + low completion" do
      metrics = %ContentMetrics{
        content_id: "too-hard",
        view_count: 50,
        bounce_rate: 0.2,
        completion_rate: 0.4,
        engagement_score: 0.5,
        feedback_sentiment: 0.2,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :difficulty in types
    end

    test "detects difficulty too easy - high completion + low engagement" do
      metrics = %ContentMetrics{
        content_id: "too-easy",
        view_count: 50,
        bounce_rate: 0.2,
        completion_rate: 0.98,
        engagement_score: 0.2,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :difficulty in types
    end

    test "detects structure issues with low scroll depth" do
      metrics = %ContentMetrics{
        content_id: "bad-structure",
        view_count: 20,
        bounce_rate: 0.2,
        completion_rate: 0.5,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.3,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :structure in types
    end

    test "enhancements are sorted by priority descending then confidence descending" do
      metrics = %ContentMetrics{
        content_id: "multi-issue",
        view_count: 50,
        bounce_rate: 0.8,
        completion_rate: 0.2,
        engagement_score: 0.1,
        feedback_sentiment: 0.2,
        scroll_depth_avg: 0.3,
        confusion_points: build_confusion_points(7),
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      assert length(enhancements) > 1

      priorities = Enum.map(enhancements, & &1.priority)

      priority_values =
        Enum.map(priorities, fn
          :critical -> 4
          :high -> 3
          :medium -> 2
          :low -> 1
        end)

      # Verify sorted descending by priority
      assert priority_values == Enum.sort(priority_values, :desc)
    end
  end

  # -- GenServer start_link and init --

  describe "GenServer lifecycle" do
    test "start_link initializes with default state", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "init with custom options" do
      name = :"custom_enhancer_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        GenServer.start_link(
          ContentEnhancer,
          [
            scan_interval: 60_000,
            auto_apply_threshold: 0.7,
            auto_scan: false
          ],
          name: name
        )

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  # -- get_health_overview via GenServer --

  describe "get_health_overview/0 via GenServer" do
    test "returns initial empty overview", %{pid: pid} do
      {:ok, overview} = GenServer.call(pid, :get_health_overview, 5_000)

      assert overview.tracked_content_count == 0
      assert overview.total_pipeline_runs == 0
      assert overview.total_enhancements_applied == 0
      assert overview.last_scan_at == nil
      assert overview.content_health == %{}
    end
  end

  # -- get_enhancement_history via GenServer --

  describe "get_enhancement_history via GenServer" do
    test "returns empty list for unknown content", %{pid: pid} do
      {:ok, history} = GenServer.call(pid, {:get_history, "nonexistent"}, 5_000)
      assert history == []
    end
  end

  # -- run_pipeline via GenServer --

  describe "run_pipeline via GenServer" do
    test "runs pipeline on content with default metrics", %{pid: pid} do
      {result, _state} = run_pipeline_direct(pid, "fresh-content")
      assert {:ok, enhancements} = result
      assert is_list(enhancements)
    end

    test "pipeline returns error when analytics not initialized", %{pid: pid} do
      :ets.delete(@ets_table)

      {result, _state} = run_pipeline_direct(pid, "no-table-content")
      assert {:error, :not_initialized} = result
    end

    test "pipeline detects enhancements for problematic content", %{pid: pid} do
      # Set up content with known issues
      setup_problematic_content("problem-content")

      {result, _state} = run_pipeline_direct(pid, "problem-content")
      assert {:ok, enhancements} = result
      assert enhancements != []
    end

    test "pipeline increments pipeline_runs counter", %{pid: pid} do
      {:ok, before} = GenServer.call(pid, :get_health_overview, 5_000)
      assert before.total_pipeline_runs == 0

      GenServer.call(pid, {:run_pipeline, "content-x"}, 5_000)
      {:ok, after_run} = GenServer.call(pid, :get_health_overview, 5_000)
      assert after_run.total_pipeline_runs == 1
    end

    test "pipeline stores health score", %{pid: pid} do
      GenServer.call(pid, {:run_pipeline, "content-y"}, 5_000)
      {:ok, overview} = GenServer.call(pid, :get_health_overview, 5_000)

      assert Map.has_key?(overview.content_health, "content-y")
      score = overview.content_health["content-y"]
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "pipeline stores enhancement history", %{pid: pid} do
      setup_problematic_content("history-content")
      GenServer.call(pid, {:run_pipeline, "history-content"}, 5_000)

      {:ok, history} = GenServer.call(pid, {:get_history, "history-content"}, 5_000)
      assert history != []
    end

    test "high confidence enhancements are auto-applied", %{pid: pid} do
      # Set up content with extremely high bounce rate for high confidence
      set_metrics("auto-apply-test", %ContentMetrics{
        content_id: "auto-apply-test",
        view_count: 100,
        bounce_rate: 0.95,
        completion_rate: 0.8,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: [],
        updated_at: DateTime.utc_now()
      })

      {:ok, enhancements} = GenServer.call(pid, {:run_pipeline, "auto-apply-test"}, 5_000)

      applied = Enum.filter(enhancements, &(&1.status == :applied))
      testing = Enum.filter(enhancements, &(&1.status == :testing))

      # At least some should be categorized
      assert length(applied) + length(testing) == length(enhancements)

      # Applied ones should have applied_at set
      for enh <- applied do
        assert %DateTime{} = enh.applied_at
      end

      # Testing ones should not have applied_at
      for enh <- testing do
        assert enh.applied_at == nil
      end
    end
  end

  # -- handle_info for unknown messages --

  describe "handle_info/2" do
    test "ignores unknown messages without crashing", %{pid: pid} do
      send(pid, :some_random_message)
      send(pid, {:unexpected, "data"})

      # GenServer should still be alive
      assert Process.alive?(pid)
    end
  end

  # -- schedule_scan/1 --

  describe "schedule_scan" do
    test "schedules periodic scan message", %{pid: pid} do
      GenServer.cast(pid, {:schedule_scan, 50})

      # Wait for the periodic scan to fire
      Process.sleep(100)

      # Server should still be alive (scan ran without error)
      assert Process.alive?(pid)
    end
  end

  # -- helpers --

  defp build_confusion_points(count) do
    for i <- 1..count do
      %{
        type: :stuck,
        section: "section-#{rem(i, 3) + 1}",
        timestamp: DateTime.utc_now(),
        user_id: "user-#{i}"
      }
    end
  end

  defp set_metrics(content_id, metrics) do
    :ets.insert(@ets_table, {content_id, metrics})
  end

  defp setup_problematic_content(content_id) do
    set_metrics(content_id, %ContentMetrics{
      content_id: content_id,
      view_count: 50,
      bounce_rate: 0.7,
      completion_rate: 0.3,
      engagement_score: 0.2,
      feedback_sentiment: 0.2,
      scroll_depth_avg: 0.3,
      confusion_points: build_confusion_points(6),
      success_indicators: [],
      updated_at: DateTime.utc_now()
    })
  end

  defp run_pipeline_direct(pid, content_id) do
    result = GenServer.call(pid, {:run_pipeline, content_id}, 5_000)
    overview = GenServer.call(pid, :get_health_overview, 5_000)
    {result, overview}
  end
end
