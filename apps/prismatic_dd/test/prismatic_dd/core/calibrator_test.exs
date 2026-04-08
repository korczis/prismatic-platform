defmodule PrismaticDd.Core.CalibratorTest do
  @moduledoc false

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.Core.Calibrator

  describe "bucket/1" do
    test "returns correct bucket for middle values" do
      assert Calibrator.bucket(0.75) == "0.7-0.8"
      assert Calibrator.bucket(0.5) == "0.5-0.6"
      assert Calibrator.bucket(0.15) == "0.1-0.2"
    end

    test "handles edge cases" do
      assert Calibrator.bucket(0.0) == "0.0-0.1"
      assert Calibrator.bucket(1.0) == "0.9-1.0"
    end

    test "handles boundary values" do
      assert Calibrator.bucket(0.1) == "0.1-0.2"
      assert Calibrator.bucket(0.9) == "0.9-1.0"
    end
  end

  describe "compute_event/3" do
    test "computes correct calibration delta" do
      event = Calibrator.compute_event(0.8, 0.6, "1.0.0")

      assert event.predicted_confidence == 0.8
      assert event.observed_success == 0.6
      assert_in_delta event.calibration_delta, -0.2, 0.001
      assert_in_delta event.absolute_error, 0.2, 0.001
      assert event.bucket == "0.8-0.9"
      assert event.model_version == "1.0.0"
    end

    test "positive delta when outcome exceeds prediction" do
      event = Calibrator.compute_event(0.5, 0.8, "1.0.0")

      assert event.calibration_delta > 0
    end

    test "negative delta when outcome falls short" do
      event = Calibrator.compute_event(0.9, 0.3, "1.0.0")

      assert event.calibration_delta < 0
    end

    test "zero delta for perfect calibration" do
      event = Calibrator.compute_event(0.7, 0.7, "1.0.0")

      assert_in_delta event.calibration_delta, 0.0, 0.001
      assert_in_delta event.absolute_error, 0.0, 0.001
    end
  end

  describe "adjustment/2" do
    test "returns 0.0 with no events" do
      assert Calibrator.adjustment(0.5, []) == 0.0
    end

    test "returns mean delta for matching bucket" do
      events = [
        %{bucket: "0.7-0.8", calibration_delta: -0.1},
        %{bucket: "0.7-0.8", calibration_delta: -0.05},
        %{bucket: "0.3-0.4", calibration_delta: 0.2}
      ]

      adj = Calibrator.adjustment(0.75, events)

      assert_in_delta adj, -0.075, 0.001
    end

    test "ignores events from different buckets" do
      events = [
        %{bucket: "0.2-0.3", calibration_delta: 0.5}
      ]

      assert Calibrator.adjustment(0.75, events) == 0.0
    end

    test "adjustment is bounded to [-0.15, +0.15]" do
      events = [
        %{bucket: "0.5-0.6", calibration_delta: 0.5},
        %{bucket: "0.5-0.6", calibration_delta: 0.4}
      ]

      adj = Calibrator.adjustment(0.55, events)

      assert adj <= 0.15
    end

    test "negative adjustment is bounded" do
      events = [
        %{bucket: "0.5-0.6", calibration_delta: -0.5},
        %{bucket: "0.5-0.6", calibration_delta: -0.4}
      ]

      adj = Calibrator.adjustment(0.55, events)

      assert adj >= -0.15
    end
  end

  describe "summary/1" do
    test "returns empty summary for no events" do
      summary = Calibrator.summary([])

      assert summary.total_events == 0
      assert summary.mean_absolute_error == 0.0
      assert summary.mean_delta == 0.0
      assert summary.buckets == %{}
    end

    test "computes correct summary statistics" do
      events = [
        %{bucket: "0.7-0.8", calibration_delta: -0.1, absolute_error: 0.1},
        %{bucket: "0.7-0.8", calibration_delta: -0.05, absolute_error: 0.05},
        %{bucket: "0.5-0.6", calibration_delta: 0.2, absolute_error: 0.2}
      ]

      summary = Calibrator.summary(events)

      assert summary.total_events == 3
      assert_in_delta summary.mean_absolute_error, (0.1 + 0.05 + 0.2) / 3, 0.001
      assert map_size(summary.buckets) == 2
      assert summary.buckets["0.7-0.8"].count == 2
      assert summary.buckets["0.5-0.6"].count == 1
    end
  end

  # Property tests
  describe "calibration invariants" do
    property "bucket always returns valid format" do
      check all(score <- float(min: 0.0, max: 1.0)) do
        bucket = Calibrator.bucket(score)
        assert String.match?(bucket, ~r/^\d\.\d-\d\.\d$/)
      end
    end

    property "absolute_error is always non-negative" do
      check all(
              predicted <- float(min: 0.0, max: 1.0),
              observed <- float(min: 0.0, max: 1.0)
            ) do
        event = Calibrator.compute_event(predicted, observed, "1.0.0")
        assert event.absolute_error >= 0.0
      end
    end

    property "calibration_delta = observed - predicted" do
      check all(
              predicted <- float(min: 0.0, max: 1.0),
              observed <- float(min: 0.0, max: 1.0)
            ) do
        event = Calibrator.compute_event(predicted, observed, "1.0.0")
        assert_in_delta event.calibration_delta, observed - predicted, 0.001
      end
    end
  end
end
