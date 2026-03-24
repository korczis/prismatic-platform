# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticSupervisor.AutoDiscovery do
  @moduledoc """
  Scans umbrella applications, classifies them into domains,
  and builds a dependency graph.

  AutoDiscovery works by inspecting the `apps/` directory structure
  and each app's `mix.exs` configuration to determine:

  - Which apps exist in the umbrella
  - What domain each app belongs to (storage, web, intelligence, etc.)
  - What dependencies exist between apps

  ## Domain Classification

  Apps are classified by name prefix matching:

  | Domain        | Prefix Pattern                                           |
  |---------------|----------------------------------------------------------|
  | `:storage`    | `prismatic_storage_*`, `prismatic_ets`, `prismatic_ecto` |
  | `:web`        | `prismatic_web`, `prismatic_api`, `*_web`                |
  | `:intelligence`| `prismatic_osint_*`, `prismatic_dd`, `prismatic_hawkeye`|
  | `:ai`         | `prismatic_claude`, `prismatic_ollama`, `app_ai_*`       |
  | `:security`   | `prismatic_auth`, `prismatic_safety`, `prismatic_compliance` |
  | `:core`       | `prismatic`, `prismatic_3nl`, `prismatic_nabla`, `prismatic_core` |
  | `:social`     | `app_social_*`, `social_*`                               |
  | `:platform`   | Everything else with `prismatic_` prefix                 |

  ## Usage

      # Discover all umbrella apps
      {:ok, apps} = AutoDiscovery.discover()

      # Classify a single app
      :storage = AutoDiscovery.classify_app(:prismatic_storage_ets)

      # Build the full dependency graph
      {:ok, graph} = AutoDiscovery.build_graph()
  """

  require Logger

  @typedoc "Domain classification atom"
  @type domain ::
          :core | :storage | :web | :intelligence | :ai | :security | :social | :platform

  @typedoc "Discovered app info"
  @type app_info :: %{
          name: atom(),
          domain: domain(),
          path: String.t(),
          dependencies: [atom()]
        }

  @typedoc "Dependency graph as adjacency list"
  @type dep_graph :: %{atom() => [atom()]}

  @doc """
  Discover all umbrella applications.

  Scans the `apps/` directory and returns metadata for each discovered app
  including its name, domain classification, path, and in-umbrella dependencies.

  Returns `{:ok, [app_info]}` sorted by app name.
  """
  @spec discover() :: {:ok, [app_info()]} | {:error, term()}
  def discover do
    apps_dir = apps_directory()

    case File.ls(apps_dir) do
      {:ok, entries} ->
        apps =
          entries
          |> Enum.filter(&File.dir?(Path.join(apps_dir, &1)))
          |> Enum.filter(&has_mix_exs?(apps_dir, &1))
          |> Enum.flat_map(fn dir_name ->
            try do
              app_name = String.to_existing_atom(dir_name)
              app_path = Path.join(apps_dir, dir_name)

              [%{
                name: app_name,
                domain: classify_app(app_name),
                path: app_path,
                dependencies: read_umbrella_deps(app_path)
              }]
            rescue
              ArgumentError ->
                Logger.debug("[AutoDiscovery] Skipping unknown app directory: #{dir_name}")
                []
            end
          end)
          |> Enum.sort_by(& &1.name)

        Logger.info("[AutoDiscovery] Discovered #{length(apps)} umbrella apps")
        {:ok, apps}

      {:error, reason} ->
        Logger.error("[AutoDiscovery] Failed to scan apps directory #{apps_dir}: #{inspect(reason)}")
        {:error, {:apps_directory_not_found, apps_dir, reason}}
    end
  end

  @doc """
  Classify an application into a domain by its name.

  ## Examples

      iex> AutoDiscovery.classify_app(:prismatic_storage_ets)
      :storage

      iex> AutoDiscovery.classify_app(:prismatic_web)
      :web

      iex> AutoDiscovery.classify_app(:app_ai_drift)
      :ai
  """
  @spec classify_app(atom()) :: domain()
  def classify_app(app_name) when is_atom(app_name) do
    name = Atom.to_string(app_name)
    classify_by_name(name)
  end

  @doc """
  Build a dependency graph of all umbrella applications.

  Returns `{:ok, graph}` where graph is a map of `app_name => [dependency_names]`.
  Only in-umbrella dependencies are included.
  """
  @spec build_graph() :: {:ok, dep_graph()} | {:error, term()}
  def build_graph do
    case discover() do
      {:ok, apps} ->
        graph =
          apps
          |> Enum.map(fn app -> {app.name, app.dependencies} end)
          |> Map.new()

        {:ok, graph}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List all known domains with their app counts.

  Returns a sorted list of `{domain, count}` tuples.
  """
  @spec domain_summary() :: [{domain(), non_neg_integer()}]
  def domain_summary do
    case discover() do
      {:ok, apps} ->
        apps
        |> Enum.group_by(& &1.domain)
        |> Enum.map(fn {domain, domain_apps} -> {domain, length(domain_apps)} end)
        |> Enum.sort_by(fn {domain, _count} -> domain end)

      {:error, _reason} ->
        []
    end
  end

  # --- Private ---

  @spec classify_by_name(String.t()) :: domain()
  defp classify_by_name(name) do
    cond do
      # Core platform modules
      name in ["prismatic", "prismatic_3nl", "prismatic_nabla", "prismatic_core",
               "prismatic_kernel", "prismatic_traits"] ->
        :core

      # Storage layer
      String.starts_with?(name, "prismatic_storage") ->
        :storage

      name in ["prismatic_ets", "prismatic_ecto"] ->
        :storage

      # Web layer (check before general prismatic_ to catch *_web suffix)
      String.ends_with?(name, "_web") ->
        :web

      name in ["prismatic_api", "prismatic_tidewave", "prismatic_hawkeye_web"] ->
        :web

      # Intelligence / OSINT
      String.starts_with?(name, "prismatic_osint") ->
        :intelligence

      name in ["prismatic_dd", "prismatic_hawkeye", "prismatic_visitor_intelligence",
               "prismatic_property_intelligence", "prismatic_quality_intelligence",
               "prismatic_detection_engine", "prismatic_signals", "prismatic_competitive_intelligence"] ->
        :intelligence

      # AI layer
      String.starts_with?(name, "app_ai_") ->
        :ai

      name in ["prismatic_claude", "prismatic_ollama", "prismatic_agents",
               "prismatic_lean", "prismatic_lean4", "prismatic_monte_carlo",
               "prismatic_mycelial_nx", "prismatic_telemetry", "prismatic_mcp",
               "prismatic_performance", "prismatic_tracking"] ->
        :ai

      # Security
      name in ["prismatic_auth", "prismatic_safety", "prismatic_compliance",
               "prismatic_dark", "prismatic_evil", "prismatic_perimeter",
               "prismatic_perimeter_core", "prismatic_perimeter_web", "prismatic_audit"] ->
        :security

      # Social
      String.starts_with?(name, "app_social_") ->
        :social

      String.starts_with?(name, "social_") ->
        :social

      # Everything else with prismatic_ prefix
      String.starts_with?(name, "prismatic_") ->
        :platform

      # Catch-all
      true ->
        :platform
    end
  end

  @spec apps_directory() :: String.t()
  defp apps_directory do
    Application.get_env(:prismatic_supervisor, :apps_directory, default_apps_directory())
  end

  @spec default_apps_directory() :: String.t()
  defp default_apps_directory do
    # In umbrella, mix.exs is at root, apps/ is a sibling
    case File.cwd() do
      {:ok, cwd} ->
        apps_path = Path.join(cwd, "apps")

        if File.dir?(apps_path) do
          apps_path
        else
          # We might be inside an app directory
          parent_apps = Path.join([cwd, "..", "..", "apps"]) |> Path.expand()

          if File.dir?(parent_apps) do
            parent_apps
          else
            apps_path
          end
        end

      _ ->
        "apps"
    end
  end

  @spec has_mix_exs?(String.t(), String.t()) :: boolean()
  defp has_mix_exs?(apps_dir, dir_name) do
    Path.join([apps_dir, dir_name, "mix.exs"]) |> File.exists?()
  end

  @spec read_umbrella_deps(String.t()) :: [atom()]
  defp read_umbrella_deps(app_path) do
    mix_exs_path = Path.join(app_path, "mix.exs")

    case File.read(mix_exs_path) do
      {:ok, content} ->
        extract_umbrella_deps(content)

      {:error, _reason} ->
        []
    end
  end

  @spec extract_umbrella_deps(String.t()) :: [atom()]
  defp extract_umbrella_deps(mix_content) do
    # Match patterns like {:prismatic_core, in_umbrella: true}
    ~r/\{:(\w+),\s*in_umbrella:\s*true\}/
    |> Regex.scan(mix_content)
    |> Enum.map(fn [_full, name] -> String.to_existing_atom(name) end)
    |> Enum.sort()
  end
end
