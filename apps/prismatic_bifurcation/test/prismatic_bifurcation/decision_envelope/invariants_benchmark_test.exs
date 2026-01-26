defmodule PrismaticBifurcation.DecisionEnvelope.InvariantsBenchmarkTest do
  @moduledoc """
  Benchmark tests for DecisionEnvelope Invariants validation performance.

  Validates that invariant checking meets real-time performance requirements:
  - Single invariant check: < 1μs
  - Full L2 validation: < 10μs
  - Full L4 validation: < 20μs
  - Batch validation (100 envelopes): < 2ms
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.Invariants

  @moduletag :benchmark
  @moduletag timeout: :infinity

  # Helper to create valid envelope
  defp valid_envelope do
    DecisionEnvelope.new(
      decision_type: :bifurcation_detected,
      confidence: 0.85,
      uncertainty: 0.10,
      source: "Test.Module",
      payload: %{type: :hopf}
    )
  end

  # Helper to run benchmark with statistical analysis
  defp benchmark(name, iterations \\ 10_000, fun) do
    # Warmup
    for _ <- 1..100, do: fun.()

    # Measure
    times =
      for _ <- 1..iterations do
        {time_us, _result} = :timer.tc(fun)
        time_us
      end

    # Statistical analysis
    sorted = Enum.sort(times)
    count = length(sorted)
    min = List.first(sorted)
    max = List.last(sorted)
    median = Enum.at(sorted, div(count, 2))
    p95 = Enum.at(sorted, div(count * 95, 100))
    p99 = Enum.at(sorted, div(count * 99, 100))
    mean = div(Enum.sum(sorted), count)

    %{
      name: name,
      iterations: iterations,
      min_us: min,
      max_us: max,
      median_us: median,
      mean_us: mean,
      p95_us: p95,
      p99_us: p99
    }
  end

  describe "Individual Invariant Performance" do
    test "I1: Confidence Bounds performance" do
      envelope = valid_envelope()
      stats = benchmark("I1: Confidence Bounds", 10_000, fn -> Invariants.check_invariant(:i1, envelope) end)

      assert stats.median_us < 1.0, "I1 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "I1 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("\n#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I2: Uncertainty Bounds performance" do
      envelope = valid_envelope()
      stats = benchmark("I2: Uncertainty Bounds", 10_000, fn -> Invariants.check_invariant(:i2, envelope) end)

      assert stats.median_us < 1.0, "I2 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "I2 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I3: Epistemic Cap performance" do
      envelope = valid_envelope()
      stats = benchmark("I3: Epistemic Cap", 10_000, fn -> Invariants.check_invariant(:i3, envelope) end)

      assert stats.median_us < 2.0, "I3 median (#{stats.median_us}μs) exceeds 2μs"
      assert stats.p99_us < 10.0, "I3 p99 (#{stats.p99_us}μs) exceeds 10μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I4: Temporal Ordering performance" do
      envelope = valid_envelope()
      stats = benchmark("I4: Temporal Ordering", 10_000, fn -> Invariants.check_invariant(:i4, envelope) end)

      assert stats.median_us < 3.0, "I4 median (#{stats.median_us}μs) exceeds 3μs"
      assert stats.p99_us < 15.0, "I4 p99 (#{stats.p99_us}μs) exceeds 15μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I5: Source Provenance performance" do
      envelope = valid_envelope()
      stats = benchmark("I5: Source Provenance", 10_000, fn -> Invariants.check_invariant(:i5, envelope) end)

      assert stats.median_us < 2.0, "I5 median (#{stats.median_us}μs) exceeds 2μs"
      assert stats.p99_us < 10.0, "I5 p99 (#{stats.p99_us}μs) exceeds 10μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I6: Decision Type Valid performance" do
      envelope = valid_envelope()
      stats = benchmark("I6: Decision Type Valid", 10_000, fn -> Invariants.check_invariant(:i6, envelope) end)

      assert stats.median_us < 1.0, "I6 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "I6 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I7: Payload Presence performance" do
      envelope = valid_envelope()
      stats = benchmark("I7: Payload Presence", 10_000, fn -> Invariants.check_invariant(:i7, envelope) end)

      assert stats.median_us < 2.0, "I7 median (#{stats.median_us}μs) exceeds 2μs"
      assert stats.p99_us < 10.0, "I7 p99 (#{stats.p99_us}μs) exceeds 10μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I8: Lineage Chain performance" do
      envelope = valid_envelope()
      stats = benchmark("I8: Lineage Chain", 10_000, fn -> Invariants.check_invariant(:i8, envelope) end)

      assert stats.median_us < 3.0, "I8 median (#{stats.median_us}μs) exceeds 3μs"
      assert stats.p99_us < 15.0, "I8 p99 (#{stats.p99_us}μs) exceeds 15μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I9: Semantic Consistency performance" do
      envelope = valid_envelope()
      stats = benchmark("I9: Semantic Consistency", 10_000, fn -> Invariants.check_invariant(:i9, envelope) end)

      assert stats.median_us < 3.0, "I9 median (#{stats.median_us}μs) exceeds 3μs"
      assert stats.p99_us < 15.0, "I9 p99 (#{stats.p99_us}μs) exceeds 15μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I10: Evidence Support performance" do
      envelope = valid_envelope()
      stats = benchmark("I10: Evidence Support", 10_000, fn -> Invariants.check_invariant(:i10, envelope) end)

      assert stats.median_us < 2.0, "I10 median (#{stats.median_us}μs) exceeds 2μs"
      assert stats.p99_us < 10.0, "I10 p99 (#{stats.p99_us}μs) exceeds 10μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I11: Uncertainty Sourced performance" do
      envelope = valid_envelope()
      stats = benchmark("I11: Uncertainty Sourced", 10_000, fn -> Invariants.check_invariant(:i11, envelope) end)

      assert stats.median_us < 2.0, "I11 median (#{stats.median_us}μs) exceeds 2μs"
      assert stats.p99_us < 10.0, "I11 p99 (#{stats.p99_us}μs) exceeds 10μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I12: Version Monotonicity performance" do
      envelope = valid_envelope()
      stats = benchmark("I12: Version Monotonicity", 10_000, fn -> Invariants.check_invariant(:i12, envelope) end)

      assert stats.median_us < 1.0, "I12 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "I12 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I13: Signature Valid performance" do
      envelope = valid_envelope()
      stats = benchmark("I13: Signature Valid", 10_000, fn -> Invariants.check_invariant(:i13, envelope) end)

      assert stats.median_us < 2.0, "I13 median (#{stats.median_us}μs) exceeds 2μs"
      assert stats.p99_us < 10.0, "I13 p99 (#{stats.p99_us}μs) exceeds 10μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "I14: Immutability Post-Seal performance" do
      envelope = valid_envelope()
      stats = benchmark("I14: Immutability Post-Seal", 10_000, fn -> Invariants.check_invariant(:i14, envelope) end)

      assert stats.median_us < 1.0, "I14 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "I14 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end
  end

  describe "Validation Level Performance" do
    test "L1: Basic validation performance" do
      envelope = valid_envelope()

      stats =
        benchmark("L1 Validation (5 invariants)", 10_000, fn ->
          Invariants.check_all(envelope, level: :l1)
        end)

      assert stats.median_us < 5.0, "L1 median (#{stats.median_us}μs) exceeds 5μs"
      assert stats.p99_us < 20.0, "L1 p99 (#{stats.p99_us}μs) exceeds 20μs"

      IO.puts("\n#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "L2: Structural validation performance" do
      envelope = valid_envelope()

      stats =
        benchmark("L2 Validation (9 invariants)", 10_000, fn ->
          Invariants.check_all(envelope, level: :l2)
        end)

      assert stats.median_us < 10.0, "L2 median (#{stats.median_us}μs) exceeds 10μs"
      assert stats.p99_us < 40.0, "L2 p99 (#{stats.p99_us}μs) exceeds 40μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "L3: Semantic validation performance" do
      envelope = valid_envelope()

      stats =
        benchmark("L3 Validation (12 invariants)", 10_000, fn ->
          Invariants.check_all(envelope, level: :l3)
        end)

      assert stats.median_us < 15.0, "L3 median (#{stats.median_us}μs) exceeds 15μs"
      assert stats.p99_us < 60.0, "L3 p99 (#{stats.p99_us}μs) exceeds 60μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "L4: Full validation performance" do
      envelope = valid_envelope()

      stats =
        benchmark("L4 Validation (14 invariants)", 10_000, fn ->
          Invariants.check_all(envelope, level: :l4)
        end)

      assert stats.median_us < 20.0, "L4 median (#{stats.median_us}μs) exceeds 20μs"
      assert stats.p99_us < 80.0, "L4 p99 (#{stats.p99_us}μs) exceeds 80μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end
  end

  describe "Batch Validation Performance" do
    test "batch L2 validation (100 envelopes)" do
      envelopes = for _ <- 1..100, do: valid_envelope()

      stats =
        benchmark("Batch L2 (100 envelopes)", 100, fn ->
          Enum.each(envelopes, fn env -> Invariants.check_all(env, level: :l2) end)
        end)

      assert stats.median_us < 2000.0, "Batch L2 median (#{stats.median_us}μs) exceeds 2ms"
      assert stats.p99_us < 5000.0, "Batch L2 p99 (#{stats.p99_us}μs) exceeds 5ms"

      IO.puts("\n#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "batch L4 validation (100 envelopes)" do
      envelopes = for _ <- 1..100, do: valid_envelope()

      stats =
        benchmark("Batch L4 (100 envelopes)", 100, fn ->
          Enum.each(envelopes, fn env -> Invariants.check_all(env, level: :l4) end)
        end)

      assert stats.median_us < 3000.0, "Batch L4 median (#{stats.median_us}μs) exceeds 3ms"
      assert stats.p99_us < 7000.0, "Batch L4 p99 (#{stats.p99_us}μs) exceeds 7ms"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end
  end

  describe "Violation Detection Performance" do
    test "performance with violations present" do
      invalid = %{valid_envelope() | confidence: 1.5, uncertainty: -0.1, source: ""}

      stats =
        benchmark("L2 with violations", 10_000, fn ->
          Invariants.check_all(invalid, level: :l2)
        end)

      # Should not be significantly slower than valid case
      assert stats.median_us < 15.0,
             "L2 with violations median (#{stats.median_us}μs) exceeds 15μs"

      assert stats.p99_us < 60.0, "L2 with violations p99 (#{stats.p99_us}μs) exceeds 60μs"

      IO.puts("\n#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end
  end

  describe "Metadata Operations Performance" do
    test "definition lookup performance" do
      stats =
        benchmark("definition/1 lookup", 10_000, fn ->
          Invariants.definition(:i7)
        end)

      assert stats.median_us < 1.0, "definition/1 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "definition/1 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("\n#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "invariants_for_level performance" do
      stats =
        benchmark("invariants_for_level/1", 10_000, fn ->
          Invariants.invariants_for_level(:l4)
        end)

      assert stats.median_us < 1.0,
             "invariants_for_level/1 median (#{stats.median_us}μs) exceeds 1μs"

      assert stats.p99_us < 5.0, "invariants_for_level/1 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end

    test "all_ids performance" do
      stats =
        benchmark("all_ids/0", 10_000, fn ->
          Invariants.all_ids()
        end)

      assert stats.median_us < 1.0, "all_ids/0 median (#{stats.median_us}μs) exceeds 1μs"
      assert stats.p99_us < 5.0, "all_ids/0 p99 (#{stats.p99_us}μs) exceeds 5μs"

      IO.puts("#{stats.name} - median: #{stats.median_us}μs, p95: #{stats.p95_us}μs, p99: #{stats.p99_us}μs")
    end
  end
end
