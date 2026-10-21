# TACH:INTEGRATION_OK - Landing data helpers tested via landing LiveView integration
# ZERO:BOUNDARY - All external module calls guarded by typed rescue with safe fallbacks
# OTEL:NO_LOGGING_OK - Read-only marketing-page helper, no business-logic telemetry
defmodule PrismaticWeb.Landing.LiveData do
  @moduledoc """
  Safe, mount-friendly data aggregation for the public landing page.

  Every section map carries `:ok?` so the LiveView can degrade gracefully if
  a backend subsystem is not running (local dev, cold boot, reduced-mode
  cluster). Each backend call is wrapped in a typed rescue that lists the
  exceptions a cold, missing or misbehaving subsystem raises, plus `catch`
  for exits and throws; those degrade to an unknown section. An exception
  outside that list is a bug and propagates.

  A count that no subsystem has reported is `nil`, never a placeholder
  number. The page renders `nil` as `"unknown"` (see `format_count/1` and
  `unknown_label/0`) with a visible marker, so a cold registry or the
  dead (HTTP) render can never present a hand-written figure as a live one.

  OSINT categories come from `PrismaticOsintCore.ToolRegistry.get_statistics/0`
  (`:category_distribution`), so the number of source domains on the page is
  derived, not written by hand.
  """

  require Logger

  @unknown "unknown"

  @default_registry PrismaticOsintCore.ToolRegistry

  @typedoc "A measured count, or `nil` when the subsystem has not reported one."
  @type count :: non_neg_integer() | nil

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
  # window. skeleton/0 returns the same map shape with every count unknown (nil)
  # so the dead render ships immediately; live values arrive on the WebSocket mount.
  @doc """
  Returns the bundle shape with every count unknown (`nil`) and no timestamp.

  Used for the dead (HTTP) render, before any subsystem has been read. The
  template renders a `nil` `updated_at` as "—". The platform map carries
  only the four counts the page renders; the former `:loc` and `:mix_tasks`
  zeros were never displayed and nothing in `apps/` reads them.
  """
  @spec skeleton() :: map()
  def skeleton do
    %{
      platform: platform_stats_from_truth(nil),
      osint: unknown_osint(),
      blog: unknown_blog(),
      agents: unknown_agents(),
      updated_at: nil
    }
  end

  @doc """
  Platform-wide stats: apps, commands, source and test files.

  NCLB-compliant: counts come from `Prismatic.NCLB.PlatformTruth` (through
  `PrismaticWeb.Landing.PlatformTruthCache`), which scans the filesystem
  deterministically. A count PlatformTruth did not report is `nil`.
  """
  @spec platform_stats() :: map()
  def platform_stats, do: platform_stats_from_truth(compute_platform_truth())

  @doc """
  Builds the platform section from a PlatformTruth snapshot.

  `nil` (PlatformTruth unavailable) yields `ok?: false` and `nil` counts.
  `ok?` is true only when at least one count was reported, so an empty or
  unrecognised snapshot is not shown as healthy.
  """
  @spec platform_stats_from_truth(map() | nil) :: %{
          ok?: boolean(),
          apps: count(),
          commands: count(),
          source_files: count(),
          test_files: count()
        }
  def platform_stats_from_truth(truth) do
    counts = %{
      apps: truth_count(truth, :apps),
      commands: truth_count(truth, :commands),
      source_files: truth_count(truth, :source_files),
      test_files: truth_count(truth, :test_files)
    }

    Map.put(counts, :ok?, Enum.any?(Map.values(counts), &is_integer/1))
  end

  # Reads cached PlatformTruth snapshot from ETS (sub-microsecond) instead
  # of walking the filesystem on every mount. The cache is warmed
  # asynchronously at startup; the very first request after boot may
  # synchronously prime the cache, subsequent reads are O(1).
  @spec compute_platform_truth() :: map() | nil
  defp compute_platform_truth do
    if Code.ensure_loaded?(PrismaticWeb.Landing.PlatformTruthCache) do
      degrade_on_cold(&PrismaticWeb.Landing.PlatformTruthCache.get/0, &direct_platform_truth/0)
    else
      direct_platform_truth()
    end
  end

  @spec direct_platform_truth() :: map() | nil
  defp direct_platform_truth do
    if Code.ensure_loaded?(Prismatic.NCLB.PlatformTruth) do
      degrade_on_cold(&Prismatic.NCLB.PlatformTruth.compute_all/0, fn -> nil end)
    end
  end

  @doc """
  Runs a PlatformTruth reader and degrades to `fallback` only when the
  subsystem is cold or absent.

  Cold means: the module is not loaded (`UndefinedFunctionError`), its ETS
  table does not exist yet (`ArgumentError`), the filesystem walk failed
  (`File.Error`), or the owning process is down or timed out (`:exit`).
  Each fallback is logged, so a reader that keeps failing is visible
  rather than read as a quiet "unknown". Any other exception is a bug and
  propagates.
  """
  # ZERO:BOUNDARY - PlatformTruth reader boundary; only cold-start failures
  # degrade, and each one is logged.
  @spec degrade_on_cold((-> term()), (-> term())) :: term()
  def degrade_on_cold(fun, fallback) when is_function(fun, 0) and is_function(fallback, 0) do
    fun.()
  rescue
    e in [UndefinedFunctionError, ArgumentError, File.Error] ->
      Logger.warning("PlatformTruth reader degraded: #{Exception.message(e)}")
      fallback.()
  catch
    :exit, reason ->
      Logger.warning("PlatformTruth reader degraded: exit #{inspect(reason)}")
      fallback.()
  end

  @doc """
  The registry module `osint_stats/0` reads.
  """
  @spec default_registry() :: module()
  def default_registry, do: @default_registry

  @doc """
  OSINT registry stats: total tools plus the per-category breakdown.

  Reads `count_tools/0` and `get_statistics/0` from `registry` (the OSINT
  `ToolRegistry` by default; tests pass a stub). Categories come from the
  registry's `:category_distribution` as `[{category, count}]`, sorted by
  count descending. A cold or unreachable registry yields `ok?: false`,
  `total: nil` and no categories — never a hand-written split.
  """
  @spec osint_stats() :: map()
  @spec osint_stats(module()) :: %{
          ok?: boolean(),
          total: count(),
          categories: [{atom() | String.t(), pos_integer()}],
          by_category: map()
        }
  def osint_stats(registry \\ @default_registry) do
    with true <- Code.ensure_loaded?(registry),
         count when is_integer(count) and count > 0 <- safe_call(registry, :count_tools, []),
         {:ok, %{} = stats} <- safe_call(registry, :get_statistics, []) do
      categories = osint_categories(stats)

      %{ok?: true, total: count, categories: categories, by_category: Map.new(categories)}
    else
      _ -> unknown_osint()
    end
  end

  @doc """
  Extracts `[{category, count}]` from `ToolRegistry.get_statistics/0` output.

  Only `:category_distribution` is read. Entries with a non-positive or
  non-integer count are dropped. Sorted by count descending, then by name.
  Any other shape yields `[]`.
  """
  @spec osint_categories(map()) :: [{atom() | String.t(), pos_integer()}]
  def osint_categories(%{category_distribution: dist}) when is_map(dist) do
    dist
    |> Enum.filter(fn {_cat, n} -> is_integer(n) and n > 0 end)
    |> Enum.sort_by(fn {cat, n} -> {-n, to_string(cat)} end)
  end

  def osint_categories(_stats), do: []

  @doc """
  Number of OSINT source domains (categories) the registry reported.

  `nil` when the registry has not reported a category breakdown.
  """
  @spec osint_domain_count(map()) :: pos_integer() | nil
  def osint_domain_count(%{ok?: true, categories: [_ | _] = categories}), do: length(categories)
  def osint_domain_count(_osint), do: nil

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
        featured:
          articles
          |> Enum.filter(& &1[:featured])
          |> Enum.take(3)
          |> Enum.map(&article_summary/1)
      }
    else
      _ -> unknown_blog()
    end
  end

  @doc """
  Agent registry stats.

  `total` is the filesystem count from `PlatformTruth.compute_agents/0` —
  the same source of truth used by `mix prismatic.stats.validate` and
  enforced by NCLB pillar; `nil` when PlatformTruth reported no agents.
  Runtime metrics (`active`, `healthy`, `status`) come from
  `PrismaticAgents.system_health/0` when the in-memory ETS registry is
  populated; absent that, they degrade to 0 and `:unknown`.
  """
  @spec agent_stats() :: map()
  def agent_stats do
    total =
      case truth_count(compute_platform_truth(), :agents) do
        n when is_integer(n) and n > 0 -> n
        _ -> nil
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
      ok?: is_integer(total),
      total: total,
      active: Map.get(health, :active_agents, 0),
      healthy: Map.get(health, :healthy, 0),
      status: Map.get(health, :overall_status, :unknown)
    }
  end

  @doc """
  The label rendered for a count no subsystem has reported.
  """
  @spec unknown_label() :: String.t()
  def unknown_label, do: @unknown

  @doc """
  Formats a count for display: integers get thousands separators from five
  digits up, `nil` becomes `unknown_label/0`, anything else `"—"`.
  """
  @spec format_count(term()) :: String.t()
  def format_count(n) when is_integer(n), do: format_int(n)
  def format_count(nil), do: @unknown
  def format_count(_other), do: "—"

  @doc """
  Pre-formatted OSINT total for inline template use.
  """
  @spec bundle_osint_total(map()) :: String.t()
  def bundle_osint_total(%{osint: %{total: n}}), do: format_count(n)
  def bundle_osint_total(_), do: "—"

  @doc """
  Pre-formatted agent total.
  """
  @spec bundle_agent_total(map()) :: String.t()
  def bundle_agent_total(%{agents: %{total: n}}), do: format_count(n)
  def bundle_agent_total(_), do: "—"

  @doc """
  Pre-formatted app total.
  """
  @spec bundle_app_total(map()) :: String.t()
  def bundle_app_total(%{platform: %{apps: n}}), do: format_count(n)
  def bundle_app_total(_), do: "—"

  @doc """
  Returns a six-card grid for live metrics rendering.
  Each tuple: {label, value_string, href_or_nil, tint}. An unreported
  count is rendered as `unknown_label/0`.
  """
  @spec headline_cards(map()) :: [{String.t(), String.t(), String.t() | nil, atom()}]
  def headline_cards(%{platform: p, osint: o, blog: b, agents: a}) do
    [
      {"OSINT sources", format_count(o.total), "/hub/osint/tools", :red},
      {"Agents", format_count(a.total), "/hub/agents", :white},
      {"Umbrella apps", format_count(p.apps), "/hub/kernel", :white},
      {"Commands", format_count(p.commands), "/commands", :white},
      {"Articles", format_count(b.total), "/blog", :white},
      {"Source files", format_count(p.source_files), "/developers", :white}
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
  Chart.js data: platform surface breakdown. Unreported counts are `null`
  in the JSON spec, which Chart.js renders as a gap rather than a bar.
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

  defp unknown_osint, do: %{ok?: false, total: nil, categories: [], by_category: %{}}

  defp unknown_blog, do: %{ok?: false, total: nil, categories: [], latest: [], featured: []}

  defp unknown_agents, do: %{ok?: false, total: nil, active: 0, healthy: 0, status: :unknown}

  defp truth_count(%{} = truth, key) do
    case Map.get(truth, key) do
      %{count: n} when is_integer(n) and n >= 0 -> n
      _ -> nil
    end
  end

  defp truth_count(_truth, _key), do: nil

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

  defp insert_thousands_separator(str) do
    str
    |> String.reverse()
    |> String.graphemes()
    |> Enum.chunk_every(3)
    |> Enum.map_join(",", &Enum.join/1)
    |> String.reverse()
  end
end
