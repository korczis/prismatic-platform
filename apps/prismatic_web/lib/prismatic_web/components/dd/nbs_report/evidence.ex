# FLLM:EXEMPT - Dynamic width percentages require inline style= (no Tailwind compile-time equivalent)
defmodule PrismaticWeb.Components.DD.NbsReport.Evidence do
  @moduledoc """
  NBS report evidence components: findings, archetypes, evidence grid,
  hypothesis competition, and missing evidence.

  These components display qualitative DD assessment data - what was found,
  what patterns emerged, and what's missing.
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.NbsReport.Helpers

  # ---------------------------------------------------------------------------
  # nbs_core_findings
  # ---------------------------------------------------------------------------

  @doc """
  Numbered list of key findings.

  ## Attributes

  - `findings` - List of `%{title: String.t(), description: String.t()}`
  - `title` - Section title (default: "KEY FINDINGS")

  ## Examples

      <.nbs_core_findings findings={[
        %{title: "Clean ownership", description: "No hidden UBOs detected"}
      ]} />
  """
  attr :findings, :list, required: true
  attr :title, :string, default: "KEY FINDINGS"

  @spec nbs_core_findings(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_core_findings(assigns) do
    assigns = assign(assigns, :indexed_findings, Enum.with_index(assigns.findings, 1))

    ~H"""
    <div class="mb-6">
      <.section_header title={@title} />
      <div class="space-y-4 rounded-lg border border-gray-800 bg-gray-900 p-4">
        <div :for={{finding, idx} <- @indexed_findings} class="flex gap-4">
          <div class="flex h-8 w-8 flex-shrink-0 items-center justify-center rounded-full border border-red-600 text-sm font-bold text-red-500">
            {idx}
          </div>
          <div class="flex-1">
            <h4 class="text-sm font-bold uppercase tracking-wide text-white">
              {finding.title}
            </h4>
            <p class="mt-1 text-xs leading-relaxed text-gray-400">
              {finding.description}
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_archetype_cards
  # ---------------------------------------------------------------------------

  @doc """
  Risk archetype cards representing key risk/opportunity patterns.

  Each card has Alpine.js expand/collapse for long descriptions.

  ## Attributes

  - `archetypes` - List of `%{icon: String.t(), title: String.t(), subtitle: String.t(), description: String.t()}`
  - `title` - Section title (default: "RISK ARCHETYPES")

  ## Examples

      <.nbs_archetype_cards archetypes={[
        %{icon: "eye", title: "SCALPEL", subtitle: "Precision", description: "Targeted risk"}
      ]} />
  """
  attr :archetypes, :list, required: true
  attr :title, :string, default: "RISK ARCHETYPES"

  @spec nbs_archetype_cards(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_archetype_cards(assigns) do
    ~H"""
    <div class="mb-6">
      <.section_header title={@title} />
      <div class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        <div
          :for={arch <- @archetypes}
          class="group relative overflow-hidden rounded-lg border border-gray-800 bg-gray-900 p-5 transition-colors hover:border-red-800"
          x-data="{ expanded: false }"
        >
          <div class="mb-3 flex items-center gap-3">
            <div class="flex h-10 w-10 items-center justify-center rounded-lg bg-red-900/50 text-red-400">
              <span class={["hero-#{Map.get(arch, :icon, "exclamation-triangle")}", "h-5 w-5"]} />
            </div>
            <div>
              <h4 class="text-sm font-black uppercase tracking-wider text-white">
                {arch.title}
              </h4>
              <p class="text-xs text-red-500">{Map.get(arch, :subtitle, "")}</p>
            </div>
          </div>
          <p
            class="text-xs leading-relaxed text-gray-400"
            x-bind:class="expanded ? '' : 'line-clamp-3'"
          >
            {arch.description}
          </p>
          <button
            :if={String.length(Map.get(arch, :description, "")) > 120}
            class="mt-2 text-xs font-medium text-red-500 hover:text-red-400"
            x-on:click="expanded = !expanded"
            x-text="expanded ? 'Show less' : 'Show more'"
          >
          </button>
          <div class="absolute inset-x-0 top-0 h-0.5 bg-gradient-to-r from-red-600 via-red-500 to-transparent"></div>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_evidence_grid
  # ---------------------------------------------------------------------------

  @doc """
  Three-column grid showing strengths, weaknesses, and patterns.

  ## Attributes

  - `strengths` - List of positive finding strings
  - `weaknesses` - List of negative/risk finding strings
  - `patterns` - List of detected pattern strings
  - `title` - Section title (default: "EVIDENCE ASSESSMENT")

  ## Examples

      <.nbs_evidence_grid
        strengths={["Clean record"]}
        weaknesses={["Missing docs"]}
        patterns={["Shell pattern"]}
      />
  """
  attr :strengths, :list, default: []
  attr :weaknesses, :list, default: []
  attr :patterns, :list, default: []
  attr :title, :string, default: "EVIDENCE ASSESSMENT"

  @spec nbs_evidence_grid(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_evidence_grid(assigns) do
    ~H"""
    <div class="mb-6">
      <.section_header title={@title} />
      <div class="grid gap-4 sm:grid-cols-3">
        <div class="rounded-lg border border-gray-800 bg-gray-900 p-4">
          <h4 class="mb-3 flex items-center gap-2 text-xs font-bold uppercase tracking-widest text-green-500">
            <svg xmlns="http://www.w3.org/2000/svg" class="h-4 w-4" viewBox="0 0 20 20" fill="currentColor">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                clip-rule="evenodd"
              />
            </svg>
            Strengths
          </h4>
          <ul class="space-y-2">
            <li :for={item <- @strengths} class="flex items-start gap-2 text-xs text-gray-300">
              <span class="mt-1 h-1.5 w-1.5 flex-shrink-0 rounded-full bg-green-500"></span>
              {item}
            </li>
            <li :if={@strengths == []} class="text-xs italic text-gray-600">No strengths identified</li>
          </ul>
        </div>

        <div class="rounded-lg border border-gray-800 bg-gray-900 p-4">
          <h4 class="mb-3 flex items-center gap-2 text-xs font-bold uppercase tracking-widest text-red-500">
            <svg xmlns="http://www.w3.org/2000/svg" class="h-4 w-4" viewBox="0 0 20 20" fill="currentColor">
              <path
                fill-rule="evenodd"
                d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            Weaknesses / Risks
          </h4>
          <ul class="space-y-2">
            <li :for={item <- @weaknesses} class="flex items-start gap-2 text-xs text-gray-300">
              <span class="mt-1 h-1.5 w-1.5 flex-shrink-0 rounded-full bg-red-500"></span>
              {item}
            </li>
            <li :if={@weaknesses == []} class="text-xs italic text-gray-600">No weaknesses identified</li>
          </ul>
        </div>

        <div class="rounded-lg border border-gray-800 bg-gray-900 p-4">
          <h4 class="mb-3 flex items-center gap-2 text-xs font-bold uppercase tracking-widest text-amber-500">
            <svg xmlns="http://www.w3.org/2000/svg" class="h-4 w-4" viewBox="0 0 20 20" fill="currentColor">
              <path d="M9 4.804A7.968 7.968 0 005.5 4c-1.255 0-2.443.29-3.5.804v10A7.969 7.969 0 015.5 14c1.669 0 3.218.51 4.5 1.385A7.962 7.962 0 0114.5 14c1.255 0 2.443.29 3.5.804v-10A7.968 7.968 0 0014.5 4c-1.255 0-2.443.29-3.5.804V12a1 1 0 11-2 0V4.804z" />
            </svg>
            Patterns / Models
          </h4>
          <ol class="space-y-2">
            <li :for={{item, idx} <- Enum.with_index(@patterns, 1)} class="flex items-start gap-2 text-xs text-gray-300">
              <span class="flex-shrink-0 font-bold text-amber-600">{idx}.</span>
              {item}
            </li>
            <li :if={@patterns == []} class="text-xs italic text-gray-600">No patterns detected</li>
          </ol>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_hypothesis_competition
  # ---------------------------------------------------------------------------

  @doc """
  Hypothesis competition panel with confidence bars, sorted by confidence.

  ## Attributes

  - `hypotheses` - List of `%{label: String.t(), confidence: float(), status: atom(), category: atom()}`
  - `title` - Section title (default: "HYPOTHESIS COMPETITION")

  ## Examples

      <.nbs_hypothesis_competition hypotheses={[
        %{label: "Clean entity", confidence: 0.72, status: :selected, category: :opportunity}
      ]} />
  """
  attr :hypotheses, :list, required: true
  attr :title, :string, default: "HYPOTHESIS COMPETITION"

  @spec nbs_hypothesis_competition(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_hypothesis_competition(assigns) do
    assigns = assign(assigns, :sorted, Enum.sort_by(assigns.hypotheses, & &1.confidence, :desc))

    ~H"""
    <div class="mb-6">
      <.section_header title={@title} />
      <div class="space-y-3 rounded-lg border border-gray-800 bg-gray-900 p-4">
        <div :for={hyp <- @sorted} class="flex items-center gap-4">
          <div class="w-40 flex-shrink-0 sm:w-48">
            <span class={[
              "text-xs font-bold uppercase tracking-wider",
              hypothesis_status_class(hyp.status)
            ]}>
              {hyp.label}
            </span>
          </div>
          <div class="flex flex-1 items-center gap-3">
            <div class="h-2 flex-1 overflow-hidden rounded-full bg-gray-800">
              <div
                class={[
                  "h-full rounded-full transition-all duration-500",
                  hypothesis_bar_class(hyp.category)
                ]}
                style={"width: #{round(hyp.confidence * 100)}%"}
              >
              </div>
            </div>
            <span class="w-12 text-right text-sm font-bold text-gray-300">
              {round(hyp.confidence * 100)}%
            </span>
          </div>
          <span class={[
            "rounded px-2 py-0.5 text-xs font-medium uppercase",
            hypothesis_badge_class(hyp.status)
          ]}>
            {hyp.status}
          </span>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_missing_evidence
  # ---------------------------------------------------------------------------

  @doc """
  Missing evidence panel highlighting data gaps.

  Renders nothing when items list is empty.

  ## Attributes

  - `items` - List of missing evidence description strings
  - `title` - Section title (default: "DATA GAPS")

  ## Examples

      <.nbs_missing_evidence items={["Audited financials", "UBO declaration"]} />
  """
  attr :items, :list, required: true
  attr :title, :string, default: "DATA GAPS"

  @spec nbs_missing_evidence(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_missing_evidence(assigns) do
    ~H"""
    <div :if={@items != []} class="mb-6">
      <.section_header title={@title} />
      <div class="rounded-lg border border-amber-900/50 bg-amber-950/30 p-4">
        <ul class="space-y-2">
          <li :for={item <- @items} class="flex items-start gap-2 text-xs text-amber-300">
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="mt-0.5 h-3 w-3 flex-shrink-0 text-amber-500"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                clip-rule="evenodd"
              />
            </svg>
            {item}
          </li>
        </ul>
      </div>
    </div>
    """
  end
end
