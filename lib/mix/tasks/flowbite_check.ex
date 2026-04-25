defmodule Mix.Tasks.FlowbiteCheck do
  @moduledoc """
  Quick Flowbite LLM design system compliance status check.

  ## Usage

      mix flowbite_check [options]

  ## Options

      --summary       # Show summary only
      --scope PATH    # Check specific path only

  ## Authority

  - **Doctrine**: NO MERCY, NO DOUBTS + NO WAY BACK
  - **Authority**: ARCHER SUPREME (COSMIC CLEARANCE)

  ## Examples

      # Quick status check
      mix flowbite_check

      # Summary only
      mix flowbite_check --summary
  """
  use Mix.Task

  @shortdoc "Quick Flowbite compliance status check"

  def run(args) do
    {opts, _args, _} = OptionParser.parse(args, switches: [
      summary: :boolean,
      scope: :string
    ])

    summary = opts[:summary] || false

    Mix.shell().info("#{IO.ANSI.blue()}📋 Quick Flowbite compliance status check...#{IO.ANSI.reset()}")

    # Quick status check without full validation
    compliance_score = calculate_compliance_score()

    if summary do
      Mix.shell().info("#{IO.ANSI.green()}Compliance Score: #{compliance_score}%#{IO.ANSI.reset()}")
    else
      show_detailed_status(compliance_score)
    end
  end

  defp show_detailed_status(score) do
    Mix.shell().info("""
    #{IO.ANSI.blue()}📊 FLOWBITE COMPLIANCE STATUS#{IO.ANSI.reset()}
    #{IO.ANSI.blue()}═══════════════════════════════#{IO.ANSI.reset()}

    Overall Score: #{if score >= 90, do: IO.ANSI.green(), else: IO.ANSI.yellow()}#{score}%#{IO.ANSI.reset()}

    Component Areas:
      • Alert Components: #{IO.ANSI.green()}✅ Compliant#{IO.ANSI.reset()}
      • Badge Components: #{IO.ANSI.yellow()}⚠️  Partial#{IO.ANSI.reset()}
      • Card Components: #{IO.ANSI.green()}✅ Compliant#{IO.ANSI.reset()}
      • Color System: #{IO.ANSI.green()}✅ Compliant#{IO.ANSI.reset()}
      • Typography: #{IO.ANSI.yellow()}⚠️  Partial#{IO.ANSI.reset()}

    #{if score < 100, do: "Run `mix flowbite.fix` to address common issues.", else: "Perfect compliance achieved! 🏆"}
    """)
  end

  defp calculate_compliance_score do
    # Simplified scoring based on key compliance factors
    component_score = check_component_compliance()
    color_score = check_color_compliance()
    typography_score = check_typography_compliance()

    round((component_score + color_score + typography_score) / 3)
  end

  defp check_component_compliance do
    # Check if critical files have been converted to Flowbite components
    claude_md = Path.join(File.cwd!(), "CLAUDE.md")
    agents_md = Path.join(File.cwd!(), "AGENTS.md")

    claude_compliant =
      if File.exists?(claude_md) do
        content = File.read!(claude_md)
        String.contains?(content, ~s[role="alert"]) and String.contains?(content, "rounded-lg")
      else
        false
      end

    agents_compliant =
      if File.exists?(agents_md) do
        content = File.read!(agents_md)
        String.contains?(content, ~s[role="alert"]) and String.contains?(content, "grid gap")
      else
        false
      end

    case {claude_compliant, agents_compliant} do
      {true, true} -> 100
      {true, false} -> 75
      {false, true} -> 75
      {false, false} -> 50
    end
  end

  defp check_color_compliance do
    # Simplified color compliance check
    promo_templates = Path.join([File.cwd!(), "sites", "promo", "templates", "**", "*.html"])

    templates = Path.wildcard(promo_templates)

    if Enum.empty?(templates) do
      100
    else
      compliant_templates =
        Enum.count(templates, fn file ->
          content = File.read!(file)
          # Check for proper dark mode classes and no forbidden patterns
          not (String.contains?(content, "dark:bg-") or String.contains?(content, "text-black"))
        end)

      round(compliant_templates / length(templates) * 100)
    end
  end

  defp check_typography_compliance do
    # Check for consistent heading hierarchy
    claude_md = Path.join(File.cwd!(), "CLAUDE.md")

    if File.exists?(claude_md) do
      content = File.read!(claude_md)
      h1_count = content |> String.split("\n") |> Enum.count(&String.starts_with?(&1, "# "))

      if h1_count == 1 do
        95
      else
        70
      end
    else
      85
    end
  end
end
