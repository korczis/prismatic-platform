defmodule Sparkline.Analysis.ValidityGateIntegrationImageBypassTest do
  @moduledoc """
  Tests for ValidityGateIntegration defensive bypass logic for image-with-empty-content scenarios.

  These tests ensure that when an image is present with empty/placeholder content,
  the validation bypass works correctly to prevent needs_more_context responses.
  """
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.{Input, ValidityGateIntegration}

  describe "validate_content/1 - image bypass logic" do
    test "image_url present + content missing -> :ok (bypass)" do
      input = %Input{
        input_type: :combined,
        content: nil,
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      assert ValidityGateIntegration.validate_content(input) == :ok
    end

    test "image_url present + content empty string -> :ok (bypass)" do
      input = %Input{
        input_type: :combined,
        content: "",
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      assert ValidityGateIntegration.validate_content(input) == :ok
    end

    test "image_url present + content whitespace -> :ok (bypass)" do
      input = %Input{
        input_type: :combined,
        content: "   ",
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      assert ValidityGateIntegration.validate_content(input) == :ok
    end

    test "image_url present + content placeholder -> :ok (bypass)" do
      input = %Input{
        input_type: :combined,
        content: "[Image-only content]",
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      assert ValidityGateIntegration.validate_content(input) == :ok
    end

    test "image_base64 present + content empty -> :ok (bypass)" do
      input = %Input{
        input_type: :combined,
        content: "",
        image_url: nil,
        image_base64:
          "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg=="
      }

      assert ValidityGateIntegration.validate_content(input) == :ok
    end

    test "pure image input_type -> :ok (original behavior preserved)" do
      input = %Input{
        input_type: :image,
        content: nil,
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      assert ValidityGateIntegration.validate_content(input) == :ok
    end

    test "no image + content empty -> does NOT bypass (goes through normal validation)" do
      input = %Input{
        input_type: :text,
        content: "",
        image_url: nil,
        image_base64: nil
      }

      # Should go through normal validation, might return needs_context or invalid
      result = ValidityGateIntegration.validate_content(input)
      # Should NOT bypass (not return :ok)
      refute result == :ok
    end

    test "image_url present + real content -> does NOT bypass (normal validation)" do
      input = %Input{
        input_type: :combined,
        content: "This is a detailed analysis request for my marketing campaign",
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      # Should go through normal validation, not bypass
      # Real content should pass validation normally
      result = ValidityGateIntegration.validate_content(input)
      assert result == :ok
    end

    test "image_url present + minimal but real content -> does NOT bypass" do
      input = %Input{
        input_type: :combined,
        content: "analyze this",
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      # Should go through normal validation
      result = ValidityGateIntegration.validate_content(input)
      # This might return needs_context depending on ValidityGate logic, but should NOT bypass
      case result do
        :ok -> :ok
        {:needs_context, _} -> :ok
        other -> flunk("Expected :ok or {:needs_context, _}, got: #{inspect(other)}")
      end
    end
  end

  describe "edge cases" do
    test "empty image_url does not trigger bypass" do
      input = %Input{
        input_type: :combined,
        content: "",
        image_url: "",
        image_base64: nil
      }

      # Should NOT bypass because image_url is empty
      result = ValidityGateIntegration.validate_content(input)
      # Might be needs_context or error depending on ValidityGate logic
      refute result == :ok
    end

    test "whitespace-only image_url does not trigger bypass" do
      input = %Input{
        input_type: :combined,
        content: "",
        image_url: "   ",
        image_base64: nil
      }

      # Should NOT bypass because image_url is whitespace
      result = ValidityGateIntegration.validate_content(input)
      # Might be needs_context or error depending on ValidityGate logic
      refute result == :ok
    end

    test "content with mixed whitespace and placeholder" do
      input = %Input{
        input_type: :combined,
        content: "  [Image-only content]  ",
        image_url: "https://example.com/image.png",
        image_base64: nil
      }

      # Should bypass because trimmed content equals placeholder
      assert ValidityGateIntegration.validate_content(input) == :ok
    end
  end
end
