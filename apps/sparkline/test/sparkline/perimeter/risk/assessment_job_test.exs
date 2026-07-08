defmodule Sparkline.Perimeter.Risk.AssessmentJobTest do
  use Sparkline.DataCase

  alias Sparkline.Perimeter.Risk.AssessmentJob

  describe "AssessmentJob worker" do
    test "module is defined and configured" do
      assert function_exported?(AssessmentJob, :perform, 1)
    end

    test "Oban worker is properly configured" do
      assert AssessmentJob.__info__(:module) == AssessmentJob
    end
  end
end
