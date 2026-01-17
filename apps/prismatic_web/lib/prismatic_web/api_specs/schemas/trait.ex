defmodule PrismaticWeb.ApiSpecs.Schemas.Trait do
  @moduledoc """
  OpenAPI schema for Trait entity.
  """
  alias OpenApiSpex.Schema

  @behaviour OpenApiSpex.Schema

  @impl true
  def schema do
    %Schema{
      title: "Trait",
      description: "Represents a static behavioral characteristic of an entity",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Unique identifier"},
        slug: %Schema{type: :string, description: "Unique string identifier"},
        name: %Schema{type: :string, description: "Display name"},
        category: %Schema{type: :string, description: "Trait category (cognitive, social, etc.)"},
        description: %Schema{type: :string, description: "Detailed description of the trait"},
        version: %Schema{type: :string, description: "Version of the trait definition"},
        active: %Schema{type: :boolean, description: "Whether the trait is currently active"}
      },
      required: [:slug, :name, :category],
      example: %{
        "id" => "123e4567-e89b-12d3-a456-426614174000",
        "slug" => "analytical",
        "name" => "Analytical Thinking",
        "category" => "cognitive",
        "description" => "Ability to break down complex problems systematically",
        "version" => "1.0",
        "active" => true
      }
    }
  end
end
