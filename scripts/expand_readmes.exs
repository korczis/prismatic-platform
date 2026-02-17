# scripts/expand_readmes.exs

# Prismatic Platform README Expansion Script
# This script standardizes and expands README.md files across all apps.

defmodule READMEExpander do
  @integration_section """

---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.
"""

  @footer """

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
"""

  def run do
    "apps/*/README.md"
    |> Path.wildcard()
    |> Enum.each(&process_file/1)
  end

  def process_file(path) do
    IO.puts("Processing: #{path}")
    content = File.read!(path)
    
    is_core_app = Enum.any?(["prismatic_core", "prismatic_api", "prismatic_agents", "prismatic_storage_core", "prismatic_monte_carlo"], fn core ->
      String.contains?(path, core)
    end)

    new_content = expand(content, Path.basename(Path.dirname(path)), is_core_app)
    File.write!(path, new_content)
  end

  def expand(content, app_name, is_core_app) do
    content = content
    |> fix_badge_links()
    |> fix_code_blocks()

    if is_core_app do
      content
    else
      content
      |> fix_h1_ordering(app_name)
      |> ensure_abstract(app_name)
      |> ensure_integration()
      |> ensure_standard_footer()
    end
  end

  defp fix_h1_ordering(content, _app_name) do
    # Regex to detect Abstract above H1
    if Regex.match?(~r/^## Abstract\n.*?\n#\s+/s, content) do
      # Swap them
      [abstract_part, h1_part, rest] = Regex.split(~r/^(#\s+.+)$/m, content, include_captures: true, parts: 2)
      h1_part <> "\n" <> abstract_part <> rest
    else
      content
    end
  end

  defp ensure_abstract(content, app_name) do
    if String.contains?(content, "## Abstract") do
      content
    else
      # Prepend Abstract after the first H1
      # Regex to find H1 (# AppName)
      case Regex.split(~r/^#\s+.+$/m, content, include_captures: true, parts: 2) do
        [h1, rest] ->
          abstract = "\n\n## Abstract\n\n[PROMPT: Describe the strategic role, theoretical foundation, and core capabilities of #{app_name} in the context of the Prismatic Platform.]\n"
          h1 <> abstract <> rest
        _ ->
          "# #{app_name}\n\n## Abstract\n\n[PROMPT: Describe this application.]\n\n" <> content
      end
    end
  end

  defp ensure_integration(content) do
    if String.contains?(content, "## 5. Platform Integration") or String.contains?(content, "Platform Integration") do
      content
    else
      # Try to inject before Implementation, Usage, Testing, Quick Start, Features, Configuration
      targets = [
        "## Implementation",
        "## Usage",
        "## Testing",
        "## Quick Start",
        "## Features",
        "## Configuration",
        "## Traits"
      ]

      insertion_point = Enum.find(targets, fn target -> String.contains?(content, target) end)

      if insertion_point do
        String.replace(content, insertion_point, @integration_section <> "\n" <> insertion_point)
      else
        content <> @integration_section
      end
    end
  end

  defp ensure_standard_footer(content) do
    # Remove existing license/confidentiality footers and append new one
    content = Regex.replace(~r/\*\*CONFIDENTIAL AND PROPRIETARY\*\*.+$/s, content, "")
    content = Regex.replace(~r/\[GHL License\].+$/s, content, "")
    String.trim_trailing(content) <> @footer
  end

  defp fix_badge_links(content) do
    content
    |> String.replace("[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()", "[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)")
    |> String.replace("[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()", "[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)")
  end

  defp fix_code_blocks(content) do
    # Step 1: Add 'elixir' to blocks containing Elixir keywords
    content = Regex.replace(~r/```\n([\s\S]+?(?:defmodule|def\s|defp\s|config\s|mix\s)[\s\S]+?)```/, content, "```elixir\n\\1```")

    # Step 2: Add 'text' to any remaining empty code blocks to satisfy MD040
    Regex.replace(~r/```\n([\s\S]+?)```/, content, "```text\n\\1```")
  end
end

READMEExpander.run()
