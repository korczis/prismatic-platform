# TACH:EXEMPT - Infrastructure module, not business logic
# DOCS:NO_DOCTEST_OK - Functions perform filesystem scanning side effects
defmodule Prismatic.NCLB.Inventory.Discovery do
  @moduledoc """
  Filesystem discovery for inventory domains, with deterministic ordering.

  Every function returns `%{count: n, items: [...]}` where `items` is sorted and
  `count == length(items)`, so the pair can be validated as an invariant rather
  than trusted.

  ## Why recursion matters

  Several domains store definitions in subdirectories. A flat glob silently
  undercounts them, and the resulting number looks plausible enough to be
  copied into documentation. All discovery here walks recursively and states
  its exclusions explicitly.
  """

  alias Prismatic.NCLB.Inventory.Semantics

  @type collection :: %{count: non_neg_integer(), items: [String.t()]}

  @doc """
  Policy documents: `.aiad/policies/*.policy.md`.

  Files that missed the `.policy.md` convention are returned separately as
  `misnamed` rather than silently dropped, since undercounting is what created
  the drift in the first place.
  """
  @spec policies(String.t()) :: %{
          count: non_neg_integer(),
          items: [String.t()],
          misnamed_count: non_neg_integer(),
          misnamed: [String.t()]
        }
  def policies(root) do
    dir = Path.join(root, ".aiad/policies")
    all_md = walk(dir, &String.ends_with?(&1, ".md"))

    {canonical, misnamed} = Enum.split_with(all_md, &String.ends_with?(&1, ".policy.md"))

    canonical = relative_sorted(canonical, root)
    misnamed = relative_sorted(misnamed, root)

    %{
      count: length(canonical),
      items: canonical,
      misnamed_count: length(misnamed),
      misnamed: misnamed
    }
  end

  @doc """
  Canonical workflows: `.aiad/workflows/*.workflow.md`.

  `.claude/workflows/` is deliberately excluded — it holds freeform prose with a
  different contract, and summing the two roots double-counts topics that exist
  in both.
  """
  @spec workflows(String.t()) :: collection()
  def workflows(root) do
    dir = Path.join(root, ".aiad/workflows")

    dir
    |> walk(&String.ends_with?(&1, ".workflow.md"))
    |> relative_sorted(root)
    |> collection()
  end

  @doc """
  Canonical AIAD commands: `.aiad/commands/*.md` excluding `README.md`.

  README.md documents the directory contract; counting it claims a command
  named `/README`.
  """
  @spec commands(String.t()) :: collection()
  def commands(root) do
    dir = Path.join(root, ".aiad/commands")

    dir
    |> walk(fn path ->
      String.ends_with?(path, ".md") and Path.basename(path) != "README.md"
    end)
    |> relative_sorted(root)
    |> collection()
  end

  @doc """
  Canonical AIAD agents: `*.agent.md` under `.aiad/agents/`, recursively.

  Excludes `backups/` (deleted snapshots that once double-counted the catalog)
  and `*.template.md`.
  """
  @spec agents(String.t()) :: collection()
  def agents(root) do
    dir = Path.join(root, ".aiad/agents")

    dir
    |> walk(fn path ->
      String.ends_with?(path, ".agent.md") and
        not String.contains?(path, "/backups/") and
        not String.ends_with?(path, ".template.md")
    end)
    |> relative_sorted(root)
    |> collection()
  end

  @doc """
  Pre-commit hooks, separating what is present from what actually runs.

  `.githooks/pre-commit` invokes a hardcoded list of hooks rather than looping
  over the directory, so most scripts present on disk never execute. Reporting
  only the file count would overstate enforcement.
  """
  @spec hooks(String.t()) :: %{
          present_count: non_neg_integer(),
          present: [String.t()],
          invoked_count: non_neg_integer(),
          invoked: [String.t()],
          dead_count: non_neg_integer(),
          dead: [String.t()]
        }
  def hooks(root) do
    dir = Path.join(root, ".githooks/pre-commit.d")

    present =
      case File.ls(dir) do
        {:ok, entries} ->
          entries
          |> Enum.reject(&(&1 == "README.md"))
          |> Enum.filter(&File.regular?(Path.join(dir, &1)))
          |> Enum.sort()

        {:error, _} ->
          []
      end

    invoked = invoked_hooks(root)
    dead = Enum.sort(present -- invoked)

    %{
      present_count: length(present),
      present: present,
      invoked_count: length(invoked),
      invoked: invoked,
      dead_count: length(dead),
      dead: dead
    }
  end

  # Parse the driver script for the hooks it actually calls. Comment lines are
  # stripped first: a commented-out invocation must not read as live enforcement.
  defp invoked_hooks(root) do
    driver = Path.join(root, ".githooks/pre-commit")

    case File.read(driver) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.reject(&(&1 |> String.trim() |> String.starts_with?("#")))
        |> Enum.flat_map(fn line ->
          Regex.scan(~r{pre-commit\.d/([A-Za-z0-9._-]+)}, line, capture: :all_but_first)
        end)
        |> List.flatten()
        |> Enum.uniq()
        |> Enum.sort()

      {:error, _} ->
        []
    end
  end

  @doc """
  Umbrella applications: directories under `apps/` containing a `mix.exs`.

  Plain files under `apps/` (the README files) are excluded — counting them is
  what makes `ls apps | wc -l` wrong.
  """
  @spec apps(String.t()) :: collection()
  def apps(root) do
    dir = Path.join(root, "apps")

    items =
      case File.ls(dir) do
        {:ok, entries} ->
          entries
          |> Enum.filter(fn entry ->
            path = Path.join(dir, entry)
            File.dir?(path) and File.regular?(Path.join(path, "mix.exs"))
          end)
          |> Enum.sort()

        {:error, _} ->
          []
      end

    collection(items)
  end

  @doc "Semantic definition for a fact key, for embedding in the payload."
  @spec definition(String.t()) :: map() | nil
  def definition(key) do
    case Semantics.fetch(key) do
      {:ok, defn} -> defn
      :error -> nil
    end
  end

  defp collection(items), do: %{count: length(items), items: items}

  defp relative_sorted(paths, root) do
    paths
    |> Enum.map(&Path.relative_to(&1, root))
    |> Enum.sort()
  end

  # Depth-first walk. Returns absolute paths for entries matching `matcher`.
  defp walk(dir, matcher) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          path = Path.join(dir, entry)

          cond do
            File.dir?(path) -> walk(path, matcher)
            matcher.(path) -> [path]
            true -> []
          end
        end)

      {:error, _} ->
        []
    end
  end
end
