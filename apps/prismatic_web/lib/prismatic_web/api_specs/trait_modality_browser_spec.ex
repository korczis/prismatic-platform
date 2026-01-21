defmodule PrismaticWeb.ApiSpecs.TraitModalityBrowserSpec do
  @moduledoc false
  @behaviour OpenApiSpex.OpenApi

  alias OpenApiSpex.Components
  alias OpenApiSpex.Info
  alias OpenApiSpex.OpenApi
  alias OpenApiSpex.Paths
  alias OpenApiSpex.Server
  alias PrismaticWeb.ApiSpecs.Schemas.Modality
  alias PrismaticWeb.ApiSpecs.Schemas.Trait
  alias PrismaticWeb.Router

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
