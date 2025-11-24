defmodule Prismatic.AIAD.Enhancement.TemplateParser do
  @moduledoc """
  Parses Wave 4 enhancement template and extracts enhancement categories.

  Extracts the 4 main enhancement categories:
  1. Enhanced Operational Protocols
  2. Universal Async Pattern
  3. Squad Coordination Framework
  4. Strategic Intelligence Capabilities
  """

  @doc """
  Parse Wave 4 template and extract enhancement sections.

  Returns a map with keys:
  - :operational_protocols
  - :async_pattern
  - :squad_framework
  - :strategic_intel
  """
  def parse(template_content) do
    enhancements = %{
      operational_protocols:
        extract_section(template_content, "Enhanced Operational Protocols Section"),
      async_pattern: extract_section(template_content, "Universal Async Pattern Reference"),
      squad_framework: extract_section(template_content, "Squad Coordination Framework"),
      strategic_intel: extract_section(template_content, "Strategic Intelligence Capabilities")
    }

    {:ok, enhancements}
  end

  # Extract a specific section from template
  defp extract_section(content, section_title) do
    # Find the section header
    case Regex.run(~r/### \d+\. #{Regex.escape(section_title)}\n\n(.*?)(?=\n###|\z)/s, content) do
      [_, section_content] ->
        # Extract the markdown block within ```markdown ... ```
        case Regex.run(~r/```markdown\n(.*?)\n```/s, section_content) do
          [_, markdown_content] -> String.trim(markdown_content)
          nil -> String.trim(section_content)
        end

      nil ->
        ""
    end
  end

  @doc """
  Get section title for a given enhancement type.
  """
  def section_title(:operational_protocols), do: "## Enhanced Operational Protocols (Wave 4)"
  def section_title(:async_pattern), do: "## Universal Async Pattern (Wave 4)"
  def section_title(:squad_framework), do: "## Squad Coordination Framework (Wave 4)"
  def section_title(:strategic_intel), do: "## Strategic Intelligence Capabilities (Wave 4)"

  @doc """
  Get enhancement description for logging.
  """
  def enhancement_description(:operational_protocols), do: "Enhanced Operational Protocols"
  def enhancement_description(:async_pattern), do: "Universal Async Pattern"
  def enhancement_description(:squad_framework), do: "Squad Coordination Framework"
  def enhancement_description(:strategic_intel), do: "Strategic Intelligence Capabilities"
end
