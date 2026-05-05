defmodule PrismaticWeb.Components.CaseBadges do
  @moduledoc """
  Shared badge classes for case-related LiveViews (status, priority, risk).

  Single source of truth — replaces the byte-identical `defp status_badge_class/1`
  + `defp priority_badge_class/1` pairs that previously lived inline in each
  case-related LiveView (PrismaticWeb.Investigation.CasesLive,
  PrismaticWeb.Investigation.CaseDetailLive, etc.). Six distinct color
  conventions had drifted across the codebase before consolidation.

  ## Usage

      import PrismaticWeb.Components.CaseBadges

      ~H\"\"\"
      <span class={status_badge_class(@case.status)}>{@case.status}</span>
      <span class={priority_badge_class(@case.priority)}>{@case.priority}</span>
      <span class={risk_badge_class(@case.risk_level)}>Risk {@case.risk_level}</span>
      \"\"\"

  Or with the function components below:

      <.status_badge value={@case.status} />
      <.priority_badge value={@case.priority} />
      <.risk_badge level={@case.risk_level} />

  ## Doctrine (CDUP — Component Duplication Prevention)

  Per `.aiad/policies/cdup-component-duplication-prevention.policy.md`:
  defining new `defp status_badge_class/1`, `defp priority_badge_class/1`,
  `defp status_class/1`, `defp risk_color/1`, or `defp risk_level_color/1`
  in any file under `apps/prismatic_web/lib/prismatic_web/live/**` or
  `apps/prismatic_web/lib/prismatic_web/components/**` is FORBIDDEN. Use
  this module's functions or extend it with a new clause covering the new
  state value.
  """
  use Phoenix.Component

  # ──────────────────────────────────────────────────────────────────────
  # Status (case workflow lifecycle)
  # ──────────────────────────────────────────────────────────────────────

  @doc """
  Returns Tailwind class string for a case status atom.

  Recognized values cover the union of:
    - PrismaticDd.Case (:draft, :active, :review, :closed, :archived)
    - Prismatic.Investigations.Case (:initialized, :pending, :running,
      :active, :completed, :failed, :archived)

  Unknown values fall back to a neutral gray badge.
  """
  @spec status_badge_class(atom() | String.t() | any()) :: String.t()
  def status_badge_class(status)

  # PrismaticDd.Case lifecycle
  def status_badge_class(:draft), do: "bg-gray-500/10 text-gray-300"
  def status_badge_class(:active), do: "bg-blue-500/10 text-blue-300"
  def status_badge_class(:review), do: "bg-purple-500/10 text-purple-300"
  def status_badge_class(:closed), do: "bg-emerald-500/10 text-emerald-300"
  def status_badge_class(:archived), do: "bg-gray-950 text-gray-300"

  # Prismatic.Investigations.Case lifecycle
  def status_badge_class(:initialized), do: "bg-yellow-500/10 text-yellow-300"
  def status_badge_class(:pending), do: "bg-yellow-500/10 text-yellow-300"
  def status_badge_class(:running), do: "bg-blue-500/10 text-blue-300"
  def status_badge_class(:completed), do: "bg-green-500/10 text-green-300"
  def status_badge_class(:failed), do: "bg-red-500/10 text-red-300"

  # String variants (some legacy code passes strings)
  def status_badge_class("running"), do: status_badge_class(:running)
  def status_badge_class("completed"), do: status_badge_class(:completed)
  def status_badge_class("failed"), do: status_badge_class(:failed)
  def status_badge_class("timeout"), do: "bg-yellow-500/10 text-yellow-300"

  # Fallback
  def status_badge_class(_), do: "bg-gray-950 text-gray-300"

  # ──────────────────────────────────────────────────────────────────────
  # Priority
  # ──────────────────────────────────────────────────────────────────────

  @doc """
  Returns Tailwind class string for a case priority atom.

  Recognized: `:low | :normal | :high | :urgent | :critical`.
  """
  @spec priority_badge_class(atom() | any()) :: String.t()
  def priority_badge_class(:low), do: "bg-gray-950 text-gray-300"
  def priority_badge_class(:normal), do: "bg-blue-500/10 text-blue-300"
  def priority_badge_class(:high), do: "bg-orange-500/10 text-orange-300"
  def priority_badge_class(:urgent), do: "bg-red-500/10 text-red-300"
  def priority_badge_class(:critical), do: "bg-red-500/10 text-red-300"
  def priority_badge_class(_), do: "bg-gray-950 text-gray-300"

  # ──────────────────────────────────────────────────────────────────────
  # Risk level
  # ──────────────────────────────────────────────────────────────────────

  @doc """
  Returns Tailwind class string for a risk level.

  Recognized atoms (PrismaticDd.Case): `:unknown | :low | :medium | :high | :critical`.
  Recognized letter grades (DD case manifests): `"A" | "B" | "C" | "D" | "E"`.
  """
  @spec risk_badge_class(atom() | String.t() | any()) :: String.t()
  def risk_badge_class(:unknown), do: "bg-gray-500/10 text-gray-300"
  def risk_badge_class(:minimal), do: "bg-emerald-500/10 text-emerald-300"
  def risk_badge_class(:low), do: "bg-emerald-500/10 text-emerald-300"
  def risk_badge_class(:medium), do: "bg-yellow-500/10 text-yellow-300"
  def risk_badge_class(:high), do: "bg-orange-500/10 text-orange-300"
  def risk_badge_class(:critical), do: "bg-red-500/10 text-red-300"

  # Letter-grade variants (manifest-driven cases)
  def risk_badge_class("A"), do: "bg-green-900/60 text-green-300"
  def risk_badge_class("B"), do: "bg-emerald-900/60 text-emerald-300"
  def risk_badge_class("C"), do: "bg-yellow-900/60 text-yellow-300"
  def risk_badge_class("D"), do: "bg-orange-900/60 text-orange-300"
  def risk_badge_class("E"), do: "bg-red-900/60 text-red-300"

  def risk_badge_class(_), do: "bg-gray-500/10 text-gray-300"

  # ──────────────────────────────────────────────────────────────────────
  # Function components (HEEx-friendly)
  # ──────────────────────────────────────────────────────────────────────

  attr :value, :any, required: true
  attr :class, :string, default: nil
  slot :inner_block

  @doc "Status badge — value can be atom or string."
  def status_badge(assigns) do
    ~H"""
    <span class={["inline-block px-2 py-0.5 text-xs font-semibold rounded", status_badge_class(@value), @class]}>
      <%= render_slot(@inner_block) || to_string(@value) %>
    </span>
    """
  end

  attr :value, :any, required: true
  attr :class, :string, default: nil
  slot :inner_block

  @doc "Priority badge."
  def priority_badge(assigns) do
    ~H"""
    <span class={["inline-block px-2 py-0.5 text-xs font-semibold rounded", priority_badge_class(@value), @class]}>
      <%= render_slot(@inner_block) || to_string(@value) %>
    </span>
    """
  end

  attr :level, :any, required: true
  attr :class, :string, default: nil
  slot :inner_block

  @doc "Risk-level badge — level can be atom (:low, :high, ...) or letter (\"A\"-\"E\")."
  def risk_badge(assigns) do
    ~H"""
    <span class={["inline-block px-2 py-0.5 text-xs font-bold rounded tabular-nums", risk_badge_class(@level), @class]}>
      <%= render_slot(@inner_block) || (is_atom(@level) && to_string(@level)) || @level %>
    </span>
    """
  end
end
