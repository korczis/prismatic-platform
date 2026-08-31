# DOCS:NO_DOCTEST_OK - Depends on the live pillar registry and mix.exs; covered by test/prismatic/milestones/doctrine_test.exs
defmodule Prismatic.Milestones.Doctrine do
  @moduledoc """
  Doctrine applicability for milestones and issues.

  The live pillar registry (`Prismatic.NCLB.Inventory.Pillars`) is the only
  authority on which pillars exist. A specification classifies each pillar as:

    * `:universal` — runs on every change regardless of scope; the default set
      is derived from the pre-commit alias in `mix.exs` via
      `Prismatic.NCLB.PlatformTruth.parse_precommit_blocking_pillars/0`
    * `:applicable` — the work touches the pillar's concern and must carry a
      matching validation
    * `{:not_applicable, rationale}` — explicitly waived, with a reason
    * `:unknown` — not classified; material when the pillar is wired, because
      an autonomous executor cannot decide it

  Nothing here hardcodes a pillar list or a count; adding a checker module to
  the registry changes the output of every function below.
  """

  alias Prismatic.Milestones.Attrs
  alias Prismatic.NCLB.Inventory.Pillars
  alias Prismatic.NCLB.PlatformTruth

  @typedoc "Applicability class of one pillar."
  @type class :: :universal | :applicable | {:not_applicable, String.t()} | :unknown

  @typedoc "A specification's declaration before it is resolved against the registry."
  @type declaration :: %{
          universal: [atom()] | nil,
          applicable: [atom()],
          not_applicable: %{atom() => String.t()}
        }

  @typedoc "Fully resolved applicability: one class per declared pillar."
  @type applicability :: %{atom() => class()}

  @doc "Every pillar the platform declares (wired or documented-only)."
  @spec registry() :: [atom()]
  def registry, do: Pillars.declared()

  @doc "Pillars that have a checker module the doctrine runner can execute."
  @spec wired() :: [atom()]
  def wired, do: Pillars.wired()

  @doc """
  Pillars enforced on every commit, derived from the `check.precommit` alias.

  Returns `[]` when the alias cannot be parsed (for example outside the
  repository); the validator reports that as a warning instead of guessing.
  """
  @spec universal() :: [atom()]
  def universal do
    names = PlatformTruth.parse_precommit_blocking_pillars()

    registry()
    |> Enum.filter(&(Atom.to_string(&1) in names))
  end

  @doc """
  Parses a raw `doctrine:` block (string or atom keys) into a declaration.

  Unknown pillar names are returned separately; they are never converted to
  atoms.

  ## Examples

      iex> {decl, unknown} = Prismatic.Milestones.Doctrine.parse(%{"applicable" => ["zero"], "not_applicable" => %{"fllm" => "no UI", "made_up" => "x"}})
      iex> {decl.applicable, decl.not_applicable, unknown}
      {[:zero], %{fllm: "no UI"}, ["made_up"]}

  """
  @spec parse(term()) :: {declaration(), [String.t()]}
  def parse(raw) do
    raw = Attrs.map(raw)
    {universal, unknown_u} = pillar_list(Attrs.get(raw, :universal))
    {applicable, unknown_a} = pillar_list(Attrs.get(raw, :applicable))
    {not_applicable, unknown_n} = pillar_map(Attrs.get(raw, :not_applicable))

    declaration = %{
      universal: if(is_nil(Attrs.get(raw, :universal)), do: nil, else: universal),
      applicable: applicable,
      not_applicable: not_applicable
    }

    {declaration, unknown_u ++ unknown_a ++ unknown_n}
  end

  @doc """
  Resolves a milestone-level declaration, optionally overridden by an issue
  declaration, into one class per registered pillar.

  Precedence per pillar: issue `not_applicable` > issue `applicable` >
  milestone `not_applicable` > milestone `applicable` > universal > `:unknown`.

  ## Examples

      iex> milestone = %{universal: [:zero], applicable: [:docs], not_applicable: %{fllm: "no UI"}}
      iex> resolved = Prismatic.Milestones.Doctrine.resolve(milestone, %{universal: nil, applicable: [:perf], not_applicable: %{docs: "no public API"}})
      iex> {resolved[:zero], resolved[:docs], resolved[:perf], resolved[:fllm]}
      {:universal, {:not_applicable, "no public API"}, :applicable, {:not_applicable, "no UI"}}

  """
  @spec resolve(declaration() | nil, declaration() | nil) :: applicability()
  def resolve(milestone, issue \\ nil) do
    milestone = milestone || empty()
    issue = issue || empty()
    universal = milestone.universal || universal()

    base =
      registry()
      |> Map.new(fn pillar ->
        {pillar, if(pillar in universal, do: :universal, else: :unknown)}
      end)

    base
    |> apply_declaration(milestone)
    |> apply_declaration(issue)
  end

  @doc """
  Wired pillars whose class is still `:unknown` — the ones an autonomous
  executor cannot decide on its own.

  ## Examples

      iex> Prismatic.Milestones.Doctrine.unclassified(%{zero: :unknown, fast: :unknown, seal: :applicable})
      [:zero]

  """
  @spec unclassified(applicability()) :: [atom()]
  def unclassified(applicability) do
    wired = wired()

    applicability
    |> Enum.filter(fn {pillar, class} -> class == :unknown and pillar in wired end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.sort()
  end

  @doc """
  Waivers without a rationale (an empty string counts as missing).

  ## Examples

      iex> Prismatic.Milestones.Doctrine.unjustified_waivers(%{seal: {:not_applicable, ""}, perf: {:not_applicable, "no hot path"}})
      [:seal]

  """
  @spec unjustified_waivers(applicability()) :: [atom()]
  def unjustified_waivers(applicability) do
    applicability
    |> Enum.filter(fn
      {_pillar, {:not_applicable, rationale}} -> String.trim(rationale || "") == ""
      _other -> false
    end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.sort()
  end

  @doc """
  Pillars that require a concrete validation (universal + applicable, wired
  only) and the canonical command that validates each of them.

  ## Examples

      iex> Prismatic.Milestones.Doctrine.validation_commands(%{zero: :universal, docs: :applicable, fast: :applicable, perf: :unknown})
      [{:docs, "mix check.doctrines --pillar docs --changed"}, {:zero, "mix check.doctrines --pillar zero --changed"}]

  """
  @spec validation_commands(applicability()) :: [{atom(), String.t()}]
  def validation_commands(applicability) do
    wired = wired()

    applicability
    |> Enum.filter(fn {pillar, class} ->
      class in [:universal, :applicable] and pillar in wired
    end)
    |> Enum.map(fn {pillar, _class} ->
      {pillar, "mix check.doctrines --pillar #{pillar} --changed"}
    end)
    |> Enum.sort()
  end

  @doc """
  Renders a class for humans.

  ## Examples

      iex> Prismatic.Milestones.Doctrine.describe({:not_applicable, "no UI"})
      "not applicable — no UI"
      iex> Prismatic.Milestones.Doctrine.describe(:universal)
      "universal"

  """
  @spec describe(class()) :: String.t()
  def describe({:not_applicable, rationale}), do: "not applicable — #{rationale}"
  def describe(class) when is_atom(class), do: Atom.to_string(class)

  @doc "An empty declaration."
  @spec empty() :: declaration()
  def empty, do: %{universal: nil, applicable: [], not_applicable: %{}}

  # -- private ------------------------------------------------------------------

  defp apply_declaration(applicability, declaration) do
    applicability
    |> apply_list(declaration.applicable, :applicable)
    |> apply_waivers(declaration.not_applicable)
  end

  defp apply_list(applicability, pillars, class) do
    Enum.reduce(pillars, applicability, fn pillar, acc ->
      if Map.has_key?(acc, pillar), do: Map.put(acc, pillar, class), else: acc
    end)
  end

  defp apply_waivers(applicability, waivers) do
    Enum.reduce(waivers, applicability, fn {pillar, rationale}, acc ->
      if Map.has_key?(acc, pillar),
        do: Map.put(acc, pillar, {:not_applicable, rationale}),
        else: acc
    end)
  end

  defp pillar_list(raw) do
    raw
    |> Attrs.string_list()
    |> Enum.reduce({[], []}, fn name, {known, unknown} ->
      case lookup(name) do
        {:ok, pillar} -> {[pillar | known], unknown}
        :error -> {known, [name | unknown]}
      end
    end)
    |> then(fn {known, unknown} -> {Enum.reverse(known), Enum.reverse(unknown)} end)
  end

  defp pillar_map(raw) do
    raw
    |> Attrs.map()
    |> Enum.reduce({%{}, []}, fn {name, rationale}, {known, unknown} ->
      case lookup(Attrs.string(name, "")) do
        {:ok, pillar} -> {Map.put(known, pillar, Attrs.string(rationale, "")), unknown}
        :error -> {known, [Attrs.string(name, "") | unknown]}
      end
    end)
    |> then(fn {known, unknown} -> {known, Enum.reverse(unknown)} end)
  end

  defp lookup(name) when is_binary(name) do
    normalized = name |> String.trim() |> String.downcase()

    case Enum.find(registry(), &(Atom.to_string(&1) == normalized)) do
      nil -> :error
      pillar -> {:ok, pillar}
    end
  end
end
