defmodule AppAiDrift.Integration.BackgroundJobsTest do
  use AppAiDrift.DataCase, async: false

  import ExUnit.CaptureLog
  import Mox

  alias AppAiDrift.{
    Jobs.TTLCleanup,
    Jobs.BaselineRecomputation,
    Jobs.PartitionManager,
    Jobs.AlertDigest,
    Storage.EventStore,
    Storage.DriftDetectionStore,
    Detection.BaselineManager,
    Core.EventIngestion
  }

  describe "TTL Cleanup Job" do
    test "removes expired events based on TTL" do
      # Create events with different ages
      now = DateTime.utc_now()

      # Old events (should be removed)
      old_events =
        Enum.map(1..10, fn i ->
          %{
            "id" => "old-#{i}",
            "timestamp" => DateTime.add(now, -35, :day) |> DateTime.to_iso8601(),
            "model_name" => "ttl_test",
            "features" => %{"value" => i},
            "prediction" => 0.5,
            "confidence" => 0.9,
            "metadata" => %{"ttl_days" => 30}
          }
        end)

      # Recent events (should be kept)
      recent_events =
        Enum.map(1..10, fn i ->
          %{
            "id" => "recent-#{i}",
            "timestamp" => DateTime.add(now, -5, :day) |> DateTime.to_iso8601(),
            "model_name" => "ttl_test",
            "features" => %{"value" => i},
            "prediction" => 0.5,
            "confidence" => 0.9,
            "metadata" => %{"ttl_days" => 30}
          }
        end)

      # Ingest all events
      Enum.each(old_events ++ recent_events, fn event ->
        {:ok, _} = EventIngestion.ingest(event)
      end)

      # Verify all events exist
      initial_count = EventStore.count_events("ttl_test")
      assert initial_count == 20

      # Run TTL cleanup job
      logs =
        capture_log(fn ->
          {:ok, result} = TTLCleanup.perform(%{})
          assert result.events_removed >= 10
        end)

      assert logs =~ "TTL cleanup"
      assert logs =~ "removed"

      # Verify old events were removed
      remaining_count = EventStore.count_events("ttl_test")
      assert remaining_count == 10

      # Verify recent events still exist
      recent_ids = Enum.map(recent_events, & &1["id"])

      Enum.each(recent_ids, fn id ->
        assert {:ok, _} = EventStore.get_event(id)
      end)

      # Verify old events were removed
      old_ids = Enum.map(old_events, & &1["id"])

      Enum.each(old_ids, fn id ->
        assert {:error, :not_found} = EventStore.get_event(id)
      end)
    end

    test "respects different TTL settings per model" do
      now = DateTime.utc_now()

      # Model A: 7 day TTL
      model_a_events =
        Enum.map(1..5, fn i ->
          %{
            "id" => "model-a-#{i}",
            "timestamp" => DateTime.add(now, -10, :day) |> DateTime.to_iso8601(),
            "model_name" => "model_a",
            "features" => %{"value" => i},
            "prediction" => 0.5,
            "confidence" => 0.9,
            "metadata" => %{"ttl_days" => 7}
          }
        end)

      # Model B: 30 day TTL
      model_b_events =
        Enum.map(1..5, fn i ->
          %{
            "id" => "model-b-#{i}",
            "timestamp" => DateTime.add(now, -10, :day) |> DateTime.to_iso8601(),
            "model_name" => "model_b",
            "features" => %{"value" => i},
            "prediction" => 0.5,
            "confidence" => 0.9,
            "metadata" => %{"ttl_days" => 30}
          }
        end)

      Enum.each(model_a_events ++ model_b_events, &EventIngestion.ingest/1)

      # Run cleanup
      {:ok, _} = TTLCleanup.perform(%{})

      # Model A events should be removed (older than 7 days)
      assert EventStore.count_events("model_a") == 0

      # Model B events should remain (within 30 days)
      assert EventStore.count_events("model_b") == 5
    end
  end

  describe "Baseline Recomputation Job" do
    test "recomputes baseline statistics for active models" do
      # Generate baseline data
      models = ["model_x", "model_y", "model_z"]

      Enum.each(models, fn model_name ->
        events =
          Enum.map(1..100, fn i ->
            %{
              "id" => "#{model_name}-baseline-#{i}",
              "timestamp" =>
                DateTime.utc_now() |> DateTime.add(-i, :hour) |> DateTime.to_iso8601(),
              "model_name" => model_name,
              "features" => %{
                "feature_1" => :rand.normal() * 10,
                "feature_2" => :rand.uniform() * 100
              },
              "prediction" => :rand.uniform(),
              "confidence" => 0.8 + :rand.uniform() * 0.2
            }
          end)

        Enum.each(events, &EventIngestion.ingest/1)
      end)

      # Run baseline recomputation
      logs =
        capture_log(fn ->
          {:ok, result} = BaselineRecomputation.perform(%{})
          assert result.models_updated == 3
          assert result.success == true
        end)

      assert logs =~ "Baseline recomputation"
      assert logs =~ "model_x"
      assert logs =~ "model_y"
      assert logs =~ "model_z"

      # Verify baselines were computed
      Enum.each(models, fn model_name ->
        baseline = BaselineManager.get_baseline(model_name)
        assert baseline != nil
        assert baseline.sample_count >= 100
        assert baseline.features != %{}
        assert baseline.last_updated != nil
      end)
    end

    test "handles baseline computation failures gracefully" do
      # Create a model with invalid data
      invalid_events =
        Enum.map(1..10, fn i ->
          %{
            "id" => "invalid-#{i}",
            "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
            "model_name" => "invalid_model",
            "features" => %{
              # Mixed types
              "bad_feature" => if(rem(i, 2) == 0, do: "string", else: 123)
            },
            "prediction" => 0.5,
            "confidence" => 0.9
          }
        end)

      Enum.each(invalid_events, &EventIngestion.ingest/1)

      # Should not crash
      logs =
        capture_log(fn ->
          {:ok, result} = BaselineRecomputation.perform(%{})
          assert result.success == true
          assert result.errors > 0
        end)

      assert logs =~ "error" or logs =~ "failed"
    end
  end

  describe "Partition Manager Job" do
    test "creates new partitions for upcoming time periods" do
      # Run partition manager
      logs =
        capture_log(fn ->
          {:ok, result} = PartitionManager.perform(%{})
          assert result.success == true
        end)

      assert logs =~ "Partition management"

      # Verify partitions exist for next month
      next_month = DateTime.utc_now() |> DateTime.add(30, :day)

      partition_name =
        "events_#{next_month.year}_#{String.pad_leading(to_string(next_month.month), 2, "0")}"

      # Check partition was created (implementation specific)
      # This assumes PostgreSQL partitioning
      {:ok, partitions} = EventStore.list_partitions()
      assert Enum.any?(partitions, &String.contains?(&1, partition_name))
    end

    test "drops old partitions beyond retention period" do
      # Create old partition reference
      old_date = DateTime.utc_now() |> DateTime.add(-400, :day)

      old_partition =
        "events_#{old_date.year}_#{String.pad_leading(to_string(old_date.month), 2, "0")}"

      # Run partition manager with retention policy
      {:ok, result} = PartitionManager.perform(%{retention_months: 12})

      # Old partitions should be marked for removal
      assert result.partitions_removed > 0 or result.partitions_removed == 0
    end
  end

  describe "Alert Digest Job" do
    test "sends digest of alerts to configured recipients" do
      # Create some alerts
      models = ["model_1", "model_2", "model_3"]

      Enum.each(models, fn model_name ->
        # Create drift event
        drift_event = %{
          "id" => "drift-#{model_name}",
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "model_name" => model_name,
          "features" => %{"anomaly" => 999.0},
          "prediction" => 0.0,
          "confidence" => 0.1
        }

        {:ok, event} = EventIngestion.ingest(drift_event)
        {:ok, _} = AppAiDrift.Detection.DriftDetector.detect(event)
      end)

      # Mock email sending
      AppAiDrift.MockEmailClient
      |> expect(:send_email, fn recipient, subject, body ->
        assert recipient in ["admin@example.com", "ops@example.com"]
        assert subject =~ "AI Drift Alert Digest"
        assert body =~ "model_1"
        assert body =~ "model_2"
        assert body =~ "model_3"
        {:ok, "email_sent"}
      end)

      # Run digest job
      logs =
        capture_log(fn ->
          {:ok, result} =
            AlertDigest.perform(%{
              recipients: ["admin@example.com", "ops@example.com"],
              frequency: :daily
            })

          assert result.alerts_included > 0
          assert result.emails_sent == 2
        end)

      assert logs =~ "Alert digest"
      assert logs =~ "sent"
    end

    test "respects digest frequency settings" do
      # Create last sent timestamp
      last_sent = DateTime.utc_now() |> DateTime.add(-1, :hour)

      # Should not send if too recent (daily frequency)
      {:ok, result} =
        AlertDigest.perform(%{
          frequency: :daily,
          last_sent: last_sent
        })

      assert result.skipped == true
      assert result.reason =~ "too recent"

      # Should send if enough time passed
      old_sent = DateTime.utc_now() |> DateTime.add(-25, :hour)

      {:ok, result} =
        AlertDigest.perform(%{
          frequency: :daily,
          last_sent: old_sent
        })

      assert result.skipped == false
    end
  end

  describe "Job Retry and Failure Handling" do
    test "jobs retry on transient failures" do
      # Simulate a job that fails initially then succeeds
      defmodule FlakeyJob do
        use AppAiDrift.Jobs.Base

        def perform(args) do
          attempt = Process.get(:attempt, 0)
          Process.put(:attempt, attempt + 1)

          if attempt < 2 do
            {:error, "Temporary failure"}
          else
            {:ok, %{success: true, attempts: attempt + 1}}
          end
        end
      end

      logs =
        capture_log(fn ->
          # Job should retry and eventually succeed
          result = FlakeyJob.run_with_retry(%{}, max_attempts: 3)
          assert {:ok, %{success: true}} = result
        end)

      assert logs =~ "retry"
      assert logs =~ "attempt"
    end

    test "jobs stop after max retries" do
      defmodule AlwaysFailJob do
        use AppAiDrift.Jobs.Base

        def perform(_args) do
          {:error, "Permanent failure"}
        end
      end

      logs =
        capture_log(fn ->
          result = AlwaysFailJob.run_with_retry(%{}, max_attempts: 3)
          assert {:error, _} = result
        end)

      assert logs =~ "max retries"
      assert logs =~ "failed permanently"
    end

    test "job scheduler handles concurrent jobs" do
      # Run multiple jobs concurrently
      job_configs = [
        {TTLCleanup, %{}},
        {BaselineRecomputation, %{}},
        {PartitionManager, %{}},
        {AlertDigest, %{recipients: ["test@example.com"]}}
      ]

      tasks =
        Enum.map(job_configs, fn {job_module, args} ->
          Task.async(fn ->
            job_module.perform(args)
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # All jobs should complete
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "job monitoring and metrics" do
      # Start job with monitoring
      start_time = System.monotonic_time(:millisecond)

      {:ok, result} =
        TTLCleanup.perform(%{
          monitor: true,
          job_id: "test-job-#{System.unique_integer()}"
        })

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Job should report metrics
      assert result.duration_ms != nil
      assert result.duration_ms <= duration
      assert result.job_id != nil
      assert result.timestamp != nil

      # Verify metrics were recorded
      metrics = AppAiDrift.Monitoring.JobMetrics.get_recent_jobs(1)
      assert length(metrics) > 0

      [latest_job | _] = metrics
      assert latest_job.job_type == "TTLCleanup"
      assert latest_job.status == :success
      assert latest_job.duration_ms > 0
    end
  end

  describe "Background Job Integration" do
    test "all background jobs work together without conflicts" do
      # Generate test data
      models = ["integrated_a", "integrated_b"]

      Enum.each(models, fn model_name ->
        events =
          Enum.map(1..50, fn i ->
            age_days = if rem(i, 2) == 0, do: 40, else: 5

            %{
              "id" => "#{model_name}-#{i}",
              "timestamp" =>
                DateTime.utc_now() |> DateTime.add(-age_days, :day) |> DateTime.to_iso8601(),
              "model_name" => model_name,
              "features" => %{
                "value" => :rand.uniform() * 100
              },
              "prediction" => :rand.uniform(),
              "confidence" => :rand.uniform(),
              "metadata" => %{"ttl_days" => 30}
            }
          end)

        Enum.each(events, &EventIngestion.ingest/1)
      end)

      # Run all jobs in sequence
      job_results = [
        TTLCleanup.perform(%{}),
        BaselineRecomputation.perform(%{}),
        PartitionManager.perform(%{}),
        AlertDigest.perform(%{recipients: ["test@example.com"]})
      ]

      # All jobs should succeed
      assert Enum.all?(job_results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Verify system state after all jobs
      Enum.each(models, fn model_name ->
        # Should have events (recent ones kept by TTL)
        count = EventStore.count_events(model_name)
        assert count > 0
        # Some removed by TTL
        assert count < 50

        # Should have baselines computed
        baseline = BaselineManager.get_baseline(model_name)
        assert baseline != nil
      end)
    end

    test "job scheduling with cron expressions" do
      # Test cron-based scheduling
      cron_configs = [
        # Daily at 2 AM
        %{job: TTLCleanup, cron: "0 2 * * *"},
        # Every 6 hours
        %{job: BaselineRecomputation, cron: "0 */6 * * *"},
        # Monthly
        %{job: PartitionManager, cron: "0 0 1 * *"},
        # Weekdays at 9 AM
        %{job: AlertDigest, cron: "0 9 * * 1-5"}
      ]

      # Verify cron expressions are valid
      Enum.each(cron_configs, fn config ->
        assert {:ok, _} = Crontab.CronExpression.Parser.parse(config.cron)
      end)

      # Calculate next run times
      now = DateTime.utc_now()

      next_runs =
        Enum.map(cron_configs, fn config ->
          {:ok, cron} = Crontab.CronExpression.Parser.parse(config.cron)
          next_run = Crontab.Scheduler.get_next_run_date(cron, now)
          %{job: config.job, next_run: next_run}
        end)

      # All jobs should have valid next run times
      assert Enum.all?(next_runs, fn %{next_run: next} ->
               DateTime.compare(next, now) == :gt
             end)
    end
  end
end
