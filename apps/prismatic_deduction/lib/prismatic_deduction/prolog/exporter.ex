defmodule PrismaticDeduction.Prolog.Exporter do
  @moduledoc """
  Exports deduction graphs to Prolog-compatible format for logic programming.

  This module enables interoperability with Prolog systems by:
  - Converting claims to Prolog facts
  - Converting relations to Prolog rules
  - Generating query predicates for logical inference
  - Supporting standard Prolog syntax (ISO Prolog compatible)

  ## Features

  - Full graph export to Prolog knowledge base
  - Incremental fact generation
  - Query generation for common deduction patterns
  - Support for negation as failure semantics

  ## Example

      iex> graph = PrismaticDeduction.Graph.new()
      iex> prolog = PrismaticDeduction.Prolog.Exporter.export(graph)
      iex> is_binary(prolog)
      true
  """

  alias PrismaticDeduction.{Graph, Claim, Relation, Findings}

  @type export_options :: [
          include_header: boolean(),
          include_queries: boolean(),
          negation_style: :naf | :classical,
          module_name: String.t() | nil
        ]

  @doc """
  Exports a complete deduction graph to Prolog format.

  ## Options

  - `:include_header` - Include module header and comments (default: true)
  - `:include_queries` - Include common query predicates (default: true)
  - `:negation_style` - `:naf` for negation-as-failure, `:classical` for explicit negation (default: `:naf`)
  - `:module_name` - Optional Prolog module name

  ## Examples

      iex> graph = PrismaticDeduction.Graph.new()
      iex> prolog = PrismaticDeduction.Prolog.Exporter.export(graph)
      iex> String.contains?(prolog, "%% Claims")
      true
  """
  @spec export(Graph.t(), export_options()) :: String.t()
  def export(%Graph{} = graph, opts \\ []) do
    include_header = Keyword.get(opts, :include_header, true)
    include_queries = Keyword.get(opts, :include_queries, true)
    negation_style = Keyword.get(opts, :negation_style, :naf)
    module_name = Keyword.get(opts, :module_name)

    sections = []

    # Header
    sections =
      if include_header do
        [generate_header(module_name) | sections]
      else
        sections
      end

    # Claims as facts
    claim_facts = export_claims(graph)
    sections = [claim_facts | sections]

    # Relations as rules
    relation_rules = export_relations(graph, negation_style)
    sections = [relation_rules | sections]

    # Query predicates
    sections =
      if include_queries do
        queries = generate_query_predicates()
        [queries | sections]
      else
        sections
      end

    sections
    |> Enum.reverse()
    |> Enum.join("\n\n")
  end

  @doc """
  Exports claims as Prolog facts.

  ## Examples

      iex> graph = PrismaticDeduction.Graph.new()
      iex> facts = PrismaticDeduction.Prolog.Exporter.export_claims(graph)
      iex> is_binary(facts)
      true
  """
  @spec export_claims(Graph.t()) :: String.t()
  def export_claims(%Graph{} = graph) do
    claims = Graph.all_claims(graph)

    facts =
      claims
      |> Enum.map(&claim_to_fact/1)
      |> Enum.join("\n")

    """
    %% Claims (Facts)
    %% Format: claim(Id, Subject, Predicate, Object, Polarity, Confidence, Scope).

    #{facts}
    """
  end

  @doc """
  Exports relations as Prolog rules.

  ## Examples

      iex> graph = PrismaticDeduction.Graph.new()
      iex> rules = PrismaticDeduction.Prolog.Exporter.export_relations(graph)
      iex> is_binary(rules)
      true
  """
  @spec export_relations(Graph.t(), atom()) :: String.t()
  def export_relations(%Graph{} = graph, negation_style \\ :naf) do
    relations = Graph.all_relations(graph)

    rules =
      relations
      |> Enum.map(&relation_to_rule(&1, negation_style))
      |> Enum.join("\n")

    """
    %% Relations (Rules)
    %% Relation types: implies, contradicts, requires, supports

    #{rules}
    """
  end

  @doc """
  Converts a single claim to a Prolog fact.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      iex> fact = PrismaticDeduction.Prolog.Exporter.claim_to_fact(claim)
      iex> String.contains?(fact, "claim(")
      true
  """
  @spec claim_to_fact(Claim.t()) :: String.t()
  def claim_to_fact(%Claim{} = claim) do
    id = prolog_atom(claim.id)
    subject = prolog_term(claim.subject)
    predicate = prolog_atom(claim.predicate)
    object = prolog_term(claim.object)
    polarity = prolog_atom(claim.polarity)
    confidence = Float.round(claim.confidence, 4)
    scope = prolog_term(claim.scope)

    "claim(#{id}, #{subject}, #{predicate}, #{object}, #{polarity}, #{confidence}, #{scope})."
  end

  @doc """
  Converts a relation to a Prolog rule.

  ## Examples

      iex> {:ok, rel} = PrismaticDeduction.Relation.new(%{from_id: "c1", to_id: "c2", type: :implies})
      iex> rule = PrismaticDeduction.Prolog.Exporter.relation_to_rule(rel)
      iex> String.contains?(rule, ":-")
      true
  """
  @spec relation_to_rule(Relation.t(), atom()) :: String.t()
  def relation_to_rule(%Relation{} = relation, negation_style \\ :naf) do
    from = prolog_atom(relation.from_id)
    to = prolog_atom(relation.to_id)
    weight = Float.round(relation.weight, 4)

    case relation.type do
      :implies ->
        """
        %% #{from} implies #{to} [weight: #{weight}]
        implies(#{from}, #{to}, #{weight}).
        holds(#{to}) :- holds(#{from}), implies(#{from}, #{to}, W), W >= 0.5.
        """

      :contradicts ->
        negation = if negation_style == :naf, do: "\\+", else: "not"

        """
        %% #{from} contradicts #{to} [weight: #{weight}]
        contradicts(#{from}, #{to}, #{weight}).
        contradiction(#{from}, #{to}) :- holds(#{from}), holds(#{to}), contradicts(#{from}, #{to}, _).
        valid_state :- #{negation} contradiction(_, _).
        """

      :requires ->
        """
        %% #{from} requires #{to} [weight: #{weight}]
        requires(#{from}, #{to}, #{weight}).
        missing_requirement(#{from}, #{to}) :- holds(#{from}), requires(#{from}, #{to}, _), \\+ holds(#{to}).
        """

      :supports ->
        """
        %% #{from} supports #{to} [weight: #{weight}]
        supports(#{from}, #{to}, #{weight}).
        supported(#{to}) :- supports(_, #{to}, W), W >= 0.5.
        """
    end
  end

  @doc """
  Generates Prolog queries for findings analysis.

  ## Examples

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> queries = PrismaticDeduction.Prolog.Exporter.findings_to_queries(findings)
      iex> is_binary(queries)
      true
  """
  @spec findings_to_queries(Findings.t()) :: String.t()
  def findings_to_queries(%Findings{} = findings) do
    queries = []

    # Contradiction queries
    contradiction_queries =
      for c <- findings.contradictions do
        from = prolog_atom(c.source_id)
        to = prolog_atom(c.target_id)
        "?- contradiction(#{from}, #{to}).  %% Expected: true (#{c.rule})"
      end

    # Missing requirement queries
    missing_queries =
      for m <- findings.missing_requirements do
        from = prolog_atom(m.source_id)
        missing = prolog_atom(m.missing_id)
        "?- missing_requirement(#{from}, #{missing}).  %% Expected: true (#{m.rule})"
      end

    (queries ++ contradiction_queries ++ missing_queries)
    |> Enum.join("\n")
  end

  @doc """
  Generates a query predicate for checking a specific claim.

  ## Examples

      iex> query = PrismaticDeduction.Prolog.Exporter.generate_claim_query("c1")
      iex> String.contains?(query, "claim(")
      true
  """
  @spec generate_claim_query(String.t()) :: String.t()
  def generate_claim_query(claim_id) do
    id = prolog_atom(claim_id)
    "?- claim(#{id}, Subject, Predicate, Object, Polarity, Confidence, Scope)."
  end

  @doc """
  Validates that generated Prolog code has required documentation elements.

  Checks for:
  - File-level header comment (`%%`)
  - Generator attribution
  - Generation timestamp
  - Predicate signatures documentation
  - Section structure with `%%` separators

  ## Examples

      iex> code = "%% Generator: Test\\n%% Generated: 2026-01-01\\n%% claim/7\\nclaim(c1, a, b, c, pos, 1.0, g)."
      iex> {:ok, result} = PrismaticDeduction.Prolog.Exporter.validate_documentation(code)
      iex> result.header
      true
  """
  @spec validate_documentation(String.t()) ::
          {:ok, map()} | {:error, atom() | {atom(), [atom()]}}
  def validate_documentation(""), do: {:error, :empty_code}
  def validate_documentation(nil), do: {:error, :nil_code}

  def validate_documentation(code) when is_binary(code) do
    checks = %{
      header: String.contains?(code, "%%"),
      generator: String.contains?(code, "Generator") or String.contains?(code, "Exporter"),
      timestamp:
        Regex.match?(~r/\d{4}-\d{2}-\d{2}/, code) or String.contains?(code, "Generated"),
      predicates:
        String.contains?(code, "claim/7") or String.contains?(code, "entity/1") or
          String.contains?(code, "Predicate"),
      sections:
        length(Regex.scan(~r/^%%\s*={5,}/m, code)) >= 1 or String.contains?(code, "---")
    }

    missing =
      [:header, :generator, :timestamp]
      |> Enum.reject(fn key -> Map.get(checks, key) end)

    if missing == [] do
      {:ok, checks}
    else
      {:error, {:missing_documentation, missing}}
    end
  end

  @doc """
  Validates that generated Prolog code is syntactically plausible.

  ## Examples

      iex> PrismaticDeduction.Prolog.Exporter.validate_syntax("claim(c1, alice, age, 25, pos, 1.0, global).")
      {:ok, :valid}

      iex> PrismaticDeduction.Prolog.Exporter.validate_syntax("")
      {:error, :empty_code}
  """
  @spec validate_syntax(String.t()) :: {:ok, :valid} | {:error, atom()}
  def validate_syntax(""), do: {:error, :empty_code}
  def validate_syntax(nil), do: {:error, :nil_code}

  def validate_syntax(code) when is_binary(code) do
    cond do
      not balanced_parentheses?(code) ->
        {:error, :unbalanced_parentheses}

      unmatched_quotes?(code) ->
        {:error, :unmatched_quotes}

      true ->
        {:ok, :valid}
    end
  end

  # Private helpers

  @spec generate_header(String.t() | nil) :: String.t()
  defp generate_header(nil) do
    """
    %% ============================================================================
    %% PrismaticDeduction Prolog Knowledge Base Export
    %% ============================================================================
    %%
    %% Generator:  PrismaticDeduction.Prolog.Exporter
    %% Generated:  #{DateTime.utc_now() |> DateTime.to_iso8601()}
    %% Format:     ISO Prolog compatible
    %%
    %% --- Purpose ---
    %% This file contains a Prolog knowledge base exported from the Prismatic
    %% Deduction Engine. It encodes claims as facts and relations as inference
    %% rules, enabling logical reasoning over the deduction graph.
    %%
    %% --- Predicate Signatures ---
    %%   claim/7            - claim(Id, Subject, Predicate, Object, Polarity, Confidence, Scope)
    %%   implies/3          - implies(FromId, ToId, Weight)
    %%   contradicts/3      - contradicts(FromId, ToId, Weight)
    %%   requires/3         - requires(FromId, ToId, Weight)
    %%   supports/3         - supports(FromId, ToId, Weight)
    %%   holds/1            - holds(ClaimId) - asserted for active claims
    %%   contradiction/2    - contradiction(A, B) - derived from contradicts/3
    %%   missing_requirement/2 - missing_requirement(A, B) - derived from requires/3
    %%
    %% --- Semantics ---
    %%   Claims are ground facts representing knowledge assertions.
    %%   Relations are rules connecting claims with typed relationships:
    %%     - implies:     If source holds, target should hold (forward chaining)
    %%     - contradicts: Source and target cannot both hold (consistency check)
    %%     - requires:    Source holding requires target to exist (completeness check)
    %%     - supports:    Source provides evidence for target (confidence boosting)
    %%
    %% --- Usage ---
    %%   ?- claim(Id, Subject, age, _, pos, C, _), C >= 0.8.
    %%   ?- holds(claim_id).
    %%   ?- contradiction(A, B).
    %%
    %% ============================================================================

    %% Dynamic predicates (can be asserted/retracted at runtime)
    :- dynamic(claim/7).
    :- dynamic(implies/3).
    :- dynamic(contradicts/3).
    :- dynamic(requires/3).
    :- dynamic(supports/3).
    :- dynamic(holds/1).
    """
  end

  defp generate_header(module_name) do
    """
    %% ============================================================================
    %% PrismaticDeduction Prolog Knowledge Base Export
    %% ============================================================================
    %%
    %% Module:     #{module_name}
    %% Generator:  PrismaticDeduction.Prolog.Exporter
    %% Generated:  #{DateTime.utc_now() |> DateTime.to_iso8601()}
    %% Format:     ISO Prolog compatible (module system)
    %%
    %% --- Purpose ---
    %% This file contains a modular Prolog knowledge base exported from the
    %% Prismatic Deduction Engine. The module encapsulates claims and relations
    %% for isolated logical reasoning.
    %%
    %% --- Exported Predicates ---
    %%   claim/7            - Ground facts: claim(Id, Subject, Pred, Obj, Pol, Conf, Scope)
    %%   implies/3          - Implication relation: implies(From, To, Weight)
    %%   contradicts/3      - Contradiction relation: contradicts(From, To, Weight)
    %%   requires/3         - Requirement relation: requires(From, To, Weight)
    %%   supports/3         - Support relation: supports(From, To, Weight)
    %%   holds/1            - Active claim assertion: holds(ClaimId)
    %%   contradiction/2    - Derived: two claims that cannot coexist
    %%   missing_requirement/2 - Derived: required claim that is absent
    %%
    %% --- Usage ---
    %%   ?- use_module('#{module_name}').
    %%   ?- claim(Id, _, age, _, pos, C, _), C >= 0.8.
    %%   ?- contradiction(A, B).
    %%
    %% ============================================================================

    :- module(#{prolog_atom(module_name)}, [
        claim/7,
        implies/3,
        contradicts/3,
        requires/3,
        supports/3,
        holds/1,
        contradiction/2,
        missing_requirement/2
    ]).

    :- dynamic(holds/1).
    """
  end

  @spec generate_query_predicates() :: String.t()
  defp generate_query_predicates do
    """
    %% ============================================================
    %% Query Predicates
    %% ============================================================

    %% Find all contradictions
    all_contradictions(Contradictions) :-
        findall((A, B), contradiction(A, B), Contradictions).

    %% Find all missing requirements
    all_missing_requirements(Missing) :-
        findall((A, B), missing_requirement(A, B), Missing).

    %% Check if knowledge base is consistent
    is_consistent :-
        \\+ contradiction(_, _).

    %% Find claims by subject
    claims_about(Subject, Claims) :-
        findall(claim(Id, Subject, P, O, Pol, C, S),
                claim(Id, Subject, P, O, Pol, C, S),
                Claims).

    %% Find claims by predicate
    claims_with_predicate(Predicate, Claims) :-
        findall(claim(Id, S, Predicate, O, Pol, C, Sc),
                claim(Id, S, Predicate, O, Pol, C, Sc),
                Claims).

    %% Find high-confidence claims (>= 0.8)
    high_confidence_claims(Claims) :-
        findall(claim(Id, S, P, O, Pol, C, Sc),
                (claim(Id, S, P, O, Pol, C, Sc), C >= 0.8),
                Claims).

    %% Transitive implication
    implies_transitive(A, C) :-
        implies(A, B, W1), W1 >= 0.5,
        implies(B, C, W2), W2 >= 0.5.

    implies_transitive(A, C) :-
        implies(A, C, W), W >= 0.5.
    """
  end

  @spec prolog_atom(term()) :: String.t()
  defp prolog_atom(value) when is_atom(value) do
    value
    |> Atom.to_string()
    |> sanitize_prolog_atom()
  end

  defp prolog_atom(value) when is_binary(value) do
    sanitize_prolog_atom(value)
  end

  defp prolog_atom(value) do
    value
    |> inspect()
    |> sanitize_prolog_atom()
  end

  @spec prolog_term(term()) :: String.t()
  defp prolog_term(value) when is_atom(value), do: prolog_atom(value)
  defp prolog_term(value) when is_binary(value), do: "'#{escape_prolog_string(value)}'"
  defp prolog_term(value) when is_number(value), do: to_string(value)

  defp prolog_term(value) when is_list(value),
    do: "[#{Enum.map_join(value, ", ", &prolog_term/1)}]"

  defp prolog_term({tag, content}) when is_atom(tag) do
    "#{prolog_atom(tag)}(#{prolog_term(content)})"
  end

  defp prolog_term(value), do: "'#{escape_prolog_string(inspect(value))}'"

  @spec sanitize_prolog_atom(String.t()) :: String.t()
  defp sanitize_prolog_atom(string) do
    sanitized =
      string
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_]/, "_")

    # Ensure it starts with lowercase letter
    if String.match?(sanitized, ~r/^[a-z]/) do
      sanitized
    else
      "c_#{sanitized}"
    end
  end

  @spec escape_prolog_string(String.t()) :: String.t()
  defp escape_prolog_string(string) do
    string
    |> String.replace("\\", "\\\\")
    |> String.replace("'", "\\'")
  end

  @spec balanced_parentheses?(String.t()) :: boolean()
  defp balanced_parentheses?(code) do
    open = code |> String.graphemes() |> Enum.count(&(&1 == "("))
    close = code |> String.graphemes() |> Enum.count(&(&1 == ")"))
    open == close
  end

  @spec unmatched_quotes?(String.t()) :: boolean()
  defp unmatched_quotes?(code) do
    single_quotes = code |> String.graphemes() |> Enum.count(&(&1 == "'"))
    rem(single_quotes, 2) != 0
  end
end
