defmodule PrismaticDd.Dataroom.CzechReChecklist do
  @moduledoc """
  Czech real estate due diligence checklist with 10 standard categories.

  Defines the expected document taxonomy for Czech RE transactions, matching
  the structure used in the REDACTED/Nový Zeleneč DD dataroom.

  Each category has a priority level (P0 = critical, P1 = important, P2 = supplementary)
  and a list of expected document items.

  Ported from REDACTED-ai-transformation/config/dd_checklist.json.

  ## Examples

      iex> categories = PrismaticDd.Dataroom.CzechReChecklist.categories()
      iex> length(categories)
      10

      iex> PrismaticDd.Dataroom.CzechReChecklist.category("corporate_structure").name_cs
      "Korporátní struktura, MMA"
  """

  @type priority :: :p0 | :p1 | :p2
  @type category :: %{
          id: String.t(),
          name_cs: String.t(),
          priority: priority(),
          expected_items: [String.t()]
        }

  @categories [
    %{
      id: "business_plan",
      name_cs: "Obchodní plán",
      priority: :p0,
      expected_items: [
        "Business plán",
        "Finanční projekce",
        "Tržní analýza",
        "Harmonogram výstavby"
      ]
    },
    %{
      id: "corporate_structure",
      name_cs: "Korporátní struktura, MMA",
      priority: :p0,
      expected_items: [
        "Výpis z obchodního rejstříku",
        "Společenská smlouva / stanovy",
        "Akcionářské smlouvy",
        "Smlouvy o převodu podílů/akcií",
        "Zástavní smlouvy",
        "Usnesení valných hromad",
        "Plné moci",
        "Schéma vlastnické struktury"
      ]
    },
    %{
      id: "elementary_school",
      name_cs: "Základní škola",
      priority: :p1,
      expected_items: [
        "Soutěžní zadání",
        "Přehled základní školy",
        "Rozhodnutí o výběru"
      ]
    },
    %{
      id: "employment",
      name_cs: "Zaměstnanci",
      priority: :p1,
      expected_items: [
        "Pracovní smlouvy",
        "Organizační struktura",
        "Přehled zaměstnanců"
      ]
    },
    %{
      id: "funding",
      name_cs: "Financování",
      priority: :p1,
      expected_items: [
        "Úvěrové smlouvy",
        "Přehled financování",
        "Zástavy a zajištění"
      ]
    },
    %{
      id: "kindergarten",
      name_cs: "Mateřská škola",
      priority: :p1,
      expected_items: [
        "Přehled mateřské školy",
        "Protokol o předání",
        "Nájemní smlouva"
      ]
    },
    %{
      id: "legal_litigation",
      name_cs: "Právo",
      priority: :p0,
      expected_items: [
        "Přehled soudních sporů",
        "Právní stanoviska",
        "Soudní rozhodnutí",
        "Exekuční řízení"
      ]
    },
    %{
      id: "municipality",
      name_cs: "Obec / Plánovací smlouva",
      priority: :p1,
      expected_items: [
        "Plánovací smlouva s obcí",
        "Memorandum o spolupráci",
        "Vedlejší ujednání"
      ]
    },
    %{
      id: "permitting",
      name_cs: "Územní rozhodnutí / Stavební povolení",
      priority: :p0,
      expected_items: [
        "Územní rozhodnutí",
        "Stavební povolení",
        "EIA rozhodnutí",
        "Vyjádření dotčených orgánů"
      ]
    },
    %{
      id: "technical_infrastructure",
      name_cs: "Technická infrastruktura",
      priority: :p2,
      expected_items: [
        "Inženýrské sítě",
        "Technické zprávy",
        "Smlouvy s dodavateli sítí"
      ]
    }
  ]

  @doc """
  Returns all 10 Czech RE DD categories.

  ## Examples

      iex> cats = PrismaticDd.Dataroom.CzechReChecklist.categories()
      iex> length(cats)
      10
  """
  @spec categories() :: [category()]
  def categories, do: @categories

  @doc """
  Look up a category by its ID.

  ## Examples

      iex> PrismaticDd.Dataroom.CzechReChecklist.category("legal_litigation").name_cs
      "Právo"

      iex> PrismaticDd.Dataroom.CzechReChecklist.category("nonexistent")
      nil
  """
  @spec category(String.t()) :: category() | nil
  def category(id) do
    Enum.find(@categories, &(&1.id == id))
  end

  @doc """
  Returns category IDs only.

  ## Examples

      iex> "business_plan" in PrismaticDd.Dataroom.CzechReChecklist.category_ids()
      true
  """
  @spec category_ids() :: [String.t()]
  def category_ids, do: Enum.map(@categories, & &1.id)

  @doc """
  Returns categories filtered by priority.

  ## Examples

      iex> p0 = PrismaticDd.Dataroom.CzechReChecklist.by_priority(:p0)
      iex> length(p0)
      4
  """
  @spec by_priority(priority()) :: [category()]
  def by_priority(priority) do
    Enum.filter(@categories, &(&1.priority == priority))
  end

  @doc """
  Total expected items across all categories.

  ## Examples

      iex> PrismaticDd.Dataroom.CzechReChecklist.total_expected_items()
      36
  """
  @spec total_expected_items() :: non_neg_integer()
  def total_expected_items do
    @categories |> Enum.map(&length(&1.expected_items)) |> Enum.sum()
  end

  @doc """
  Calculate completeness given a map of `%{category_id => document_count}`.

  Returns `{complete_count, total_expected, pct}`.

  ## Examples

      iex> docs = %{"business_plan" => 3, "legal_litigation" => 2}
      iex> {complete, total, _pct} = PrismaticDd.Dataroom.CzechReChecklist.completeness(docs)
      iex> complete
      2
      iex> total
      10
  """
  @spec completeness(%{String.t() => non_neg_integer()}) ::
          {non_neg_integer(), non_neg_integer(), float()}
  def completeness(category_doc_counts) when is_map(category_doc_counts) do
    total = length(@categories)

    complete =
      @categories
      |> Enum.count(fn cat ->
        Map.get(category_doc_counts, cat.id, 0) > 0
      end)

    pct = if total > 0, do: complete / total * 100.0, else: 0.0
    {complete, total, pct}
  end

  @doc """
  Returns a completeness report per category.

  ## Examples

      iex> docs = %{"business_plan" => 4, "corporate_structure" => 6}
      iex> report = PrismaticDd.Dataroom.CzechReChecklist.completeness_report(docs)
      iex> hd(report).status
      :complete
  """
  @spec completeness_report(%{String.t() => non_neg_integer()}) :: [map()]
  def completeness_report(category_doc_counts) when is_map(category_doc_counts) do
    Enum.map(@categories, fn cat ->
      doc_count = Map.get(category_doc_counts, cat.id, 0)
      expected = length(cat.expected_items)

      %{
        id: cat.id,
        name_cs: cat.name_cs,
        priority: cat.priority,
        doc_count: doc_count,
        expected_count: expected,
        status: if(doc_count > 0, do: :complete, else: :missing),
        coverage_pct: if(expected > 0, do: min(doc_count / expected * 100.0, 100.0), else: 0.0)
      }
    end)
  end
end
