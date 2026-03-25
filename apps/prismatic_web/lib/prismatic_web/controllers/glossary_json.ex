defmodule PrismaticWeb.GlossaryJSON do
  @moduledoc """
  JSON view for glossary API responses.

  Renders glossary terms from Meilisearch-backed maps in consistent API format.
  """

  @doc """
  Renders a list of glossary terms.
  """
  @spec index(%{terms: [map()]}) :: map()
  def index(%{terms: terms}) do
    %{
      terms: Enum.map(terms, &term_summary/1),
      count: Enum.count(terms)
    }
  end

  @doc """
  Renders a single glossary term with full details.
  """
  @spec show(%{term: map()}) :: map()
  def show(%{term: term}) do
    %{term: term_details(term)}
  end

  defp term_summary(term) do
    %{
      id: Map.get(term, :id),
      slug: Map.get(term, :id),
      title: Map.get(term, :title),
      domain: Map.get(term, :domain),
      complexity: Map.get(term, :complexity),
      tags: Map.get(term, :tags, []),
      date_created: Map.get(term, :date_created),
      date_updated: Map.get(term, :date_updated)
    }
  end

  defp term_details(term) do
    %{
      id: Map.get(term, :id),
      slug: Map.get(term, :id),
      title: Map.get(term, :title),
      description: Map.get(term, :description),
      domain: Map.get(term, :domain),
      complexity: Map.get(term, :complexity),
      category: Map.get(term, :category),
      stability: Map.get(term, :stability),
      tags: Map.get(term, :tags, []),
      related_terms: Map.get(term, :related_terms, []),
      beam_related: Map.get(term, :beam_related, false),
      security_relevant: Map.get(term, :security_relevant, false),
      content_length: Map.get(term, :content_length, 0),
      date_created: Map.get(term, :date_created),
      date_updated: Map.get(term, :date_updated)
    }
  end
end
