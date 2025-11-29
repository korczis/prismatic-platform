defmodule Mix.Tasks.Adr.Create do
  @moduledoc """
  Interactive ADR creation wizard.

  Generates a new ADR from template with intelligent prompts and validation.

  ## Usage

      mix adr.create
      mix adr.create --title "My Decision" --category security --impact critical
      mix adr.create --non-interactive --title "..." --category ... --impact ...

  ## Examples

      # Interactive mode (default)
      mix adr.create

      # Non-interactive mode with all params
      mix adr.create \\
        --title "Adopt PostgreSQL Row-Level Security" \\
        --category security \\
        --impact critical \\
        --summary "Implement RLS for multi-tenant isolation" \\
        --authors "Security Team,Platform Team"

  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "Create a new ADR interactively"

  @categories [
    :security,
    :performance,
    :architecture,
    :infrastructure,
    :quality,
    :observability,
    :deployment,
    :development,
    :ai_ml,
    :integration,
    :other
  ]

  @impacts [:critical, :high, :medium, :low]

  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          title: :string,
          category: :string,
          impact: :string,
          summary: :string,
          authors: :string,
          reviewers: :string,
          tags: :string,
          non_interactive: :boolean
        ]
      )

    if Map.get(opts, :non_interactive) do
      create_non_interactive(opts)
    else
      create_interactive(opts)
    end
  end

  @spec create_interactive(keyword()) :: :ok
  defp create_interactive(opts) do
    Mix.shell().info(
      "\n" <> IO.ANSI.cyan() <> "🏗️  ADR Creation Wizard" <> IO.ANSI.reset() <> "\n"
    )

    attrs = %{
      number: ADR.next_adr_number(),
      title: get_title(opts),
      category: get_category(opts),
      impact: get_impact(opts),
      summary: get_summary(opts),
      authors: get_authors(opts),
      reviewers: get_reviewers(opts),
      tags: get_tags(opts),
      status: :draft
    }

    # Generate file path
    file_path = generate_file_path(attrs.number, attrs.title)
    attrs = Map.put(attrs, :file_path, file_path)

    # Show preview
    show_preview(attrs)

    if confirm_creation() do
      create_adr_record_and_file(attrs)
    else
      Mix.shell().info("\n❌ ADR creation cancelled\n")
    end
  end

  @spec create_non_interactive(keyword()) :: :ok | no_return()
  defp create_non_interactive(opts) do
    unless Map.get(opts, :title) && Map.get(opts, :category) && Map.get(opts, :impact) do
      Mix.raise("Non-interactive mode requires --title, --category, and --impact")
    end

    attrs = %{
      number: ADR.next_adr_number(),
      title: Map.get(opts, :title),
      category: parse_category(Map.get(opts, :category)),
      impact: parse_impact(Map.get(opts, :impact)),
      summary: Map.get(opts, :summary),
      authors: parse_list(Map.get(opts, :authors)),
      reviewers: parse_list(Map.get(opts, :reviewers)),
      tags: parse_list(Map.get(opts, :tags)),
      status: :draft
    }

    file_path = generate_file_path(attrs.number, attrs.title)
    attrs = Map.put(attrs, :file_path, file_path)

    create_adr_record_and_file(attrs)
  end

  @spec get_title(keyword()) :: String.t()
  defp get_title(opts) do
    Map.get(opts, :title) || Mix.shell().prompt("Title: ") |> String.trim()
  end

  @spec get_category(keyword()) :: atom()
  defp get_category(opts) do
    if Map.get(opts, :category) do
      parse_category(Map.get(opts, :category))
    else
      Mix.shell().info("\nCategories:")

      Enum.with_index(@categories, 1)
      |> Enum.each(fn {cat, idx} ->
        Mix.shell().info("  #{idx}. #{cat}")
      end)

      choice =
        Mix.shell().prompt("\nSelect category (1-#{length(@categories)}): ")
        |> String.trim()
        |> String.to_integer()

      Enum.at(@categories, choice - 1)
    end
  end

  @spec get_impact(keyword()) :: atom()
  defp get_impact(opts) do
    if Map.get(opts, :impact) do
      parse_impact(Map.get(opts, :impact))
    else
      Mix.shell().info("\nImpact levels:")

      Enum.with_index(@impacts, 1)
      |> Enum.each(fn {impact, idx} ->
        emoji =
          case impact do
            :critical -> "🔴"
            :high -> "🟡"
            :medium -> "🟢"
            :low -> "⚪"
          end

        Mix.shell().info("  #{idx}. #{emoji} #{impact}")
      end)

      choice =
        Mix.shell().prompt("\nSelect impact (1-#{length(@impacts)}): ")
        |> String.trim()
        |> String.to_integer()

      Enum.at(@impacts, choice - 1)
    end
  end

  @spec get_summary(keyword()) :: String.t()
  defp get_summary(opts) do
    Map.get(opts, :summary) || Mix.shell().prompt("Summary (optional): ") |> String.trim()
  end

  @spec get_authors(keyword()) :: [String.t()]
  defp get_authors(opts) do
    if Map.get(opts, :authors) do
      parse_list(Map.get(opts, :authors))
    else
      input = Mix.shell().prompt("Authors (comma-separated, optional): ") |> String.trim()
      if input == "", do: [], else: String.split(input, ",") |> Enum.map(&String.trim/1)
    end
  end

  @spec get_reviewers(keyword()) :: [String.t()]
  defp get_reviewers(opts) do
    if Map.get(opts, :reviewers) do
      parse_list(Map.get(opts, :reviewers))
    else
      input = Mix.shell().prompt("Reviewers (comma-separated, optional): ") |> String.trim()
      if input == "", do: [], else: String.split(input, ",") |> Enum.map(&String.trim/1)
    end
  end

  @spec get_tags(keyword()) :: [String.t()]
  defp get_tags(opts) do
    if Map.get(opts, :tags) do
      parse_list(Map.get(opts, :tags))
    else
      input = Mix.shell().prompt("Tags (comma-separated, optional): ") |> String.trim()
      if input == "", do: [], else: String.split(input, ",") |> Enum.map(&String.trim/1)
    end
  end

  @spec parse_category(String.t()) :: atom() | no_return()
  defp parse_category(cat_str) do
    cat = String.to_existing_atom(cat_str)

    unless cat in @categories do
      Mix.raise("Invalid category: #{cat_str}. Must be one of: #{inspect(@categories)}")
    end

    cat
  end

  @spec parse_impact(String.t()) :: atom() | no_return()
  defp parse_impact(impact_str) do
    impact = String.to_existing_atom(impact_str)

    unless impact in @impacts do
      Mix.raise("Invalid impact: #{impact_str}. Must be one of: #{inspect(@impacts)}")
    end

    impact
  end

  @spec parse_list(String.t() | nil) :: [String.t()]
  defp parse_list(nil), do: []

  defp parse_list(str) when is_binary(str) do
    String.split(str, ",") |> Enum.map(&String.trim/1)
  end

  @spec generate_file_path(integer(), String.t()) :: String.t()
  defp generate_file_path(number, title) do
    slug =
      title
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9\s-]/, "")
      |> String.replace(~r/\s+/, "-")
      |> String.slice(0, 50)

    padded_number = String.pad_leading("#{number}", 3, "0")
    "docs/adr/ADR-#{padded_number}-#{slug}.md"
  end

  @spec show_preview(map()) :: :ok
  defp show_preview(attrs) do
    Mix.shell().info("\n" <> IO.ANSI.yellow() <> "Preview:" <> IO.ANSI.reset())
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Number:   ADR-#{String.pad_leading("#{attrs.number}", 3, "0")}")
    Mix.shell().info("Title:    #{attrs.title}")
    Mix.shell().info("Category: #{attrs.category}")
    Mix.shell().info("Impact:   #{attrs.impact}")
    Mix.shell().info("Status:   #{attrs.status}")
    Mix.shell().info("File:     #{attrs.file_path}")

    if attrs.summary && attrs.summary != "" do
      Mix.shell().info("Summary:  #{String.slice(attrs.summary, 0, 60)}...")
    end

    if attrs.authors && length(attrs.authors) > 0 do
      Mix.shell().info("Authors:  #{Enum.join(attrs.authors, ", ")}")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  @spec confirm_creation() :: boolean()
  defp confirm_creation do
    answer = Mix.shell().prompt("Create this ADR? [Y/n]: ") |> String.trim() |> String.downcase()
    answer in ["", "y", "yes"]
  end

  @spec create_adr_record_and_file(map()) :: :ok
  defp create_adr_record_and_file(attrs) do
    # Create database record
    case ADR.create_adr(attrs) do
      {:ok, adr} ->
        # Generate markdown file
        case generate_markdown_file(adr) do
          :ok ->
            Mix.shell().info("\n" <> IO.ANSI.green() <> "✅ Success!" <> IO.ANSI.reset())
            Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            Mix.shell().info("ADR-#{String.pad_leading("#{adr.number}", 3, "0")} created:")
            Mix.shell().info("  Database ID: #{adr.id}")
            Mix.shell().info("  File: #{adr.file_path}")
            Mix.shell().info("\nNext steps:")
            Mix.shell().info("  1. Edit the markdown file to fill in details")
            Mix.shell().info("  2. Run: mix adr.validate #{adr.number}")
            Mix.shell().info("  3. When ready: mix adr.status #{adr.number} proposed")
            Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

          {:error, reason} ->
            Mix.shell().error("\n❌ Failed to create file: #{reason}")
            Mix.shell().error("Database record created but file generation failed.")
            Mix.shell().error("You may need to create #{adr.file_path} manually.\n")
        end

      {:error, changeset} ->
        Mix.shell().error("\n❌ Failed to create ADR:")
        Mix.shell().error(inspect(changeset.errors))
    end
  end

  @spec generate_markdown_file(map()) :: :ok | {:error, term()}
  defp generate_markdown_file(adr) do
    template = read_template()
    content = fill_template(template, adr)

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(adr.file_path))

    File.write(adr.file_path, content)
  end

  @spec read_template() :: String.t()
  defp read_template do
    template_path = "docs/shared/templates/adr-template.md"

    if File.exists?(template_path) do
      File.read!(template_path)
    else
      # Fallback minimal template
      """
      # ADR-{number}: {title}

      **Status:** {status}
      **Date:** {date}
      **Authors:** {authors}
      **Category:** {category}
      **Impact:** {impact}

      ## Overview

      {summary}

      ## Context

      ### Background

      [Describe the context and background leading to this decision]

      ### Problem Statement

      [Clearly state the problem being solved]

      ## Decision

      ### Chosen Solution

      [Describe the decision being made]

      ## Alternatives Considered

      ### Alternative 1: [Name]

      **Description:** [Brief description]

      **Pros:**
      - [Advantage 1]

      **Cons:**
      - [Disadvantage 1]

      **Why rejected:** [Reason]

      ## Consequences

      ### Positive Consequences

      - [Benefit 1]
      - [Benefit 2]

      ### Negative Consequences

      - [Challenge 1]
      - [Challenge 2]

      ## Implementation Plan

      ### Phases

      #### Phase 1: [Title] (Duration: X weeks)

      **Goals:** [What will be accomplished]

      **Deliverables:**
      - [Deliverable 1]

      ## Success Metrics

      **Key Performance Indicators:**
      - [Metric 1]: Target value (Current: baseline)

      ## References

      - [Related documentation]

      ---

      *Generated by `mix adr.create` on {date}*
      """
    end
  end

  @spec fill_template(String.t(), map()) :: String.t()
  defp fill_template(template, adr) do
    padded_number = String.pad_leading("#{adr.number}", 3, "0")
    date = Date.utc_today() |> Date.to_string()

    authors_str =
      if adr.authors && length(adr.authors) > 0,
        do: Enum.join(adr.authors, ", "),
        else: "[Your Name]"

    status_emoji = Prismatic.ADR.ADR.status_emoji(adr.status)
    impact_emoji = Prismatic.ADR.ADR.impact_emoji(adr.impact)

    template
    |> String.replace("{number}", padded_number)
    |> String.replace("{title}", adr.title)
    |> String.replace("{status}", "#{status_emoji} #{String.upcase(to_string(adr.status))}")
    |> String.replace("{date}", date)
    |> String.replace("{authors}", authors_str)
    |> String.replace("{category}", String.upcase(to_string(adr.category)))
    |> String.replace("{impact}", "#{impact_emoji} #{String.upcase(to_string(adr.impact))}")
    |> String.replace("{summary}", adr.summary || "[Add summary here]")
  end
end
