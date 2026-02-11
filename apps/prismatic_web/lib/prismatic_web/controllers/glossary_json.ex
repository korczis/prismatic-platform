defmodule PrismaticWeb.GlossaryJSON do
  @moduledoc """
  JSON view for glossary API responses.

  Renders glossary terms in consistent API format for Academy composition.
  """

  alias PrismaticWeb.Schemas.GlossaryTerm

  @doc """
  Renders a list of glossary terms.
  """
  def index(%{terms: terms}) do
    %{
      terms: Enum.map(terms, &term_summary/1),
      count: length(terms)
    }
  end

  @doc """
  Renders a single glossary term with full details.
  """
  def show(%{term: term}) do
    %{term: term_details(term)}
  end

  # Render term summary for list views
  defp term_summary(%GlossaryTerm{} = term) do
    %{
      id: term.id,
      slug: term.slug,
      title: term.title,
      domain: term.domain,
      complexity_level: term.complexity_level,
      ui_config: term.ui_config,
      tags: term.tags,
      inserted_at: term.inserted_at,
      updated_at: term.updated_at
    }
  end

  # Render full term details for single term view
  defp term_details(%GlossaryTerm{} = term) do
    %{
      id: term.id,
      slug: term.slug,
      title: term.title,
      definition: term.definition,
      domain: term.domain,
      complexity_level: term.complexity_level,
      ui_config: term.ui_config,
      tags: term.tags,
      related_terms: term.related_terms,
      academy_available: GlossaryTerm.has_academy_content?(term),
      labs_available: GlossaryTerm.has_labs_content?(term),
      labs_api_endpoint: GlossaryTerm.labs_api_endpoint(term),
      inserted_at: term.inserted_at,
      updated_at: term.updated_at
    }
  end
end
