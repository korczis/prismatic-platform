# OTEL:NO_LOGGING_OK - Pre-existing gap, change was moduledoc or atom fix only
# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.TraitModalityBrowserController do
  @moduledoc """
  REST API controller for browsing traits and modalities with search and filtering.
  """
  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Prismatic.Traits
  alias PrismaticWeb.ApiSpecs.Schemas.Modality
  alias PrismaticWeb.ApiSpecs.Schemas.Trait

  @compile {:no_warn_undefined, [PrismaticModalities]}

  tags(["traits", "modalities"])

  operation(:index_traits,
    summary: "List all traits",
    responses: [
      ok: {"Trait list", "application/json", [Trait]}
    ]
  )

  def index_traits(conn, _params) do
    traits = Traits.list_traits()
    json(conn, traits)
  end

  operation(:index_modalities,
    summary: "List all modalities",
    responses: [
      ok: {"Modality list", "application/json", [Modality]}
    ]
  )

  def index_modalities(conn, _params) do
    modalities =
      Enum.map(PrismaticModalities.all(), fn mod ->
        %{
          name: to_string(mod.name()),
          category: to_string(mod.category()),
          description: mod.description(),
          module: to_string(mod)
        }
      end)

    json(conn, modalities)
  end

  operation(:index_categories,
    summary: "List modality categories",
    responses: [
      ok: {"Category list", "application/json", [String]}
    ]
  )

  def index_categories(conn, _params) do
    categories = PrismaticModalities.categories()
    json(conn, categories)
  end
end
