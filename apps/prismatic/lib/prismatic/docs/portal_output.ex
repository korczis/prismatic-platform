# DOCS:EXEMPT - Internal build-tooling support module, no public API surface
# KNOW:INTERNAL - Documentation-portal build plumbing, no domain concept
defmodule Prismatic.Docs.PortalOutput do
  @moduledoc """
  Pure, read-only checks against a built ExDoc documentation-portal output
  directory.

  This module knows nothing about *generating* documentation — it only
  answers "does this directory look like a complete ExDoc HTML build?". That
  keeps it trivially unit-testable against fixture directories and lets both
  `mix prismatic.docs.verify` (post-build CI check, no regeneration) and
  `Prismatic.Docs.PortalBuild` (which performs the actual build) share a
  single source of truth for what "complete" means.

  `doc_dir/0` mirrors the exact resolution `PrismaticWeb.Plugs.ExDocStatic`
  uses in dev (`File.cwd!()/doc`) — the plug additionally checks `/app/doc`
  for release builds, which is out of scope here since Mix tasks only ever
  run against a working project checkout.
  """

  @required_dist_globs [
    {"search_data-*.js", "ExDoc search index (doc/dist/search_data-*.js)"},
    {"sidebar_items-*.js", "ExDoc sidebar data (doc/dist/sidebar_items-*.js)"},
    {"*.css", "ExDoc stylesheet asset (doc/dist/*.css)"},
    {"*.js", "ExDoc script asset (doc/dist/*.js)"}
  ]

  @excluded_top_level_pages ~w(index.html 404.html search.html)

  @doc """
  Resolves the documentation-portal output directory for the current
  project checkout: `<cwd>/doc`.
  """
  @spec doc_dir() :: String.t()
  def doc_dir do
    Path.join(File.cwd!(), "doc")
  end

  @doc """
  Validates that `dir` contains a complete ExDoc HTML build.

  Returns `{:ok, meta}` when every required artifact is present, or
  `{:error, missing}` with a human-readable description of each missing
  artifact, in check order, when anything is absent.
  """
  @spec validate(String.t()) :: {:ok, %{dir: String.t()}} | {:error, [String.t()]}
  def validate(dir) when is_binary(dir) do
    missing =
      []
      |> check_index_html(dir)
      |> check_module_page(dir)
      |> check_dist_assets(dir)
      |> Enum.reverse()

    if missing == [] do
      {:ok, %{dir: dir}}
    else
      {:error, missing}
    end
  end

  @spec check_index_html([String.t()], String.t()) :: [String.t()]
  defp check_index_html(acc, dir) do
    path = Path.join(dir, "index.html")

    if File.regular?(path) do
      acc
    else
      ["missing entry page (doc/index.html)" | acc]
    end
  end

  @spec check_module_page([String.t()], String.t()) :: [String.t()]
  defp check_module_page(acc, dir) do
    module_pages =
      dir
      |> Path.join("*.html")
      |> Path.wildcard()
      |> Enum.reject(&(Path.basename(&1) in @excluded_top_level_pages))

    if module_pages == [] do
      ["missing at least one generated module page (doc/*.html)" | acc]
    else
      acc
    end
  end

  @spec check_dist_assets([String.t()], String.t()) :: [String.t()]
  defp check_dist_assets(acc, dir) do
    Enum.reduce(@required_dist_globs, acc, fn {pattern, label}, acc ->
      matches =
        dir
        |> Path.join("dist")
        |> Path.join(pattern)
        |> Path.wildcard()

      if matches == [], do: [label | acc], else: acc
    end)
  end
end
