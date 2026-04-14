defmodule PrismaticWeb.Components.DD.NbsReport.Core do
  @moduledoc """
  Core NBS report components: shell wrapper, header bar, and subject banner.

  These are the structural components that frame every NBS report page.
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.NbsReport.Helpers
  import PrismaticWeb.Components.Flowbite.CircularProgress, only: [circular_progress: 1]

  # ---------------------------------------------------------------------------
  # nbs_report_shell
  # ---------------------------------------------------------------------------

  @doc """
  Full-page dark wrapper for the NBS report.

  Sets `bg-gray-950` background, max-width, and padding.

  ## Examples

      <.nbs_report_shell>
        <.nbs_header title="DD REPORT" score={75} confidence={88} />
      </.nbs_report_shell>
  """
  attr :class, :string, default: ""
  slot :inner_block, required: true

  @spec nbs_report_shell(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_report_shell(assigns) do
    ~H"""
    <div class={[
      "bg-gray-950 min-h-screen text-white antialiased",
      @class
    ]}>
      <div class="mx-auto max-w-5xl px-4 py-6 sm:px-6 lg:px-8">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_header
  # ---------------------------------------------------------------------------

  @doc """
  Report header bar with title and two score badges (overall + confidence).

  ## Attributes

  - `title` - Report title (default: "NO BULLSHIT REPORT")
  - `subtitle` - Optional subtitle line
  - `score` - Overall score 0-100 (higher = cleaner)
  - `confidence` - Confidence 0-100

  ## Examples

      <.nbs_header title="CORPORATE DD" score={82} confidence={91} />
  """
  attr :title, :string, default: "NO BULLSHIT REPORT"
  attr :score, :integer, required: true
  attr :confidence, :integer, required: true
  attr :subtitle, :string, default: nil

  @spec nbs_header(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_header(assigns) do
    ~H"""
    <div class="mb-6 border-b-2 border-red-600 pb-4">
      <div class="flex items-center justify-between">
        <div class="flex items-center gap-3">
          <div class="flex h-10 w-10 items-center justify-center rounded-full bg-red-600">
            <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5 text-white" viewBox="0 0 20 20" fill="currentColor">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <div>
            <h1 class="text-lg font-black uppercase tracking-wider text-white sm:text-xl">
              {@title}
            </h1>
            <p :if={@subtitle} class="text-xs uppercase tracking-widest text-gray-500">
              {@subtitle}
            </p>
          </div>
        </div>
        <div class="flex items-center gap-4">
          <.score_badge value={@score} label="SCORE" />
          <.score_badge value={@confidence} label="CONF" />
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_subject
  # ---------------------------------------------------------------------------

  @doc """
  Subject identification banner with name, type, category tags, and optional gauge.

  ## Attributes

  - `subject` - Subject name (required)
  - `type` - Subject type: company, person, asset, deal, domain
  - `categories` - List of `%{label: String.t(), covered: boolean()}`
  - `overall_pct` - Overall percentage for circular gauge

  ## Examples

      <.nbs_subject
        subject="Navigara s.r.o."
        type="company"
        categories={[%{label: "Legal", covered: true}]}
        overall_pct={72}
      />
  """
  attr :subject, :string, required: true
  attr :type, :string, default: "company"
  attr :categories, :list, default: []
  attr :overall_pct, :integer, default: nil

  @spec nbs_subject(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_subject(assigns) do
    assigns = assign(assigns, :type_label, subject_type_label(assigns.type))

    ~H"""
    <div class="mb-6 rounded-lg border border-gray-800 bg-gray-900 p-5">
      <div class="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div class="flex-1">
          <p class="mb-1 text-xs font-semibold uppercase tracking-widest text-red-500">
            {@type_label}
          </p>
          <h2 class="text-2xl font-black uppercase tracking-wide text-white sm:text-3xl">
            {@subject}
          </h2>
          <div :if={@categories != []} class="mt-3 flex flex-wrap gap-2">
            <span
              :for={cat <- @categories}
              class={[
                "inline-flex items-center gap-1 rounded px-2 py-0.5 text-xs font-medium uppercase tracking-wider",
                if(cat.covered,
                  do: "bg-green-900/50 text-green-400 border border-green-800",
                  else: "bg-gray-800 text-gray-500 border border-gray-700"
                )
              ]}
            >
              <svg
                :if={cat.covered}
                xmlns="http://www.w3.org/2000/svg"
                class="h-3 w-3"
                viewBox="0 0 20 20"
                fill="currentColor"
              >
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              {cat.label}
            </span>
          </div>
        </div>
        <div :if={@overall_pct} class="flex-shrink-0">
          <.circular_progress value={@overall_pct} size="lg" color="red" label="OVERALL" />
        </div>
      </div>
    </div>
    """
  end
end
