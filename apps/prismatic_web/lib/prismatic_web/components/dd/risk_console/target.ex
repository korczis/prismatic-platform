defmodule PrismaticWeb.Components.DD.RiskConsole.Target do
  @moduledoc """
  "TARGET" banner for the M&A Risk Intelligence Console.

  Renders the subject of the investigation (company name, legal form) with
  a row of status pills (e.g. `:flagged`, `:active`, `:locked`) plus
  optional meta rows (ticker, sector, domicile).

  Two components:

    * `target_banner/1` — full-width translucent banner with subject + pills.
    * `status_pill/1` — single pill, exposed so other templates can reuse it.
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.RiskConsole.Helpers

  @doc """
  Target banner with subject, legal form, metadata chips and status pills.

  ## Attributes

    * `:subject` — primary name (e.g. `"Acme Holdings, a.s."`)
    * `:subject_type` — secondary line shown above the name
      (e.g. `"Corporate Due Diligence"`)
    * `:meta` — list of `%{label: _, value: _}` maps rendered as chip rows
    * `:pills` — list of `%{label: _, severity: atom(), icon: _}` maps,
      each rendered via `status_pill/1`

  ## Example

      <.target_banner
        subject="Acme Holdings, a.s."
        subject_type="Corporate Due Diligence"
        meta={[
          %{label: "IČO", value: "12345678"},
          %{label: "Sector", value: "Industrial"},
          %{label: "Domicile", value: "CZ"}
        ]}
        pills={[
          %{label: "Flagged", severity: :high, icon: "hero-flag"},
          %{label: "Status Red", severity: :critical, icon: "hero-shield-exclamation"}
        ]}
      />
  """
  attr :subject, :string, required: true
  attr :subject_type, :string, default: nil
  attr :meta, :list, default: []
  attr :pills, :list, default: []
  attr :class, :string, default: ""

  @spec target_banner(map()) :: Phoenix.LiveView.Rendered.t()
  def target_banner(assigns) do
    ~H"""
    <section class={[
      "bg-white/[0.03] border border-white/5 rounded-lg shadow-sm p-5 mb-6",
      @class
    ]}>
      <div class="flex items-start justify-between gap-4 flex-wrap">
        <div class="flex-1 min-w-0">
          <div
            :if={@subject_type}
            class="text-[10px] font-bold uppercase tracking-widest text-gray-500 mb-1"
          >
            {@subject_type}
          </div>
          <h2 class="text-xl md:text-2xl font-bold text-white tracking-tight truncate">
            TARGET: {@subject}
          </h2>
          <div :if={@meta != []} class="flex flex-wrap items-center gap-3 mt-2">
            <div :for={m <- @meta} class="flex items-center gap-1.5 text-xs text-gray-400">
              <span class="uppercase tracking-wider text-gray-500">
                {Map.fetch!(m, :label)}
              </span>
              <span class="text-gray-200 font-medium">{Map.fetch!(m, :value)}</span>
            </div>
          </div>
        </div>
        <div :if={@pills != []} class="flex flex-wrap items-center gap-2 flex-shrink-0">
          <.status_pill
            :for={p <- @pills}
            label={Map.fetch!(p, :label)}
            severity={Map.get(p, :severity, :info)}
            icon={Map.get(p, :icon)}
          />
        </div>
      </div>
    </section>
    """
  end

  @doc """
  Small pill badge with a severity tint and optional leading heroicon.

  ## Example

      <.status_pill label="Flagged" severity={:high} icon="hero-flag" />
  """
  attr :label, :string, required: true
  attr :severity, :atom, default: :info
  attr :icon, :string, default: nil
  attr :class, :string, default: ""

  @spec status_pill(map()) :: Phoenix.LiveView.Rendered.t()
  def status_pill(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-semibold",
      severity_badge_class(@severity),
      @class
    ]}>
      <span :if={@icon} class={["h-3.5 w-3.5", @icon]} aria-hidden="true"></span>
      {@label}
    </span>
    """
  end
end
