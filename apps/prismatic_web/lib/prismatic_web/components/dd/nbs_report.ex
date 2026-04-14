defmodule PrismaticWeb.Components.DD.NbsReport do
  @moduledoc """
  No Bullshit Report component system for Due Diligence.

  Facade module that re-exports all NBS report components from sub-modules.
  Import this single module to access all NBS components.

  ## Sub-Modules

  - `NbsReport.Core` - Shell wrapper, header, subject banner
  - `NbsReport.Scoring` - Dimension bars, stats bar, verdict footer
  - `NbsReport.Evidence` - Findings, archetypes, evidence grid, hypotheses, gaps
  - `NbsReport.Helpers` - Shared styling functions and sub-components

  ## Design System

  - Background: `bg-gray-950` (near-black)
  - Accent: `red-600` (danger/emphasis)
  - Text: `text-white` (primary), `text-gray-400` (secondary)
  - Borders: `border-gray-800` (subtle), `border-red-600` (emphasis)
  - Cards: `bg-gray-900` with `border-gray-800`

  ## Data Mapping

  Components consume data produced by `PrismaticDd.Report.Transformer`,
  which transforms DD domain structs (DecisionCase, ScoreCard, etc.)
  into flat maps matching component attributes.

  ## Usage

      import PrismaticWeb.Components.DD.NbsReport

      <.nbs_report_shell>
        <.nbs_header title="CORPORATE DD" score={82} confidence={91} />
        <.nbs_subject subject="Navigara s.r.o." type="company" />
        <.nbs_dimension_scores dimensions={@dimensions} />
        <.nbs_core_findings findings={@top_drivers} />
        <.nbs_archetype_cards archetypes={@archetypes} />
        <.nbs_evidence_grid strengths={@strengths} weaknesses={@weaknesses} patterns={@patterns} />
        <.nbs_stats_bar stats={@stats} />
        <.nbs_verdict_footer verdict={@verdict} />
      </.nbs_report_shell>
  """

  # Re-export all public components from sub-modules.
  # Consumers only need `import PrismaticWeb.Components.DD.NbsReport`.

  defmacro __using__(_opts) do
    quote do
      import PrismaticWeb.Components.DD.NbsReport.Core
      import PrismaticWeb.Components.DD.NbsReport.Evidence
      import PrismaticWeb.Components.DD.NbsReport.Helpers
      import PrismaticWeb.Components.DD.NbsReport.Scoring
    end
  end
end
