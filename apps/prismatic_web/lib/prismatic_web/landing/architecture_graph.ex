# TACH:INTEGRATION_OK - Built from mix.exs sources at startup, exercised via landing LV
# OTEL:NO_LOGGING_OK - Static metadata aggregator, no business-logic telemetry
# ZERO:BOUNDARY - File reads guarded; failures yield an empty graph rather than crash
defmodule PrismaticWeb.Landing.ArchitectureGraph do
  @moduledoc """
  Real-platform dependency graph for the landing-page architecture section.

  Reads every `apps/*/mix.exs` in the umbrella, extracts the `prismatic_*`
  in-umbrella dependency declarations, and produces a `{nodes, edges,
  categories}` map suitable for D3 force-graph rendering. Every node is
  a real OTP application; every edge is a real `mix.exs` dependency.
  Nothing aspirational, nothing curated.

  ## Output shape

      %{
        nodes: [
          %{id: "prismatic_kernel", category: "kernel", size: 47, files: 47},
          %{id: "prismatic_web",    category: "web",    size: 312, files: 312},
          ...
        ],
        edges: [
          %{source: "prismatic_web", target: "prismatic_kernel"},
          ...
        ],
        categories: [
          %{id: "kernel", color: "#ef4444", label: "Kernel"},
          %{id: "storage", color: "#6366f1", label: "Storage"},
          ...
        ],
        stats: %{node_count: 92, edge_count: 247, generated_at: "2026-05-05T19:00:00Z"}
      }

  Generation is best-effort and pure: walks the filesystem, parses
  mix.exs as text, returns an empty graph on any IO/parse failure so
  the landing page never blanks.
  """

  @apps_dir Path.expand("../../../../../apps", __DIR__)

  @category_rules [
    {"kernel", ~r/^prismatic_kernel$|^prismatic_supervisor$|^prismatic_meta_registry$/, "#ef4444", "Kernel"},
    {"storage", ~r/^prismatic_storage/, "#6366f1", "Storage"},
    {"intelligence",
     ~r/^prismatic_intelligence|^prismatic_nabla|^prismatic_deduction|^prismatic_logic_prolog|^prismatic_lean|^prismatic_3nl|^prismatic_monte_carlo|^prismatic_bifurcation|^prismatic_mycelial_nx|^prismatic_patterns/,
     "#a855f7", "Intelligence"},
    {"osint",
     ~r/^prismatic_osint|^prismatic_visitor_intelligence|^prismatic_perimeter|^prismatic_hawkeye|^prismatic_czech|^prismatic_isds|^prismatic_compliance/,
     "#22c55e", "OSINT & Compliance"},
    {"web", ~r/_web$|^sparkline$/, "#06b6d4", "Web"},
    {"agents",
     ~r/^prismatic_agents|^prismatic_claude|^prismatic_mcp|^prismatic_ollama|^prismatic_blackboard|^prismatic_browser|^app_ide/,
     "#f59e0b", "Agents & LLM"},
    {"safety",
     ~r/^prismatic_safety|^prismatic_quality_intelligence|^prismatic_quantum_security|^app_ai|^ai_compliance_audit|^ai_drift|^prismatic_ai_alignment_core|^prismatic_resilience|^prismatic_audit/,
     "#dc2626", "Safety & Audit"},
    {"runtime",
     ~r/^prismatic$|^prismatic_core|^prismatic_telemetry|^prismatic_health|^prismatic_system|^prismatic_tooling|^prismatic_credo/,
     "#94a3b8", "Runtime & Tooling"},
    {"domain", ~r/.*/, "#64748b", "Domain Apps"}
  ]

  @doc """
  Builds the dependency graph. Returns the `%{nodes, edges, categories,
  stats}` map. Caches on first call via `:persistent_term` so the
  ~50 mix.exs reads only happen once per release boot.
  """
  @spec build() :: map()
  def build do
    case :persistent_term.get({__MODULE__, :graph}, :miss) do
      :miss ->
        graph = build_uncached()
        :persistent_term.put({__MODULE__, :graph}, graph)
        graph

      cached ->
        cached
    end
  end

  @doc """
  Forces a fresh rebuild (development only — useful from IEx after
  adding a new umbrella app).
  """
  @spec rebuild() :: map()
  def rebuild do
    :persistent_term.erase({__MODULE__, :graph})
    build()
  end

  defp build_uncached do
    apps = list_apps()
    raw_nodes = Enum.map(apps, &build_node/1)
    valid_ids = MapSet.new(raw_nodes, & &1.id)
    edges = build_edges(apps, valid_ids)
    nodes = annotate_with_degree(raw_nodes, edges)
    categories = active_categories(nodes)

    %{
      nodes: nodes,
      edges: edges,
      categories: categories,
      stats: %{
        node_count: length(nodes),
        edge_count: length(edges),
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
  rescue
    # ZERO:RESCUE_OK — landing graph builder; an empty result is the
    # documented degraded mode for missing/malformed source data and
    # must never crash the public landing page render.
    _ ->
      %{nodes: [], edges: [], categories: [], stats: %{node_count: 0, edge_count: 0}}
  end

  # Node `size` = degree (in + out edges). Fast and meaningful for a
  # dependency graph: the most-depended-on apps (kernel, storage_core,
  # telemetry) become the visual anchors. Replaces a recursive
  # source-file count that was O(N×M) over filesystem syscalls and
  # blocked the LiveView mount on cold-cache requests.
  defp annotate_with_degree(nodes, edges) do
    degree =
      Enum.reduce(edges, %{}, fn %{source: s, target: t}, acc ->
        acc
        |> Map.update(s, 1, &(&1 + 1))
        |> Map.update(t, 1, &(&1 + 1))
      end)

    Enum.map(nodes, fn n ->
      d = Map.get(degree, n.id, 0)
      Map.merge(n, %{size: d, degree: d})
    end)
  end

  defp list_apps do
    case File.ls(@apps_dir) do
      {:ok, entries} ->
        entries
        |> Enum.filter(fn e ->
          File.dir?(Path.join(@apps_dir, e)) and
            File.regular?(Path.join([@apps_dir, e, "mix.exs"]))
        end)
        |> Enum.sort()

      _ ->
        []
    end
  end

  defp build_node(app) do
    {category, color} = classify(app)

    %{
      id: app,
      label: humanize(app),
      category: category,
      color: color,
      # `size` is filled in by `annotate_with_degree/2` once edges are built.
      size: 0,
      files: 0
    }
  end

  defp build_edges(apps, valid_ids) do
    apps
    |> Enum.flat_map(fn app ->
      app
      |> umbrella_deps()
      |> Enum.filter(&MapSet.member?(valid_ids, &1))
      |> Enum.reject(&(&1 == app))
      |> Enum.map(&%{source: app, target: &1})
    end)
    |> Enum.uniq_by(fn %{source: s, target: t} -> {s, t} end)
  end

  # Reads `apps/<app>/mix.exs` and extracts every `prismatic_*` or `app_*`
  # token referenced as a Mix dependency. Pure regex over text so we
  # avoid `Code.eval_file/1` on every umbrella app at boot.
  defp umbrella_deps(app) do
    path = Path.join([@apps_dir, app, "mix.exs"])

    case File.read(path) do
      {:ok, contents} ->
        contents
        |> extract_deps_section()
        |> extract_dep_atoms()
        |> Enum.uniq()

      _ ->
        []
    end
  end

  # Extracts the body of `defp deps do ... end` using brace counting.
  # Avoids matching dep tuples that appear in @moduledoc strings or
  # comments elsewhere in the file.
  defp extract_deps_section(source) do
    case Regex.run(~r/defp\s+deps\s+do\s*\n([\s\S]*?)\n\s*end\b/, source) do
      [_, body] -> body
      _ -> source
    end
  end

  defp extract_dep_atoms(text) do
    ~r/\{:([a-z_][a-z0-9_]*)\b/
    |> Regex.scan(text, capture: :all_but_first)
    |> List.flatten()
    |> Enum.filter(&umbrella_app?/1)
  end

  defp umbrella_app?(name) do
    String.starts_with?(name, "prismatic") or
      String.starts_with?(name, "app_") or
      name in ~w(sparkline ai_compliance_audit ai_drift)
  end

  defp classify(app) do
    Enum.find_value(@category_rules, {"domain", "#64748b"}, fn {id, regex, color, _label} ->
      if Regex.match?(regex, app), do: {id, color}
    end)
  end

  defp active_categories(nodes) do
    used = nodes |> MapSet.new(& &1.category)

    @category_rules
    |> Enum.filter(fn {id, _re, _color, _label} -> MapSet.member?(used, id) end)
    |> Enum.map(fn {id, _re, color, label} -> %{id: id, color: color, label: label} end)
  end

  defp humanize(app) do
    app
    |> String.trim_leading("prismatic_")
    |> String.replace("_", " ")
  end
end
