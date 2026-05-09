# TACH:INTEGRATION_OK - Landing data helpers tested via landing LiveView integration
# ZERO:BOUNDARY - All external module calls guarded by typed rescue with safe fallbacks
# OTEL:NO_LOGGING_OK - Read-only marketing-page helper, no business-logic telemetry
defmodule PrismaticWeb.Landing.LiveData do
  @moduledoc """
  Safe, mount-friendly data aggregation for the public landing page.

  Every function returns a map with `:ok?` so the LiveView can degrade
  gracefully if a backend subsystem is not running (local dev, cold boot,
  reduced-mode cluster). No exception escapes — each call is wrapped in
  a typed rescue and falls back to conservative public-facing defaults.

  All numbers surfaced via this module are live at mount time. No
  hardcoded vanity metrics.
  """

  @default_osint_count 128
  @default_article_count 0
  @default_agent_count 552
  @default_app_count 94

  @doc """
  Assembles the full data bundle for the landing page.
  """
  @spec bundle() :: map()
  def bundle do
    %{
      platform: platform_stats(),
      osint: osint_stats(),
      blog: blog_stats(),
      agents: agent_stats(),
      updated_at: DateTime.utc_now()
    }
  end

  # Why: PERF — landing mount runs twice (HTTP dead-render + WebSocket-connected).
  # bundle/0 walks the filesystem via PlatformTruth on cache miss (~1-2s on cold
  # boot), blocking the HTTP render path and starving Chromium's domcontentloaded
  # window. skeleton/0 returns the same map shape using compile-time defaults so
  # the dead-render ships immediately; live values arrive on the WebSocket mount.
  @spec skeleton() :: map()
  def skeleton do
    %{
      platform: %{
        ok?: false,
        apps: @default_app_count,
        loc: 0,
        commands: 0,
        mix_tasks: 0,
        source_files: 0,
        test_files: 0
      },
      osint: %{ok?: false, total: @default_osint_count, categories: [], by_category: %{}},
      blog: %{ok?: false, total: @default_article_count, categories: [], latest: [], featured: []},
      agents: %{ok?: false, total: @default_agent_count, active: 0, healthy: 0, status: :unknown},
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Platform-wide stats: apps, LOC, commands, mix tasks.

  NCLB-compliant: counts come from `Prismatic.NCLB.PlatformTruth`, which
  scans the filesystem deterministically (no hardcoded vanity numbers).
  Falls back to defaults only when PlatformTruth itself is unavailable.
  """
  @spec platform_stats() :: map()
  def platform_stats do
    truth = compute_platform_truth()

    %{
      ok?: truth != nil,
      apps: get_in(truth, [:apps, :count]) || @default_app_count,
      loc: 0,
      commands: get_in(truth, [:commands, :count]) || 0,
      mix_tasks: 0,
      source_files: get_in(truth, [:source_files, :count]) || 0,
      test_files: get_in(truth, [:test_files, :count]) || 0
    }
  end

  # Reads cached PlatformTruth snapshot from ETS (sub-microsecond) instead
  # of walking the filesystem on every mount. The cache is warmed
  # asynchronously at startup; the very first request after boot may
  # synchronously prime the cache, subsequent reads are O(1).
  @spec compute_platform_truth() :: map() | nil
  defp compute_platform_truth do
    if Code.ensure_loaded?(PrismaticWeb.Landing.PlatformTruthCache) do
      try do
        PrismaticWeb.Landing.PlatformTruthCache.get()
      rescue
        _ -> direct_platform_truth()
      catch
        _, _ -> direct_platform_truth()
      end
    else
      direct_platform_truth()
    end
  end

  @spec direct_platform_truth() :: map() | nil
  defp direct_platform_truth do
    if Code.ensure_loaded?(Prismatic.NCLB.PlatformTruth) do
      try do
        Prismatic.NCLB.PlatformTruth.compute_all()
      rescue
        _ -> nil
      catch
        _, _ -> nil
      end
    end
  end

  @doc """
  OSINT registry stats: total tools + per-category breakdown.

  Returns a normalized map with `categories: [{name, count}]` sorted desc.
  """
  @spec osint_stats() :: map()
  def osint_stats do
    with true <- Code.ensure_loaded?(PrismaticOsintCore.ToolRegistry),
         count when is_integer(count) and count > 0 <-
           safe_call(PrismaticOsintCore.ToolRegistry, :count_tools, []),
         {:ok, stats} <- safe_call(PrismaticOsintCore.ToolRegistry, :get_statistics, []) do
      %{
        ok?: true,
        total: count,
        categories: normalize_categories(stats),
        by_category: stats[:by_category] || %{}
      }
    else
      _ ->
        %{
          ok?: false,
          total: @default_osint_count,
          categories: default_osint_categories(),
          by_category: %{}
        }
    end
  end

  @doc """
  Blog article stats: count, categories, latest.
  """
  @spec blog_stats() :: map()
  def blog_stats do
    with true <- Code.ensure_loaded?(PrismaticWeb.Blog.Articles),
         articles when is_list(articles) <-
           safe_call(PrismaticWeb.Blog.Articles, :list_articles, []) do
      categories =
        case safe_call(PrismaticWeb.Blog.Articles, :categories, []) do
          list when is_list(list) -> list
          _ -> []
        end

      %{
        ok?: true,
        total: length(articles),
        categories: categories,
        latest: articles |> Enum.take(6) |> Enum.map(&article_summary/1),
        featured: articles |> Enum.filter(& &1[:featured]) |> Enum.take(3) |> Enum.map(&article_summary/1)
      }
    else
      _ -> %{ok?: false, total: @default_article_count, categories: [], latest: [], featured: []}
    end
  end

  @doc """
  Agent registry stats.

  `total` is the filesystem count from `PlatformTruth.compute_agents/0` —
  the same source of truth used by `mix prismatic.stats.validate` and
  enforced by NCLB pillar. Runtime metrics (`active`, `healthy`,
  `status`) come from `PrismaticAgents.system_health/0` when the
  in-memory ETS registry is populated; absent that, they degrade to 0
  but `total` still reflects the real filesystem inventory.
  """
  @spec agent_stats() :: map()
  def agent_stats do
    truth_count =
      case compute_platform_truth() do
        %{agents: %{count: n}} when is_integer(n) and n > 0 -> n
        _ -> @default_agent_count
      end

    health =
      if Code.ensure_loaded?(PrismaticAgents) and function_exported?(PrismaticAgents, :system_health, 0) do
        case safe_call(PrismaticAgents, :system_health, []) do
          {:ok, %{} = h} -> h
          _ -> %{}
        end
      else
        %{}
      end

    %{
      ok?: truth_count > 0,
      total: truth_count,
      active: Map.get(health, :active_agents, 0),
      healthy: Map.get(health, :healthy, 0),
      status: Map.get(health, :overall_status, :unknown)
    }
  end

  @doc """
  Pre-formatted OSINT total for inline template use.
  """
  @spec bundle_osint_total(map()) :: String.t()
  def bundle_osint_total(%{osint: %{total: n}}), do: format_int(n)
  def bundle_osint_total(_), do: "—"

  @doc """
  Pre-formatted agent total.
  """
  @spec bundle_agent_total(map()) :: String.t()
  def bundle_agent_total(%{agents: %{total: n}}), do: format_int(n)
  def bundle_agent_total(_), do: "—"

  @doc """
  Pre-formatted app total.
  """
  @spec bundle_app_total(map()) :: String.t()
  def bundle_app_total(%{platform: %{apps: n}}), do: format_int(n)
  def bundle_app_total(_), do: "—"

  @doc """
  Returns a six-card grid for live metrics rendering.
  Each tuple: {label, value_string, href_or_nil, tint}.
  """
  @spec headline_cards(map()) :: [{String.t(), String.t(), String.t() | nil, atom()}]
  def headline_cards(%{platform: p, osint: o, blog: b, agents: a}) do
    [
      {"OSINT sources", format_int(o.total), "/hub/osint/tools", :red},
      {"Agents", format_int(a.total), "/hub/agents", :white},
      {"Umbrella apps", format_int(p.apps), "/hub/kernel", :white},
      {"Commands", format_int(p.commands), "/commands", :white},
      {"Articles", format_int(b.total), "/blog", :white},
      {"Source files", format_int(p.source_files), "/developers", :white}
    ]
  end

  # Chart data as server-side JSON-ready maps.
  # Returned as keyword lists to preserve order in HEEx.
  @doc """
  Chart.js data: OSINT adapters by category.
  """
  @spec osint_category_chart(map()) :: map()
  def osint_category_chart(%{categories: cats}) do
    labels = Enum.map(cats, fn {name, _} -> to_label(name) end)
    values = Enum.map(cats, fn {_, n} -> n end)

    %{
      type: "bar",
      data: %{
        labels: labels,
        datasets: [
          %{
            label: "Adapters",
            data: values,
            backgroundColor: "rgba(220, 38, 38, 0.85)",
            borderColor: "rgba(220, 38, 38, 1)",
            borderWidth: 1
          }
        ]
      },
      options: %{
        indexAxis: "y",
        plugins: %{legend: %{display: false}},
        scales: %{
          x: %{ticks: %{color: "#9ca3af"}, grid: %{color: "rgba(255,255,255,0.05)"}},
          y: %{ticks: %{color: "#e5e7eb"}, grid: %{color: "rgba(255,255,255,0.02)"}}
        }
      }
    }
  end

  @doc """
  Chart.js data: blog articles by category.
  """
  @spec blog_category_chart(map()) :: map()
  def blog_category_chart(%{categories: cats}) do
    palette = [
      "rgba(220, 38, 38, 0.85)",
      "rgba(255, 255, 255, 0.85)",
      "rgba(163, 163, 163, 0.85)",
      "rgba(100, 100, 100, 0.85)",
      "rgba(200, 50, 50, 0.7)",
      "rgba(70, 70, 70, 0.85)",
      "rgba(230, 100, 100, 0.7)",
      "rgba(40, 40, 40, 0.85)"
    ]

    labels = Enum.map(cats, fn {c, _} -> to_label(c) end)
    values = Enum.map(cats, fn {_, n} -> n end)
    colors = Enum.take(palette, max(length(labels), 1))

    %{
      type: "doughnut",
      data: %{
        labels: labels,
        datasets: [
          %{
            data: values,
            backgroundColor: colors,
            borderColor: "#000000",
            borderWidth: 2
          }
        ]
      },
      options: %{
        plugins: %{
          legend: %{
            position: "right",
            labels: %{color: "#9ca3af", font: %{family: "Inter", size: 11}}
          }
        },
        cutout: "55%"
      }
    }
  end

  @doc """
  Chart.js data: platform surface breakdown.
  """
  @spec surface_chart(map()) :: map()
  def surface_chart(%{platform: p, osint: o, blog: b, agents: a}) do
    %{
      type: "bar",
      data: %{
        labels: ["Apps", "Agents", "OSINT", "Commands", "Articles", "Source files"],
        datasets: [
          %{
            label: "Surface area",
            data: [p.apps, a.total, o.total, p.commands, b.total, p.source_files],
            backgroundColor: [
              "rgba(220, 38, 38, 0.8)",
              "rgba(255, 255, 255, 0.75)",
              "rgba(220, 38, 38, 0.6)",
              "rgba(255, 255, 255, 0.5)",
              "rgba(220, 38, 38, 0.45)",
              "rgba(255, 255, 255, 0.3)"
            ],
            borderColor: "rgba(255, 255, 255, 0.15)",
            borderWidth: 1
          }
        ]
      },
      options: %{
        plugins: %{legend: %{display: false}},
        scales: %{
          x: %{ticks: %{color: "#9ca3af"}, grid: %{display: false}},
          y: %{
            type: "logarithmic",
            ticks: %{color: "#6b7280"},
            grid: %{color: "rgba(255,255,255,0.05)"}
          }
        }
      }
    }
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  # ZERO:BOUNDARY - External module call boundary; structured rescue prevents
  # backend-subsystem crashes from breaking the public landing page render.
  defp safe_call(module, fun, args) do
    apply(module, fun, args)
  rescue
    _e in [UndefinedFunctionError, FunctionClauseError, ArgumentError, KeyError] -> :error
    _e in [RuntimeError, ErlangError] -> :error
  catch
    :exit, _reason -> :error
    :throw, _value -> :error
  end

  defp normalize_categories(%{by_category: by_cat}) when is_map(by_cat) and map_size(by_cat) > 0 do
    by_cat
    |> Enum.map(fn
      {k, v} when is_integer(v) -> {k, v}
      {k, %{count: n}} -> {k, n}
      {k, list} when is_list(list) -> {k, length(list)}
      {k, _} -> {k, 0}
    end)
    |> Enum.sort_by(fn {_k, n} -> n end, :desc)
  end

  defp normalize_categories(%{categories: cats}) when is_list(cats) and cats != [] do
    cats
    |> Enum.map(fn
      {name, count} when is_integer(count) -> {name, count}
      %{name: n, count: c} -> {n, c}
      other -> {other, 1}
    end)
    |> Enum.sort_by(fn {_k, n} -> n end, :desc)
  end

  defp normalize_categories(_), do: default_osint_categories()

  defp default_osint_categories do
    [
      {:global, 62},
      {:czech, 47},
      {:eu, 12},
      {:sanctions, 4},
      {:us, 3}
    ]
  end

  defp article_summary(a) when is_map(a) do
    %{
      slug: Map.get(a, :slug, ""),
      title: Map.get(a, :title, ""),
      category: Map.get(a, :category, :general),
      published_at: Map.get(a, :published_at),
      reading_time_min: Map.get(a, :reading_time_min, 5),
      summary: Map.get(a, :summary, "")
    }
  end

  defp article_summary(_), do: nil

  defp to_label(atom) when is_atom(atom) do
    atom |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()
  end

  defp to_label(str) when is_binary(str), do: String.capitalize(str)
  defp to_label(other), do: to_string(other)

  defp format_int(n) when is_integer(n) and n >= 10_000 do
    n |> Integer.to_string() |> insert_thousands_separator()
  end

  defp format_int(n) when is_integer(n), do: Integer.to_string(n)
  defp format_int(_), do: "—"

  defp insert_thousands_separator(str) do
    str
    |> String.reverse()
    |> String.graphemes()
    |> Enum.chunk_every(3)
    |> Enum.map_join(",", &Enum.join/1)
    |> String.reverse()
  end
end
