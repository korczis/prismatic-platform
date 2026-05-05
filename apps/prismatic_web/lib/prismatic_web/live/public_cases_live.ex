defmodule PrismaticWeb.PublicCasesLive do
  @moduledoc """
  Public listing of DD case studies.

  Fully data-driven: scans `cases/*/manifest.json` (root-level) and renders cards
  from manifest data. No hardcoded case metadata in template.

  Add new case = drop `cases/<slug>/manifest.json` + `cases/<slug>/index.html`.
  Listing auto-renders on next mount (or LiveReload reload in dev).
  """
  use PrismaticWeb, :live_view

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "DD Case Studies — Live Investigations")
      |> assign(:cases, load_cases())

    {:ok, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, assign(socket, :cases, load_cases())}
  end

  # ============ DATA LOADING ============

  defp load_cases do
    cases_dir()
    |> Path.join("*/manifest.json")
    |> Path.wildcard()
    |> Enum.map(&load_manifest/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.filter(&dd_manifest?/1)
    |> Enum.sort_by(& &1["updated_at"], :desc)
  end

  # A DD manifest carries a case_id or subject — distinguishes it from PWA/web manifests
  defp dd_manifest?(m) when is_map(m) do
    Map.has_key?(m, "case_id") or Map.has_key?(m, "subject") or Map.has_key?(m, "verdict")
  end

  defp dd_manifest?(_), do: false

  # Read manifest.json AND assert it canonicalizes via PrismaticDd.CanonicalCase.
  # The raw JSON map (string keys) remains the data source for the template —
  # canonicalization here is a runtime schema gate that surfaces drift in logs
  # without forcing a template rewrite.
  defp load_manifest(path) do
    with {:ok, content} <- File.read(path),
         {:ok, data} <- Jason.decode(content) do
      assert_canonical(path, data)
      slug = path |> Path.dirname() |> Path.basename()
      Map.put(data, "_slug", slug)
    else
      err ->
        Logger.warning("PublicCasesLive: failed to load manifest #{path}: #{inspect(err)}")
        nil
    end
  end

  defp assert_canonical(path, data) do
    slug = path |> Path.dirname() |> Path.basename()

    case PrismaticDd.CanonicalCase.from_manifest(data, slug) do
      {:ok, canonical} ->
        case PrismaticDd.CanonicalCase.validate(canonical) do
          :ok ->
            :ok

          {:error, errors} ->
            Logger.warning("PublicCasesLive: manifest #{slug} canonical-validate failed: #{inspect(errors)}")
        end

      {:error, reason} ->
        Logger.warning("PublicCasesLive: manifest #{slug} canonicalize failed: #{inspect(reason)}")
    end
  end

  defp cases_dir do
    # Project root is 4 levels up from app priv/
    # apps/prismatic_web/_build/.../lib/prismatic_web → ../../../../../cases
    case File.cwd() do
      {:ok, cwd} ->
        if File.dir?(Path.join(cwd, "cases")) do
          Path.join(cwd, "cases")
        else
          Path.expand("../../../../cases", :code.priv_dir(:prismatic_web))
        end

      _ ->
        Path.expand("../../../../cases", :code.priv_dir(:prismatic_web))
    end
  end

  # ============ HELPERS for template ============

  defp display(case_data, key, default \\ nil) do
    get_in(case_data, ["display", key]) || Map.get(case_data, key) || default
  end

  defp risk_color("A"), do: "green"
  defp risk_color("B"), do: "emerald"
  defp risk_color("C"), do: "yellow"
  defp risk_color("D"), do: "orange"
  defp risk_color("F"), do: "red"
  defp risk_color(_), do: "gray"

  defp finding_count(case_data, kind) do
    case get_in(case_data, ["key_findings", kind]) do
      list when is_list(list) -> length(list)
      _ -> 0
    end
  end

  # ============ RENDER ============

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <!-- Hero -->
      <section class="py-16 lg:py-20 border-b border-white/5">
        <div class="max-w-screen-xl px-4 mx-auto">
          <div class="mb-8">
            <div class="inline-flex items-center gap-2 px-4 py-2 mb-6 text-xs font-bold tracking-widest text-emerald-400 bg-emerald-900/30 rounded-full uppercase border border-emerald-700/30">
              <svg aria-hidden="true" class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2"
                />
              </svg>
              Live Investigations · LiveView Dashboard
            </div>
            <h1 class="text-4xl md:text-6xl font-black text-white mb-6 tracking-tight">
              DD Case Studies
            </h1>
            <p class="text-lg text-gray-400 max-w-3xl leading-relaxed">
              Triple-checked due diligence cases with interactive dashboards, network analysis, and complete audit trails.
              <span class="text-emerald-400">100% data-driven from manifest.json — no hardcoded shit.</span>
            </p>
          </div>

          <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mt-10 max-w-4xl">
            <div class="px-4 py-3 bg-gray-800/50 rounded-lg border border-gray-700 text-center">
              <div class="text-2xl font-bold text-emerald-400">{length(@cases)}</div>
              <div class="text-xs text-gray-400 mt-1">Live Cases</div>
            </div>
            <div class="px-4 py-3 bg-gray-800/50 rounded-lg border border-gray-700 text-center">
              <div class="text-2xl font-bold text-emerald-400">
                {@cases |> Enum.map(&(display(&1, "entity_count") || 0)) |> Enum.sum()}
              </div>
              <div class="text-xs text-gray-400 mt-1">Total Entities</div>
            </div>
            <div class="px-4 py-3 bg-gray-800/50 rounded-lg border border-gray-700 text-center">
              <div class="text-2xl font-bold text-emerald-400">
                depth+{@cases |> Enum.map(&(display(&1, "graph_depth") || 0)) |> Enum.max(fn -> 0 end)}
              </div>
              <div class="text-xs text-gray-400 mt-1">Max Depth</div>
            </div>
            <div class="px-4 py-3 bg-gray-800/50 rounded-lg border border-gray-700 text-center">
              <div class="text-2xl font-bold text-purple-400">3×</div>
              <div class="text-xs text-gray-400 mt-1">Triple-Check</div>
            </div>
          </div>

          <button
            phx-click="refresh"
            class="mt-6 inline-flex items-center gap-2 px-3 py-1.5 text-xs text-gray-400 hover:text-white border border-gray-700 hover:border-gray-500 rounded-lg transition-colors"
          >
            <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              />
            </svg>
            Reload manifests
          </button>
        </div>
      </section>
      
    <!-- Cards -->
      <section class="py-12 lg:py-16">
        <div class="max-w-screen-xl px-4 mx-auto">
          <%= if Enum.empty?(@cases) do %>
            <div class="text-center py-16">
              <div class="text-6xl mb-4">📭</div>
              <p class="text-gray-400">No cases found in <code class="text-emerald-400">cases/*/manifest.json</code></p>
            </div>
          <% else %>
            <div class="grid gap-6 md:grid-cols-2 lg:grid-cols-3">
              <article
                :for={c <- @cases}
                class={"group flex flex-col bg-gray-800 rounded-xl border border-gray-700 hover:border-#{risk_color(display(c, "risk_grade"))}-700/50 transition-all duration-200 overflow-hidden"}
              >
                <a
                  href={"/cases/#{c["_slug"]}/#{display(c, "dashboard_path", "index.html")}"}
                  target="_blank"
                  rel="noopener"
                  class="flex flex-col flex-1 p-6"
                >
                  <div class="flex items-start justify-between mb-3">
                    <h3 class={"text-base font-semibold text-white group-hover:text-#{risk_color(display(c, "risk_grade"))}-400 transition-colors line-clamp-2 pr-2"}>
                      {display(c, "headline", c["title"])}
                    </h3>
                    <%= if grade = display(c, "risk_grade") do %>
                      <span class={"shrink-0 px-2 py-0.5 text-xs font-bold rounded bg-#{risk_color(grade)}-900/50 text-#{risk_color(grade)}-400"}>
                        Risk {grade}
                      </span>
                    <% end %>
                  </div>

                  <%= if name = get_in(c, ["subject", "name"]) do %>
                    <p class="text-sm text-gray-300 font-medium mb-1">{name}</p>
                  <% end %>
                  <%= if sidlo = get_in(c, ["subject", "sidlo"]) do %>
                    <p class="text-xs text-gray-500 mb-3">
                      📍 {sidlo}{if ico = get_in(c, ["subject", "ico"]), do: " · IČO #{ico}"}
                    </p>
                  <% end %>

                  <%= if tag = display(c, "tagline", c["context"]) do %>
                    <p class="text-sm text-gray-400 leading-relaxed line-clamp-3 mb-3">{tag}</p>
                  <% end %>

                  <div class="mt-auto flex flex-wrap gap-2 pt-3 border-t border-gray-700">
                    <%= if ec = display(c, "entity_count") do %>
                      <span class={"text-xs px-2 py-0.5 bg-gray-900/50 text-#{risk_color(display(c, "risk_grade"))}-400 rounded"}>
                        {ec} entities
                      </span>
                    <% end %>
                    <%= if gd = display(c, "graph_depth") do %>
                      <span class="text-xs px-2 py-0.5 bg-gray-900/50 text-blue-400 rounded">depth+{gd}</span>
                    <% end %>
                    <%= if vs = display(c, "verification_status") do %>
                      <span class="text-xs px-2 py-0.5 bg-gray-900/50 text-purple-400 rounded">{vs}</span>
                    <% end %>
                    <%= if ua = c["updated_at"] do %>
                      <span class="text-xs px-2 py-0.5 bg-gray-900/50 text-gray-500 rounded ml-auto">{ua}</span>
                    <% end %>
                  </div>

                  <div class={"mt-3 text-xs text-#{risk_color(display(c, "risk_grade"))}-400 font-semibold flex items-center gap-1"}>
                    Open Interactive Dashboard
                    <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14"
                      />
                    </svg>
                  </div>
                </a>

                <%= if c["deliverables"] do %>
                  <div class="px-6 py-3 bg-gray-900/40 border-t border-gray-700 text-xs space-y-1">
                    <%= if md = get_in(c, ["deliverables", "case_md"]) do %>
                      <a
                        href={"/cases/#{c["_slug"]}/#{md}"}
                        target="_blank"
                        rel="noopener"
                        class="block text-gray-400 hover:text-emerald-400"
                      >
                        📄 Full case report ({md})
                      </a>
                    <% end %>
                    <%= if reports = get_in(c, ["deliverables", "raw_reports"]) do %>
                      <details class="cursor-pointer">
                        <summary class="text-gray-400 hover:text-emerald-400">
                          📋 {length(reports)} raw reports
                        </summary>
                        <ul class="ml-4 mt-1 space-y-0.5">
                          <li :for={r <- reports}>
                            <a
                              href={"/cases/#{c["_slug"]}/#{r}"}
                              target="_blank"
                              rel="noopener"
                              class="text-gray-500 hover:text-emerald-300"
                            >
                              {r}
                            </a>
                          </li>
                        </ul>
                      </details>
                    <% end %>
                    <%= if tpls = get_in(c, ["deliverables", "comms_templates"]) do %>
                      <details class="cursor-pointer">
                        <summary class="text-gray-400 hover:text-emerald-400">
                          📨 {length(tpls)} comms templates
                        </summary>
                        <ul class="ml-4 mt-1 space-y-0.5">
                          <li :for={t <- tpls}>
                            <a
                              href={"/cases/#{c["_slug"]}/#{t}"}
                              target="_blank"
                              rel="noopener"
                              class="text-gray-500 hover:text-emerald-300"
                            >
                              {t}
                            </a>
                          </li>
                        </ul>
                      </details>
                    <% end %>
                  </div>
                <% end %>

                <%= if c["key_findings"] do %>
                  <div class="px-6 py-3 bg-gray-900/60 border-t border-gray-700 text-xs">
                    <%= if (n = finding_count(c, "positive")) > 0 do %>
                      <div class="text-green-400 font-semibold mb-1">✅ {n} positive signals</div>
                    <% end %>
                    <%= if (n = finding_count(c, "yellow_flags")) > 0 do %>
                      <div class="text-amber-400 font-semibold mb-1">⚠️ {n} yellow flags</div>
                    <% end %>
                    <%= if (n = finding_count(c, "red_flags_blocking")) > 0 do %>
                      <div class="text-red-400 font-semibold">🚨 {n} red flags (blocking)</div>
                    <% end %>
                  </div>
                <% end %>
              </article>
              
    <!-- Add-case ghost card -->
              <div class="flex flex-col p-6 bg-gray-800/40 rounded-xl border border-gray-700/50 border-dashed">
                <div class="flex items-center justify-center h-full text-center">
                  <div>
                    <div class="text-4xl mb-2">🔮</div>
                    <p class="text-sm text-gray-400">Drop new case</p>
                    <p class="text-xs text-gray-600 mt-1">
                      <code>cases/&lt;slug&gt;/manifest.json</code> + <code>index.html</code>
                    </p>
                    <p class="text-xs text-gray-600 mt-1">→ auto-rendered, no template edits</p>
                  </div>
                </div>
              </div>
            </div>
          <% end %>

          <div class="mt-12 text-center text-xs text-gray-500">
            <p>
              Loaded from <code class="text-gray-400">{length(@cases)} manifest.json file(s)</code>
              · Each case is its own self-contained dashboard at
              <code class="text-gray-400">/cases/&lt;slug&gt;/index.html</code>
            </p>
          </div>
        </div>
      </section>
    </div>
    """
  end
end
