defmodule PrismaticWeb.PromptLibraryResultLive do
  @moduledoc """
  Prompt Library Result LiveView - shareable prompt run result page.

  Route: /prompts/:prompt_id/runs/:run_id

  Features:
  - Displays saved prompt run result
  - Shows prompt metadata (title, slug, variables used)
  - Full rendered response
  - Execution metrics (tokens, latency, provider, model)
  - Timestamp
  - Link back to prompt + "Run Again" button
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Prompts.PromptRun
  alias Prismatic.Repo

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(%{"prompt_id" => prompt_id, "run_id" => run_id}, _session, socket) do
    case load_run(run_id) do
      {:ok, run} ->
        socket =
          socket
          |> assign(:page_title, "Result: #{run.prompt_name || "Prompt Run"}")
          |> assign(:current_page, :prompt_library)
          |> assign(:prompt_id, prompt_id)
          |> assign(:run, run)
          |> assign(:not_found, false)

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> assign(:page_title, "Result Not Found")
          |> assign(:current_page, :prompt_library)
          |> assign(:prompt_id, prompt_id)
          |> assign(:run, nil)
          |> assign(:not_found, true)

        {:ok, socket}
    end
  end

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <%!-- Breadcrumb --%>
      <div class="mb-6 flex items-center gap-2 text-sm text-gray-500">
        <.link navigate={~p"/hub/prompts"} class="hover:text-indigo-400 transition-colors">
          Prompt Library
        </.link>
        <.icon name="hero-chevron-right" class="w-3 h-3" />
        <span class="text-indigo-400">Result</span>
      </div>

      <%= if @not_found do %>
        <div class="text-center py-16">
          <div class="mx-auto w-16 h-16 rounded-full bg-white/[0.03] flex items-center justify-center mb-4">
            <.icon name="hero-document-magnifying-glass" class="w-8 h-8 text-gray-600" />
          </div>
          <h3 class="text-lg font-medium text-gray-300 mb-2">Result not found</h3>
          <p class="text-sm text-gray-500 max-w-md mx-auto mb-4">
            The prompt run result could not be found. It may have been deleted or the ID is invalid.
          </p>
          <.link navigate={~p"/hub/prompts"} class="text-sm text-indigo-400 hover:text-indigo-300">
            Back to Prompt Library
          </.link>
        </div>
      <% else %>
        <div class="max-w-4xl mx-auto">
          <%!-- Header --%>
          <div class="mb-6">
            <div class="flex items-start justify-between">
              <div>
                <h1 class="text-2xl font-bold text-white mb-1">{@run.prompt_name || "Prompt Run"}</h1>
                <p class="text-sm text-gray-400">
                  Run ID: <span class="font-mono text-gray-500">{@run.id}</span>
                </p>
              </div>
              <div class="flex items-center gap-2">
                <span class={["px-2.5 py-1 text-xs font-medium rounded-full", status_css(@run.status)]}>
                  {String.capitalize(@run.status)}
                </span>
              </div>
            </div>
          </div>

          <%!-- Metrics Bar --%>
          <div class="mb-6 p-4 rounded-lg border border-white/10 bg-white/[0.02] flex flex-wrap gap-6">
            <div>
              <p class="text-xs text-gray-500 mb-0.5">Status</p>
              <p class={["text-sm font-medium", if(@run.status == "ok", do: "text-green-400", else: "text-yellow-400")]}>
                {String.capitalize(@run.status)}
              </p>
            </div>
            <div>
              <p class="text-xs text-gray-500 mb-0.5">Latency</p>
              <p class="text-sm font-medium text-white">{@run.latency_ms || 0}ms</p>
            </div>
            <div>
              <p class="text-xs text-gray-500 mb-0.5">Input Tokens</p>
              <p class="text-sm font-medium text-white">{@run.tokens_in || 0}</p>
            </div>
            <div>
              <p class="text-xs text-gray-500 mb-0.5">Output Tokens</p>
              <p class="text-sm font-medium text-white">{@run.tokens_out || 0}</p>
            </div>
            <div>
              <p class="text-xs text-gray-500 mb-0.5">Started</p>
              <p class="text-sm font-medium text-white">{format_datetime(@run.started_at)}</p>
            </div>
            <%= if @run.finished_at do %>
              <div>
                <p class="text-xs text-gray-500 mb-0.5">Finished</p>
                <p class="text-sm font-medium text-white">{format_datetime(@run.finished_at)}</p>
              </div>
            <% end %>
          </div>

          <%!-- Variables Used --%>
          <%= if is_map(@run.params_used) and map_size(@run.params_used) > 0 do %>
            <div class="mb-6 p-4 rounded-lg border border-white/10 bg-white/[0.02]">
              <h3 class="text-sm font-semibold text-white mb-3">Variables Used</h3>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <%= for {key, value} <- @run.params_used do %>
                  <div class="flex items-start gap-2">
                    <span class="px-2 py-0.5 text-xs bg-purple-500/10 text-purple-400 rounded font-mono shrink-0">
                      &lbrace;&lbrace;#{key}&rbrace;&rbrace;
                    </span>
                    <span class="text-sm text-gray-300 break-all">{value}</span>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>

          <%!-- Response Output --%>
          <div class="mb-6 p-5 rounded-lg border border-white/10 bg-white/[0.02]">
            <h3 class="text-sm font-semibold text-white mb-3">Response</h3>
            <div class="p-4 bg-gray-900/50 rounded-lg border border-white/5">
              <pre class="text-sm text-gray-200 whitespace-pre-wrap font-mono">{@run.result || "(no output)"}</pre>
            </div>
          </div>

          <%!-- Resolved Prompt --%>
          <%= if @run.resolved_prompt do %>
            <details class="mb-6 rounded-lg border border-white/10 bg-white/[0.02]">
              <summary class="p-4 text-sm font-semibold text-white cursor-pointer hover:text-indigo-300 transition-colors">
                Resolved Prompt
              </summary>
              <div class="px-5 pb-5">
                <pre class="text-xs text-gray-400 whitespace-pre-wrap font-mono max-h-64 overflow-y-auto">{@run.resolved_prompt}</pre>
              </div>
            </details>
          <% end %>

          <%!-- Actions --%>
          <div class="flex gap-3">
            <.link
              navigate={~p"/hub/prompts"}
              class="px-4 py-2 text-sm font-medium text-gray-400 hover:text-white border border-white/10 rounded-lg transition-colors"
            >
              Back to Library
            </.link>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private
  # ---------------------------------------------------------------------------

  @spec load_run(String.t()) :: {:ok, PromptRun.t()} | {:error, :not_found}
  defp load_run(run_id) do
    case Repo.get(PromptRun, run_id) do
      nil -> {:error, :not_found}
      run -> {:ok, run}
    end
  rescue
    _ -> {:error, :not_found}
  end

  @spec format_datetime(DateTime.t() | NaiveDateTime.t() | nil) :: String.t()
  defp format_datetime(nil), do: "--"
  defp format_datetime(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  defp format_datetime(%NaiveDateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")

  @spec status_css(String.t()) :: String.t()
  defp status_css("ok"), do: "bg-green-500/20 text-green-300"
  defp status_css("running"), do: "bg-blue-500/20 text-blue-300"
  defp status_css("error"), do: "bg-red-500/20 text-red-300"
  defp status_css("canceled"), do: "bg-gray-500/20 text-gray-300"
  defp status_css(_), do: "bg-gray-500/20 text-gray-300"
end
