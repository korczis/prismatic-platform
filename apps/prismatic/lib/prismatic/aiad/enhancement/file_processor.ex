defmodule Prismatic.AIAD.Enhancement.FileProcessor do
  @moduledoc """
  Processes agent files and applies Wave 4 enhancements.

  Intelligently injects enhancement sections while:
  - Preserving YAML front matter
  - Maintaining character voice and style
  - Ensuring proper section placement
  - Incrementing version numbers
  - Validating markdown structure
  """

  alias Prismatic.AIAD.Enhancement.TemplateParser

  @doc """
  Enhance agent file content with Wave 4 improvements.

  Args:
  - content: Original agent file content
  - enhancements: List of enhancement types to apply (atoms)
  - template: Parsed template data

  Returns:
  - {:ok, enhanced_content} on success
  - {:error, reason} on failure
  """
  def enhance(content, enhancements, template) do
    with {:ok, {front_matter, body}} <- split_front_matter(content),
         {:ok, updated_front_matter} <- update_front_matter_version(front_matter),
         {:ok, enhanced_body} <- inject_enhancements(body, enhancements, template) do
      enhanced_content = rebuild_content(updated_front_matter, enhanced_body)
      {:ok, enhanced_content}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Split content into YAML front matter and body
  defp split_front_matter(content) do
    case Regex.run(~r/\A---\n(.*?)\n---\n(.*)$/s, content) do
      [_, front_matter, body] ->
        {:ok, {front_matter, body}}

      nil ->
        # No front matter found, treat entire content as body
        {:ok, {"", content}}
    end
  end

  # Update version in front matter (minor version bump)
  defp update_front_matter_version(front_matter) when front_matter == "" do
    {:ok, ""}
  end

  defp update_front_matter_version(front_matter) do
    updated =
      case Regex.run(~r/version:\s*(\d+)\.(\d+)\.(\d+)/, front_matter) do
        [full_match, major, minor, patch] ->
          new_minor = String.to_integer(minor) + 1
          new_version = "version: #{major}.#{new_minor}.#{patch}"
          String.replace(front_matter, full_match, new_version)

        nil ->
          # No version found, add one
          front_matter <> "\nversion: 1.1.0"
      end

    {:ok, updated}
  end

  # Inject enhancement sections into body
  defp inject_enhancements(body, enhancements, template) do
    # Find injection point (after main content, before any existing Wave 4 sections)
    injection_point = find_injection_point(body)

    # Build enhancement sections
    enhancement_content = build_enhancement_sections(enhancements, template)

    # Insert enhancements
    enhanced_body =
      String.slice(body, 0, injection_point) <>
        "\n\n---\n\n" <>
        enhancement_content <>
        "\n\n---\n\n" <>
        String.slice(body, injection_point..-1//1)

    {:ok, enhanced_body}
  end

  # Find appropriate injection point in document
  defp find_injection_point(body) do
    # Look for common section markers near end of document
    markers = [
      "## Migration Information",
      "## Documentation",
      "## Status",
      # Footer marker
      "---\n\n*"
    ]

    positions =
      Enum.map(markers, fn marker ->
        case :binary.match(body, marker) do
          {pos, _} -> pos
          :nomatch -> String.length(body)
        end
      end)

    # Use earliest marker found, or end of document
    Enum.min(positions, fn -> String.length(body) end)
  end

  # Build enhancement sections based on selected enhancements
  defp build_enhancement_sections(enhancements, template) do
    enhancements
    |> Enum.map(fn enhancement_type ->
      section_content = Map.get(template, enhancement_type, "")

      if section_content != "" do
        "#{section_content}\n\n"
      else
        ""
      end
    end)
    |> Enum.join()
    |> String.trim()
  end

  # Rebuild full content with front matter and enhanced body
  defp rebuild_content("", body), do: body

  defp rebuild_content(front_matter, body) do
    "---\n#{front_matter}\n---\n#{body}"
  end

  @doc """
  Validate that enhancements were applied correctly.
  """
  def validate_enhancements(content, expected_enhancements) do
    results =
      Enum.map(expected_enhancements, fn enhancement ->
        section_title = TemplateParser.section_title(enhancement)
        present = String.contains?(content, section_title)

        {enhancement, present}
      end)

    all_present = Enum.all?(results, fn {_, present} -> present end)

    if all_present do
      {:ok, results}
    else
      missing =
        Enum.filter(results, fn {_, present} -> !present end)
        |> Enum.map(fn {type, _} -> type end)

      {:error, "Missing enhancements: #{inspect(missing)}"}
    end
  end

  @doc """
  Extract character voice indicators from agent content.
  Used to preserve agent personality in enhancements.
  """
  def extract_character_voice(content) do
    %{
      has_military_theme: String.contains?(content, ["commando", "tactical", "mission", "squad"]),
      has_technical_focus:
        String.contains?(content, ["algorithm", "performance", "optimization"]),
      has_creative_style: String.contains?(content, ["innovative", "creative", "design"]),
      confidence_level: detect_confidence_level(content),
      formality_level: detect_formality_level(content)
    }
  end

  defp detect_confidence_level(content) do
    cond do
      String.contains?(content, ["supreme", "legendary", "undefeated"]) -> :supreme
      String.contains?(content, ["expert", "advanced", "professional"]) -> :high
      String.contains?(content, ["capable", "effective", "reliable"]) -> :medium
      true -> :standard
    end
  end

  defp detect_formality_level(content) do
    cond do
      String.contains?(content, ["textbook", "protocol", "specification"]) -> :formal
      String.contains?(content, ["friendly", "approachable", "casual"]) -> :casual
      true -> :professional
    end
  end
end
