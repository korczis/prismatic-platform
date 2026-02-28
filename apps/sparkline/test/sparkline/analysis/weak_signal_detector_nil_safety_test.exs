defmodule Sparkline.Analysis.WeakSignalDetectorNilSafetyTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.WeakSignalDetector

  describe "nil content handling" do
    test "detect handles nil content without crashing" do
      # This used to crash with ArgumentError: 1st argument: not a list
      result = WeakSignalDetector.detect(nil, %{})

      assert is_list(result)
      assert Enum.all?(result, &is_map/1)
    end

    test "detect handles empty string content" do
      result = WeakSignalDetector.detect("", %{})

      assert is_list(result)
      assert Enum.all?(result, &is_map/1)
    end

    test "detect handles non-string content by converting to string" do
      result = WeakSignalDetector.detect(123, %{})

      assert is_list(result)
      assert Enum.all?(result, &is_map/1)
    end

    test "detect handles nil features map" do
      result = WeakSignalDetector.detect("test content", nil)

      assert is_list(result)
      assert Enum.all?(result, &is_map/1)
    end

    test "detect handles both nil content and nil features" do
      result = WeakSignalDetector.detect(nil, nil)

      assert is_list(result)
      assert Enum.all?(result, &is_map/1)
    end
  end

  describe "content with actual signals" do
    test "detects signals from valid content" do
      content = "Breaking news: This is happening now! Urgent update on the situation."
      features = %{hashtags: ["#breaking", "#news"]}

      result = WeakSignalDetector.detect(content, features)

      assert is_list(result)
      assert length(result) > 0

      # Should detect timing signals
      timing_signal = Enum.find(result, fn s -> s.type == :timing end)
      assert timing_signal
      assert timing_signal.impact == :positive
      assert timing_signal.confidence > 0
    end
  end
end
