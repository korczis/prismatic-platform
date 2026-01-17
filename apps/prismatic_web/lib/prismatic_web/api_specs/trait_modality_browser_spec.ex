defmodule PrismaticWeb.ApiSpecs.TraitModalityBrowserSpec do
  alias OpenApiSpex.{OpenApi, Server, Info, Paths, Components}
  alias PrismaticWeb.ApiSpecs.Schemas.{Trait, Modality}
  alias PrismaticWeb.Router

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      servers: [
        # Server.from_endpoint(PrismaticWeb.Endpoint) # Can be problematic in some setups, hardcoding or dynamic derivation preferred if missing
        %Server{url: "http://localhost:4000", description: "Local Development Server"}
      ],
      info: %Info{
        title: "Trait and Modalities Browser API",
        version: "1.0",
        description: "API for browsing Traits and Modalities definitions"
      },
      paths: Paths.from_router(Router),
      tags: [],
      components: %Components{
        schemas: %{
          Trait: Trait,
          Modality: Modality
        }
      }
    }
  end
end
