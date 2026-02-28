defmodule SparklineWeb.SparklineAnalyzeController.BuildVisionMetadataTest do
  @moduledoc """
  Unit tests for build_vision_metadata/2 function to ensure it properly handles
  Vision.AnalysisResult structs without crashing.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.Input
  alias Sparkline.Vision.AnalysisResult

  # We need to call the private function, so we'll use the controller module
  alias SparklineWeb.SparklineAnalyzeController

  describe "build_vision_metadata/2" do
    test "handles text input type - returns skipped status" do
      input = %Input{
        input_type: :text,
        input_metadata: %{}
      }

      # Call the private function using Module.apply/3
      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "skipped",
               provider: nil,
               duration_ms: nil,
               confidence: nil
             }
    end

    test "handles image input with no vision results" do
      input = %Input{
        input_type: :image,
        input_metadata: %{}
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "skipped",
               provider: nil,
               duration_ms: nil,
               confidence: nil
             }
    end

    test "handles image input with Vision.AnalysisResult struct" do
      # Create a real Vision.AnalysisResult struct
      vision_result = %AnalysisResult{
        confidence: %{
          base: 0.75,
          final: 0.82,
          adjustments: [],
          provenance: "vision_analysis",
          transparency_report: "High confidence"
        },
        perception: %{
          text_regions: [],
          scene_description: "A beautiful sunset",
          ocr_confidence: 0.9,
          vision_confidence: 0.85,
          visual_elements: %{},
          extracted_content: %{}
        },
        timestamp: DateTime.utc_now(),
        request_id: "test-123"
      }

      input = %Input{
        input_type: :image,
        input_metadata: %{
          "vision_results" => vision_result,
          "vision_status" => "success",
          "vision_duration_ms" => 1234
        }
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "success",
               provider: "openai",
               duration_ms: 1234,
               confidence: 0.82
             }
    end

    test "handles image input with plain map vision results" do
      # Test backwards compatibility with plain maps
      vision_result = %{
        confidence: %{
          final: 0.77
        }
      }

      input = %Input{
        input_type: :image,
        input_metadata: %{
          "vision_results" => vision_result,
          "vision_status" => "success",
          "vision_duration_ms" => 987
        }
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "success",
               provider: "openai",
               duration_ms: 987,
               confidence: 0.77
             }
    end

    test "handles vision failure with error message" do
      input = %Input{
        input_type: :image,
        input_metadata: %{
          "vision_status" => "failed",
          "vision_error" => "Rate limit exceeded",
          "vision_duration_ms" => 100
        }
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "failed",
               provider: nil,
               duration_ms: 100,
               confidence: nil,
               warning_code: "vision_failed"
             }
    end

    test "handles vision failure without error message" do
      input = %Input{
        input_type: :image,
        input_metadata: %{
          "vision_status" => "failed",
          "vision_duration_ms" => 50
        }
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "failed",
               provider: nil,
               duration_ms: 50,
               confidence: nil
             }
    end

    test "handles malformed confidence values gracefully" do
      vision_result = %{
        confidence: "not a map"
      }

      input = %Input{
        input_type: :image,
        input_metadata: %{
          "vision_results" => vision_result,
          "vision_status" => "success",
          "vision_duration_ms" => 500
        }
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "success",
               provider: "openai",
               duration_ms: 500,
               confidence: nil
             }
    end

    test "handles Vision.AnalysisResult with nil confidence" do
      vision_result = %AnalysisResult{
        confidence: nil,
        timestamp: DateTime.utc_now(),
        request_id: "test-456"
      }

      input = %Input{
        input_type: :image,
        input_metadata: %{
          "vision_results" => vision_result,
          "vision_status" => "success",
          "vision_duration_ms" => 2000
        }
      }

      result = apply_private(:build_vision_metadata, [input, nil])

      assert result == %{
               status: "success",
               provider: "openai",
               duration_ms: 2000,
               confidence: nil
             }
    end
  end

  # Helper function to call private functions for testing
  defp apply_private(function_name, args) do
    # Since the function is private, we need to use apply/3 with the compiled module
    # This is a common pattern for testing private functions in Elixir
    {:module, module} = Code.ensure_compiled(SparklineWeb.SparklineAnalyzeController)

    # Get all functions including private ones
    functions = module.__info__(:functions)

    # Check if our private function exists
    if {function_name, length(args)} in functions do
      apply(SparklineWeb.SparklineAnalyzeController, function_name, args)
    else
      # If we can't access it directly, we'll need to use a different approach
      # For now, we'll create a minimal test module that includes the controller
      defmodule TestHelper do
        # Import the controller module to get access to its private functions
        # This won't work directly, so we'll need to test through the public API
        def call_build_vision_metadata(input, analysis_result) do
          # We can't directly call private functions from outside the module
          # Instead, we'll need to test this through the public API
          # or refactor the function to be public/testable
          send(self(), {:cannot_test_private_function, function_name})
          nil
        end
      end

      # For this test, we'll use the fact that the function is called from format_response
      # which is also private but is called from the public analyze function
      # Instead, let's make the function public for testing
      raise "Cannot test private function directly. Consider making it public or testing through the public API."
    end
  end
end
