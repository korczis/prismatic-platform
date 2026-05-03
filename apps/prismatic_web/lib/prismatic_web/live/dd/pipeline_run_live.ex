defmodule PrismaticWeb.DD.PipelineRunLive do
  @moduledoc """
  End-to-end Due Diligence pipeline runner.

  This LiveView is intentionally thin: it collects input, hands it to
  the canonical decision pipeline via `Prismatic.DecisionPipeline.run/1`,
  and renders the structured result. It performs no signal collection,
  scoring, or domain logic locally.

  Route: `/hub/dd/pipeline-run`
  """

  # OTEL:NO_LOGGING_OK - UI display LiveView; pipeline emits its own telemetry
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.AsyncResult
  alias Prismatic.DecisionPipeline

  @initial_form %{
    "subject" => "",
    "subject_type" => "unknown",
    "jurisdiction" => "CZ",
    "depth" => "standard"
  }

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Due Diligence Pipeline")
     |> assign(:form, to_form(@initial_form, as: :dd))
     |> assign(:dd_loading, false)
     |> assign(:dd_async, AsyncResult.ok(nil))
     |> assign(:dd_error, nil)}
  end

  @impl true
  def handle_event("validate", %{"dd" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :dd))}
  end

  def handle_event("run", %{"dd" => params}, socket) do
    case build_input(params) do
      {:ok, input} ->
        socket =
          socket
          |> assign(:dd_loading, true)
          |> assign(:dd_error, nil)
          |> assign(:dd_async, AsyncResult.loading())
          |> start_async(:run_due_diligence, fn -> DecisionPipeline.run(input) end)

        {:noreply, socket}

      {:error, message} ->
        {:noreply,
         socket
         |> assign(:dd_loading, false)
         |> assign(:dd_error, %{code: :invalid_input, message: message, details: %{}})}
    end
  end

  def handle_event("reset", _params, socket) do
    {:noreply,
     socket
     |> assign(:form, to_form(@initial_form, as: :dd))
     |> assign(:dd_loading, false)
     |> assign(:dd_async, AsyncResult.ok(nil))
     |> assign(:dd_error, nil)}
  end

  @impl true
  def handle_async(:run_due_diligence, {:ok, {:ok, report}}, socket) do
    {:noreply,
     socket
     |> assign(:dd_loading, false)
     |> assign(:dd_error, nil)
     |> assign(:dd_async, AsyncResult.ok(report))}
  end

  def handle_async(:run_due_diligence, {:ok, {:error, error}}, socket) do
    {:noreply,
     socket
     |> assign(:dd_loading, false)
     |> assign(:dd_async, AsyncResult.ok(nil))
     |> assign(:dd_error, error)}
  end

  def handle_async(:run_due_diligence, {:exit, reason}, socket) do
    {:noreply,
     socket
     |> assign(:dd_loading, false)
     |> assign(:dd_async, AsyncResult.ok(nil))
     |> assign(:dd_error, %{
       code: :pipeline_crash,
       message: "Pipeline neočekávaně skončil",
       details: %{reason: inspect(reason)}
     })}
  end

  defp build_input(%{"subject" => subject} = params) do
    case String.trim(subject || "") do
      "" ->
        {:error, "Subjekt je povinný"}

      trimmed ->
        {:ok,
         %{
           subject: trimmed,
           subject_type: parse_atom(params["subject_type"], :unknown),
           context: %{
             jurisdiction: blank_to_nil(params["jurisdiction"]),
             language: "cs"
           },
           options: %{
             depth: parse_atom(params["depth"], :standard),
             sources: [:internal, :osint],
             timeout_ms: 30_000
           }
         }}
    end
  end

  defp build_input(_), do: {:error, "Subjekt je povinný"}

  defp parse_atom(value, default) when is_binary(value) do
    case value do
      "" -> default
      "company" -> :company
      "person" -> :person
      "unknown" -> :unknown
      "basic" -> :basic
      "standard" -> :standard
      "deep" -> :deep
      _ -> default
    end
  end

  defp parse_atom(_, default), do: default

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value) when is_binary(value), do: value

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-gray-100">
      <div class="mx-auto max-w-6xl px-4 py-8 sm:px-6 lg:px-8">
        <.header>
          <:subtitle>Spustit strukturované Due Diligence vyhodnocení přes kanonický pipeline.</:subtitle>
          Due Diligence – pipeline
        </.header>

        <section class="mt-8 rounded-lg border border-white/10 bg-white/[0.03] p-6">
          <.simple_form
            for={@form}
            id="dd-pipeline-form"
            phx-change="validate"
            phx-submit="run"
          >
            <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <.input
                field={@form[:subject]}
                type="text"
                label="Subjekt"
                placeholder="Acme s.r.o."
                required
                phx-debounce="200"
              />
              <.input
                field={@form[:subject_type]}
                type="select"
                label="Typ subjektu"
                options={[
                  {"Automaticky", "unknown"},
                  {"Společnost", "company"},
                  {"Osoba", "person"}
                ]}
              />
              <.input
                field={@form[:jurisdiction]}
                type="text"
                label="Jurisdikce"
                placeholder="CZ"
              />
              <.input
                field={@form[:depth]}
                type="select"
                label="Hloubka"
                options={[
                  {"Základní", "basic"},
                  {"Standardní", "standard"},
                  {"Hluboká", "deep"}
                ]}
              />
            </div>
            <:actions>
              <.button type="submit" disabled={@dd_loading} phx-disable-with="Probíhá…">
                {if @dd_loading, do: "Probíhá due diligence…", else: "Spustit due diligence"}
              </.button>
              <.button type="button" phx-click="reset" class="ml-2 bg-gray-700 hover:bg-gray-600">
                Reset
              </.button>
            </:actions>
          </.simple_form>
        </section>

        <section
          :if={@dd_loading}
          class="mt-6 rounded-lg border border-indigo-500/30 bg-indigo-500/5 p-4"
          data-test="dd-loading"
          role="status"
          aria-live="polite"
        >
          <div class="flex items-center gap-3">
            <div class="h-2 w-2 animate-pulse rounded-full bg-indigo-400" aria-hidden="true"></div>
            <p class="text-sm text-indigo-200">
              Probíhá due diligence pro <span class="font-semibold">{@form[:subject].value}</span>…
            </p>
          </div>
        </section>

        <section
          :if={@dd_error}
          class="mt-6 rounded-lg border border-red-500/40 bg-red-500/10 p-4"
          data-test="dd-error"
          role="alert"
          aria-live="assertive"
        >
          <h3 class="text-base font-semibold text-red-200">Chyba pipelinu</h3>
          <p class="mt-1 text-sm text-red-100">{@dd_error.message}</p>
          <p class="mt-2 text-xs text-red-200/70">kód: {@dd_error.code}</p>
        </section>

        <%= if report = @dd_async.result do %>
          <section
            class="mt-6 space-y-6"
            data-test="dd-result"
            aria-live="polite"
            aria-label="Výsledek due diligence"
          >
            <.report_summary report={report} />
            <.report_findings report={report} />
            <.report_signals signals={report.signals} />
            <.report_sources sources={report.sources} />
            <.report_flags flags={report.flags} />
            <.report_reasoning reasoning={report.reasoning} />
          </section>
        <% end %>
      </div>
    </div>
    """
  end

  attr :report, :map, required: true

  defp report_summary(assigns) do
    ~H"""
    <div class="rounded-lg border border-white/10 bg-white/[0.03] p-6">
      <div class="flex flex-wrap items-start justify-between gap-4">
        <div class="min-w-0">
          <h2 class="text-lg font-semibold text-white">{@report.summary.headline}</h2>
          <p class="mt-2 text-sm text-gray-300">{@report.summary.executive_summary}</p>
        </div>
        <div class="flex flex-wrap gap-2">
          <span class={status_class(@report.status)} data-test="dd-status">
            {status_label(@report.status)}
          </span>
          <span class={risk_class(@report.risk.level)} data-test="dd-risk">
            Riziko: {@report.risk.level} ({Float.round(@report.risk.score, 2)})
          </span>
          <span class={confidence_class(@report.confidence.level)} data-test="dd-confidence">
            Spolehlivost: {@report.confidence.level} ({Float.round(@report.confidence.score, 2)})
          </span>
        </div>
      </div>
      <dl class="mt-4 grid grid-cols-2 gap-2 text-xs text-gray-400 sm:grid-cols-4">
        <div>
          <dt class="font-medium text-gray-500">ID běhu</dt>
          <dd class="font-mono">{@report.id}</dd>
        </div>
        <div>
          <dt class="font-medium text-gray-500">Typ subjektu</dt>
          <dd>{@report.subject_type}</dd>
        </div>
        <div>
          <dt class="font-medium text-gray-500">Trvání</dt>
          <dd>{@report.duration_ms} ms</dd>
        </div>
        <div>
          <dt class="font-medium text-gray-500">Spuštěno</dt>
          <dd>{Calendar.strftime(@report.started_at, "%H:%M:%S")}</dd>
        </div>
      </dl>
    </div>
    """
  end

  attr :report, :map, required: true

  defp report_findings(assigns) do
    ~H"""
    <div class="rounded-lg border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-base font-semibold text-white">Klíčová zjištění</h3>
      <ul :if={@report.summary.key_findings != []} class="mt-3 list-disc space-y-1 pl-5 text-sm text-gray-300">
        <li :for={finding <- @report.summary.key_findings}>{finding}</li>
      </ul>
      <p :if={@report.summary.key_findings == []} class="mt-3 text-sm text-gray-400">Žádná zjištění.</p>
    </div>
    """
  end

  attr :signals, :list, required: true

  defp report_signals(assigns) do
    ~H"""
    <div class="rounded-lg border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-base font-semibold text-white" id="dd-signals-heading">Signály</h3>
      <div :if={@signals == []} class="mt-3 text-sm text-gray-400">Žádné signály.</div>
      <div :if={@signals != []} class="mt-3 overflow-x-auto">
        <table
          class="min-w-full divide-y divide-white/10 text-sm"
          aria-labelledby="dd-signals-heading"
        >
          <thead class="text-xs uppercase tracking-wide text-gray-400">
            <tr>
              <th class="px-3 py-2 text-left font-medium">Popis</th>
              <th class="px-3 py-2 text-left font-medium">Zdroj</th>
              <th class="px-3 py-2 text-right font-medium">Spolehlivost</th>
              <th class="px-3 py-2 text-left font-medium">Příznaky</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-white/5">
            <tr :for={signal <- @signals}>
              <td class="px-3 py-2 text-gray-100">{signal.label}</td>
              <td class="px-3 py-2 text-gray-300">{signal.source}</td>
              <td class="px-3 py-2 text-right text-gray-300">{Float.round(signal.confidence * 1.0, 2)}</td>
              <td class="px-3 py-2 text-gray-400 text-xs">{Enum.map_join(signal.flags, ", ", &Atom.to_string/1)}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  attr :sources, :list, required: true

  defp report_sources(assigns) do
    ~H"""
    <div class="rounded-lg border border-white/10 bg-white/[0.03] p-6">
      <h3 class="text-base font-semibold text-white">Zdroje</h3>
      <div :if={@sources == []} class="mt-3 text-sm text-gray-400">Žádné zdroje nekontaktovány.</div>
      <ul :if={@sources != []} class="mt-3 grid grid-cols-1 gap-2 sm:grid-cols-2">
        <li :for={source <- @sources} class="rounded border border-white/10 bg-gray-900/40 p-3 text-sm">
          <div class="flex items-center justify-between">
            <span class="font-medium text-gray-100">{source.name}</span>
            <span class={source_status_class(source.status)}>{source.status}</span>
          </div>
          <p class="mt-1 text-xs text-gray-400">typ: {source.type} · důkazy: {source.evidence_count}</p>
        </li>
      </ul>
    </div>
    """
  end

  attr :flags, :list, required: true

  defp report_flags(assigns) do
    ~H"""
    <div :if={@flags != []} class="rounded-lg border border-white/10 bg-white/[0.03] p-6" data-test="dd-flags">
      <h3 class="text-base font-semibold text-white">Příznaky</h3>
      <ul class="mt-3 space-y-1 text-sm">
        <li :for={flag <- @flags} class="flex items-start gap-2">
          <span class={flag_severity_class(flag.severity)}>{flag.severity}</span>
          <span class="text-gray-300">{flag.message}</span>
          <span class="text-gray-500 text-xs">[{flag.code}]</span>
        </li>
      </ul>
    </div>
    """
  end

  attr :reasoning, :list, required: true

  defp report_reasoning(assigns) do
    ~H"""
    <details :if={@reasoning != []} class="rounded-lg border border-white/10 bg-white/[0.03] p-6">
      <summary class="cursor-pointer text-base font-semibold text-white">Stopa uvažování</summary>
      <ol class="mt-3 space-y-2 text-sm">
        <li :for={entry <- @reasoning} class="border-l-2 border-indigo-500/40 pl-3">
          <p class="text-gray-200">{entry.conclusion}</p>
          <p class="text-xs text-gray-500">fáze: {entry.stage} · spolehlivost: {Float.round(entry.confidence * 1.0, 2)}</p>
        </li>
      </ol>
    </details>
    """
  end

  defp status_label(:completed), do: "Dokončeno"
  defp status_label(:degraded), do: "Omezeno"
  defp status_label(:failed), do: "Selhalo"
  defp status_label(other), do: to_string(other)

  defp status_class(:completed),
    do: "inline-flex rounded-full bg-emerald-500/15 px-3 py-1 text-xs font-medium text-emerald-300"

  defp status_class(:degraded),
    do: "inline-flex rounded-full bg-amber-500/15 px-3 py-1 text-xs font-medium text-amber-300"

  defp status_class(:failed), do: "inline-flex rounded-full bg-red-500/15 px-3 py-1 text-xs font-medium text-red-300"

  defp status_class(_), do: "inline-flex rounded-full bg-gray-700 px-3 py-1 text-xs font-medium text-gray-300"

  defp risk_class(:critical), do: "inline-flex rounded-full bg-red-500/15 px-3 py-1 text-xs font-medium text-red-300"

  defp risk_class(:high), do: "inline-flex rounded-full bg-orange-500/15 px-3 py-1 text-xs font-medium text-orange-300"

  defp risk_class(:medium),
    do: "inline-flex rounded-full bg-yellow-500/15 px-3 py-1 text-xs font-medium text-yellow-300"

  defp risk_class(:low), do: "inline-flex rounded-full bg-emerald-500/15 px-3 py-1 text-xs font-medium text-emerald-300"

  defp risk_class(_), do: "inline-flex rounded-full bg-gray-700 px-3 py-1 text-xs font-medium text-gray-300"

  defp confidence_class(:high),
    do: "inline-flex rounded-full bg-emerald-500/15 px-3 py-1 text-xs font-medium text-emerald-300"

  defp confidence_class(:medium),
    do: "inline-flex rounded-full bg-amber-500/15 px-3 py-1 text-xs font-medium text-amber-300"

  defp confidence_class(_), do: "inline-flex rounded-full bg-gray-700 px-3 py-1 text-xs font-medium text-gray-300"

  defp source_status_class(:ok), do: "rounded bg-emerald-500/15 px-2 py-0.5 text-xs text-emerald-300"

  defp source_status_class(:skipped), do: "rounded bg-gray-600/40 px-2 py-0.5 text-xs text-gray-300"

  defp source_status_class(:unavailable), do: "rounded bg-amber-500/15 px-2 py-0.5 text-xs text-amber-300"

  defp source_status_class(:error), do: "rounded bg-red-500/15 px-2 py-0.5 text-xs text-red-300"

  defp source_status_class(_), do: "rounded bg-gray-700 px-2 py-0.5 text-xs text-gray-300"

  defp flag_severity_class(:critical), do: "rounded bg-red-500/20 px-2 py-0.5 text-xs font-semibold text-red-200"

  defp flag_severity_class(:error), do: "rounded bg-red-500/15 px-2 py-0.5 text-xs font-semibold text-red-300"

  defp flag_severity_class(:warning), do: "rounded bg-amber-500/15 px-2 py-0.5 text-xs font-semibold text-amber-300"

  defp flag_severity_class(_), do: "rounded bg-sky-500/15 px-2 py-0.5 text-xs font-semibold text-sky-300"
end
