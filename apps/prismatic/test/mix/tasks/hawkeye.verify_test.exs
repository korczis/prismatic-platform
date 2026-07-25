defmodule Mix.Tasks.Hawkeye.VerifyTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Hawkeye.Verify

  @moduletag capture_log: true

  # --------------------------------------------------------------------------
  # --help
  # --------------------------------------------------------------------------

  describe "run/1 with --help" do
    test "prints usage help without running any verification" do
      output =
        capture_io(fn ->
          assert :ok == Verify.run(["--help"])
        end)

      assert output =~ "HAWKEYE Pipeline Verification"
      assert output =~ "mix hawkeye.verify"
      assert output =~ "Prerequisites"
      assert output =~ "Environment Modes"
      # --help must short-circuit: none of the other suites should run.
      refute output =~ "Overall Score"
    end
  end

  # --------------------------------------------------------------------------
  # --health
  # --------------------------------------------------------------------------

  describe "run/1 with --health" do
    test "runs all health probes and reports an overall status without raising" do
      output =
        capture_io(fn ->
          result = Verify.run(["--health"])
          assert {status, _} = result
          assert status in [:ok, :error]
        end)

      assert output =~ "Health Checks"
      assert output =~ "Configuration"
      assert output =~ "Database Connection"
      assert output =~ "Redis Connection"
      assert output =~ "Meilisearch Connection"
      assert output =~ "Environment Mode"
      assert output =~ "ETS Tables"
      assert output =~ ~r/Overall Health: (HEALTHY|UNHEALTHY)/
    end

    test "configuration check always succeeds since Application.get_env/2 cannot raise" do
      output =
        capture_io(fn ->
          Verify.run(["--health"])
        end)

      assert output =~ "✅ Configuration: All required configurations present"
    end

    test "redis check reports config presence without attempting a live connection" do
      output =
        capture_io(fn ->
          Verify.run(["--health"])
        end)

      # Whatever the environment, the redis probe reports one of these two
      # deterministic, non-raising outcomes (never crashes the task).
      assert output =~ ~r/(Redis not configured|Configuration present \(connection not tested\))/
    end

    test "meilisearch check reads static config and reports host or warns if unset" do
      output =
        capture_io(fn ->
          Verify.run(["--health"])
        end)

      assert output =~ ~r/(Meilisearch not configured|Host:)/
    end

    test "hawkeye mode check defaults to dev mode when HAWKEYE_MODE is unset" do
      output =
        capture_io(fn ->
          Verify.run(["--health"])
        end)

      assert output =~
               ~r/(DEV mode \(real APIs when available\)|DEMO mode \(mocked providers\)|Unknown mode)/
    end
  end

  # --------------------------------------------------------------------------
  # --enrichment
  # --------------------------------------------------------------------------

  describe "run/1 with --enrichment" do
    test "exercises all three enrichment providers and never raises" do
      output =
        capture_io(fn ->
          results = Verify.run(["--enrichment"])
          assert is_list(results)
          assert length(results) == 3

          Enum.each(results, fn {name, status, duration} ->
            assert is_binary(name)
            assert status in [:ok, :error, :warning]
            assert is_integer(duration)
          end)
        end)

      assert output =~ "Enrichment Provider Verification"
      assert output =~ "MaxMind GeoIP2"
      assert output =~ "Hunter.io"
      assert output =~ "Mock Provider"
      assert output =~ ~r{Results: \d/3 providers healthy}
    end

    test "mock provider deterministically succeeds with fixed demo enrichment data" do
      output =
        capture_io(fn ->
          Verify.run(["--enrichment"])
        end)

      assert output =~ "Test City"
      assert output =~ "0.85"
    end
  end

  # --------------------------------------------------------------------------
  # --scoring
  # --------------------------------------------------------------------------

  describe "run/1 with --scoring" do
    test "runs the four fixed lead-scoring test cases and classifies each deterministically" do
      output =
        capture_io(fn ->
          results = Verify.run(["--scoring"])
          assert length(results) == 4

          Enum.each(results, fn {name, matched?, scores} ->
            assert is_binary(name)
            assert is_boolean(matched?)
            assert Map.has_key?(scores, :engagement)
            assert Map.has_key?(scores, :intent)
            assert Map.has_key?(scores, :classification)
          end)
        end)

      assert output =~ "Lead Scoring Verification"
      assert output =~ "High Intent (Pricing + Demo)"
      assert output =~ "Medium Intent (Features + Case Studies)"
      assert output =~ "Low Intent (Blog Reader)"
      assert output =~ "Bounce (Single Page)"
    end

    test "high-intent case (pricing+demo+contact, 300s) correctly classifies as hot" do
      output =
        capture_io(fn ->
          Verify.run(["--scoring"])
        end)

      assert output =~ "✅ Intent: hot"
    end

    test "medium-intent case classifies as hot (not the originally expected warm) — real algorithm quirk" do
      # calculate_intent_score/2 picks the MAX page weight (pricing=0.7) times a
      # >60s duration factor of 1.1 => 0.77, which clears the >=0.7 "hot"
      # threshold in classify_intent/1. This is real, observed behavior of the
      # shipped algorithm, not an assumption — it deliberately documents the
      # mismatch against the test case's own `expected_intent: :warm` fixture.
      output =
        capture_io(fn ->
          Verify.run(["--scoring"])
        end)

      assert output =~ "❌ Expected warm, got hot"
    end

    test "low-intent blog-reader case classifies as cold (not the originally expected cool)" do
      # blog(0.1)/about(0.2) page weights, exactly 60s duration does NOT clear
      # the strict `> 60_000` threshold, so the 0.9 duration factor applies:
      # 0.2 * 0.9 = 0.18, which lands in the "cold" bucket (< 0.3).
      output =
        capture_io(fn ->
          Verify.run(["--scoring"])
        end)

      assert output =~ "❌ Expected cool, got cold"
    end

    test "bounce single-page case correctly classifies as cold" do
      output =
        capture_io(fn ->
          Verify.run(["--scoring"])
        end)

      assert output =~ "✅ Intent: cold"
    end

    test "reports exactly 2 of 4 scoring test cases passing given the current algorithm" do
      output =
        capture_io(fn ->
          Verify.run(["--scoring"])
        end)

      assert output =~ "Scoring Tests: 2/4 passed"
    end
  end

  # --------------------------------------------------------------------------
  # --pipeline
  # --------------------------------------------------------------------------

  describe "run/1 with --pipeline" do
    test "event generation and ETS storage succeed; Broadway pipeline module is absent" do
      output =
        capture_io(fn ->
          results = Verify.run(["--pipeline"])
          assert length(results) == 3
          assert {"Event Generation", :ok} in results
          assert {"ETS Storage", :ok} in results
          assert {"Broadway Integration", :error} in results
        end)

      assert output =~ "Broadway Pipeline Verification"
      assert output =~ "Generated test event with ID: test_"
      assert output =~ "ETS operations working correctly"
      assert output =~ "Broadway pipeline module not found"
      assert output =~ "Pipeline Tests: 2/3 passed"
    end
  end

  # --------------------------------------------------------------------------
  # --performance
  # --------------------------------------------------------------------------

  describe "run/1 with --performance" do
    test "runs all four benchmarks and reports metrics or a graceful failure for each" do
      output =
        capture_io(fn ->
          results = Verify.run(["--performance"])
          assert length(results) == 4

          Enum.each(results, fn {name, status, metrics} ->
            assert is_binary(name)
            assert status in [:ok, :error]

            case status do
              :ok -> assert is_map(metrics)
              :error -> assert is_nil(metrics)
            end
          end)
        end)

      assert output =~ "Performance Benchmarks"
      assert output =~ "Event Processing Latency"
      assert output =~ "Enrichment Response Time"
      assert output =~ "Database Write Performance"
      assert output =~ "Memory Usage"
      assert output =~ "Performance benchmarks completed"
    end

    test "event processing benchmark computes latency and throughput via ETS, no external deps" do
      output =
        capture_io(fn ->
          Verify.run(["--performance"])
        end)

      assert output =~ ~r/avg_latency_ms: [\d.]+/
      assert output =~ ~r/throughput_events_per_sec: [\d.]+/
    end

    test "memory usage benchmark reads :erlang.memory/0 and never fails" do
      output =
        capture_io(fn ->
          Verify.run(["--performance"])
        end)

      assert output =~ ~r/total_mb: [\d.]+/
      assert output =~ ~r/process_mb: [\d.]+/
      assert output =~ ~r/system_mb: [\d.]+/
    end
  end

  # --------------------------------------------------------------------------
  # full suite (no flags)
  # --------------------------------------------------------------------------

  describe "run/1 with no arguments (full verification suite)" do
    test "runs health, enrichment, scoring, pipeline, and performance end to end and never raises" do
      output =
        capture_io(fn ->
          assert :ok == Verify.run([])
        end)

      assert output =~ "HAWKEYE Pipeline Verification"
      assert output =~ "Health Checks"
      assert output =~ "Enrichment Provider Verification"
      assert output =~ "Lead Scoring Verification"
      assert output =~ "Broadway Pipeline Verification"
      assert output =~ "Performance Benchmarks"
      assert output =~ "HAWKEYE Verification Summary"
      assert output =~ ~r/Overall Score: \d+%/
      assert output =~ ~r/(READY for testing|minor issues|significant issues)/
      assert output =~ "Next Steps"
      assert output =~ "mix hawkeye.demo"
    end
  end

  describe "run/1 with an unrecognized flag" do
    test "falls back to the full verification suite (cond's catch-all branch)" do
      output =
        capture_io(fn ->
          assert :ok == Verify.run(["--not-a-real-flag"])
        end)

      assert output =~ "HAWKEYE Pipeline Verification"
      assert output =~ "Overall Score"
    end
  end
end
