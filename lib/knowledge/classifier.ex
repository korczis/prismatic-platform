defmodule Knowledge.Classifier do
  @moduledoc """
  Classifies a Markdown document into a `Knowledge.Node.document_type()` and
  `kind()` using path conventions and frontmatter — never content-sniffing
  heuristics that could misfire (no "contains the word 'roadmap' => roadmap").

  Path-based rules are listed in priority order (first match wins). Every
  path that doesn't match a rule is `:unknown` — explicit uncertainty beats
  a wrong guess, per spec §2 ("Nejistotu explicitně označ.").
  """

  @path_rules [
    {~r{^docs/adrs?/}i, :adr, :adr},
    {~r{/adr[-_]?\d}i, :adr, :adr},
    {~r{^\.aiad/policies/}, :policy, :policy},
    {~r{^docs/architecture/decisions/}, :adr, :adr},
    {~r{^docs/architecture/}, :architecture, :architecture},
    {~r{^docs/roadmap/}, :roadmap, :roadmap},
    {~r{^docs/reports/}, :report, :report},
    {~r{^docs/research/}, :research, :research},
    {~r{^docs/investigations/}, :investigation, :research},
    {~r{^docs/guides/}, :guide, :guide},
    {~r{^docs/reference/}, :reference, :guide},
    {~r{^docs/specs?/}i, :specification, :specification},
    {~r{^docs/schemas/}, :specification, :specification},
    {~r{^\.aiad/prompts/}, :prompt, :prompt},
    {~r{^docs/prompts/}, :prompt, :prompt},
    {~r{^docs/applications/}, :concept, :concept},
    {~r{^docs/archive/}, :historical, :historical},
    {~r{^apps/[^/]+/README}i, :overview, :component_documentation},
    {~r{^apps/[^/]+/docs/}, :guide, :component_documentation},
    {~r{^README\.md$}i, :overview, :overview},
    {~r{^CHANGELOG\.md$}i, :historical, :historical},
    {~r{^docs/}, :guide, :guide},
    # Any other root-level *.md (AGENTS.md, CLAUDE.md, SECURITY.md,
    # GLOSSARY.md, ...) is a top-level project entry point — kind
    # :overview so Knowledge.VaultPath routes it to Projects/, not the
    # :unknown/:document fallback that would otherwise silently land it in
    # Guides alongside everything else with no clear classification.
    {~r{^[^/]+\.md$}, :overview, :overview}
  ]

  @doc "Returns `{document_type, kind}`."
  @spec classify(String.t()) :: {atom(), atom()}
  def classify(relative_path) do
    case Enum.find(@path_rules, fn {regex, _dt, _kind} -> Regex.match?(regex, relative_path) end) do
      {_regex, document_type, kind} -> {document_type, kind}
      nil -> {:unknown, :document}
    end
  end

  @doc """
  Resolve `status` from frontmatter/bold-line metadata. Never defaults to
  `:active` — an ADR/policy with no discoverable status is `:unknown`.
  """
  @spec status(map(), map()) :: atom()
  def status(yaml, bold) do
    raw =
      Map.get(yaml, "status") ||
        Map.get(bold, "status") ||
        Map.get(yaml, :status)

    normalize_status(raw)
  end

  defp normalize_status(nil), do: :unknown

  defp normalize_status(raw) when is_binary(raw) do
    raw
    |> String.trim()
    |> String.downcase()
    |> strip_bracket_placeholder()
    |> case do
      "accepted" -> :accepted
      "proposed" -> :proposed
      "deprecated" -> :deprecated
      "superseded" -> :superseded
      "active" -> :active
      "draft" -> :proposed
      "" -> :unknown
      _ -> :unknown
    end
  end

  defp normalize_status(_), do: :unknown

  # ADR templates literally contain "[Proposed | Accepted | Deprecated | Superseded]"
  # as unfilled placeholder text — that must classify as :unknown, not a status.
  defp strip_bracket_placeholder(str) do
    if String.starts_with?(str, "["), do: "", else: str
  end
end
