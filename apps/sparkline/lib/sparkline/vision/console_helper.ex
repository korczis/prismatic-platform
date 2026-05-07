# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Console helper for testing — stdout output is intentional.
defmodule Sparkline.Vision.ConsoleHelper do
  @moduledoc """
  Console helpers for testing vision provider selection in development.

  ## Usage in IEx

      iex> Sparkline.Vision.ConsoleHelper.check_provider()
      Vision Provider Status:
      ✓ Selected: anthropic
      ✓ ANTHROPIC_API_KEY configured (sk-ant-...54 chars)
      ✓ Ready for real vision analysis

      iex> Sparkline.Vision.ConsoleHelper.test_vision("https://example.com/image.jpg")
      Testing vision with Anthropic provider...
      {:ok, %{scene_description: "...", extracted_text: "..."}}
  """

  require Logger
  alias Sparkline.Vision.{Debug, Perception, ProviderResolver}

  @doc """
  Check current provider configuration and status.
  """
  def check_provider do
    debug_info = Debug.debug_provider()

    IO.puts("\nVision Provider Status:")
    IO.puts("=" |> String.duplicate(50))

    # Selected provider
    provider = debug_info.selected_provider

    provider_color =
      case provider do
        :anthropic -> :green
        :openai -> :yellow
        :mock -> :red
        _ -> :light_black
      end

    IO.puts(IO.ANSI.format([provider_color, "Selected Provider: #{provider}"]))

    # Provider logic explanation
    IO.puts(IO.ANSI.format([:light_black, "Selection Logic: #{debug_info.provider_logic}"]))

    # API Key Status
    IO.puts("\nAPI Keys:")

    if debug_info.runtime_checks.has_anthropic_from_env do
      IO.puts(
        IO.ANSI.format([:green, "✓ ANTHROPIC_API_KEY: #{debug_info.env_vars.anthropic_api_key}"])
      )
    else
      IO.puts(IO.ANSI.format([:red, "✗ ANTHROPIC_API_KEY: not configured"]))
    end

    if debug_info.runtime_checks.has_openai_from_env do
      IO.puts(
        IO.ANSI.format([:yellow, "✓ OPENAI_API_KEY: #{debug_info.env_vars.openai_api_key}"])
      )
    else
      IO.puts(IO.ANSI.format([:light_black, "✗ OPENAI_API_KEY: not configured"]))
    end

    # Vision Provider Environment Variable
    vision_provider = debug_info.env_vars.vision_provider

    if vision_provider != "not set" do
      IO.puts(IO.ANSI.format([:cyan, "VISION_PROVIDER override: #{vision_provider}"]))
    end

    # Available providers
    IO.puts("\nAvailable Providers: #{inspect(debug_info.available_providers)}")

    # Final status
    status_message =
      case provider do
        :mock ->
          IO.ANSI.format([
            :red,
            :bright,
            "⚠ WARNING: Using mock mode - no real vision analysis will occur"
          ])

        :anthropic ->
          IO.ANSI.format([
            :green,
            :bright,
            "✓ Ready for real vision analysis with Anthropic Claude"
          ])

        :openai ->
          IO.ANSI.format([
            :yellow,
            :bright,
            "✓ Ready for real vision analysis with OpenAI GPT-4V"
          ])

        _ ->
          IO.ANSI.format([:red, "✗ Unknown provider state"])
      end

    IO.puts("\n#{status_message}")

    debug_info
  end

  @doc """
  Test vision analysis with an image URL or file path.
  """
  def test_vision(image_url_or_path, opts \\ []) do
    IO.puts("\nTesting Vision Analysis...")
    IO.puts("=" |> String.duplicate(50))

    # Check provider first
    provider = ProviderResolver.resolve_provider(opts)
    IO.puts("Using provider: #{provider}")

    # Load image data
    image_data = load_image(image_url_or_path)

    # Test perception
    IO.puts("Running perception analysis...")

    case Perception.perceive(image_data, opts) do
      {:ok, result} ->
        IO.puts(IO.ANSI.format([:green, "✓ Success!"]))
        IO.puts("\nExtracted Text:")
        IO.puts(result.extracted_text || "No text extracted")

        IO.puts("\nScene Description:")
        IO.puts(result.scene_description || "No description")

        IO.puts("\nConfidence:")
        IO.puts("  OCR: #{Float.round(result.ocr_confidence, 2)}")
        IO.puts("  Vision: #{Float.round(result.vision_confidence, 2)}")

        IO.puts("\nCost:")
        IO.puts("  Total: $#{result.cost_breakdown.total}")

        {:ok, result}

      {:error, reason} ->
        IO.puts(IO.ANSI.format([:red, "✗ Failed: #{inspect(reason)}"]))
        {:error, reason}
    end
  end

  @doc """
  Force a specific provider for testing.
  """
  def force_provider(provider) when provider in [:anthropic, :openai, :mock] do
    System.put_env("VISION_PROVIDER", to_string(provider))
    IO.puts(IO.ANSI.format([:cyan, "Set VISION_PROVIDER=#{provider}"]))
    check_provider()
  end

  @doc """
  Clear provider override to use auto-detection.
  """
  def auto_detect_provider do
    System.delete_env("VISION_PROVIDER")
    IO.puts(IO.ANSI.format([:cyan, "Cleared VISION_PROVIDER - using auto-detection"]))
    check_provider()
  end

  # Private helpers

  defp load_image(url) when is_binary(url) do
    if String.starts_with?(url, "http://") or String.starts_with?(url, "https://") do
      url
    else
      # Assume it's a file path
      case File.read(url) do
        {:ok, data} ->
          data

        {:error, reason} ->
          raise "Failed to read image file: #{inspect(reason)}"
      end
    end
  end

  defp load_image(_) do
    raise ArgumentError, "Please provide a valid URL or file path"
  end
end
