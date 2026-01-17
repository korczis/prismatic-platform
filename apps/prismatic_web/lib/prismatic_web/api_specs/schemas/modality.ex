defmodule PrismaticWeb.ApiSpecs.Schemas.Modality do
  @moduledoc """
  OpenAPI schema for Modality entity.
  """
  alias OpenApiSpex.Schema

  @behaviour OpenApiSpex.Schema

  @impl true
  def schema do
    %Schema{
      title: "Modality",
      description: "Represents an observable behavioral dimension",
      type: :object,
      properties: %{
        name: %Schema{type: :string, description: "Modality name"},
        category: %Schema{type: :string, description: "Modality category"},
        description: %Schema{type: :string, description: "Description of the modality"},
        module: %Schema{type: :string, description: "Elixir module implementing the modality"}
      },
      required: [:name, :category],
      example: %{
        "name" => "vocabulary_complexity",
        "category" => "verbal_communication",
        "description" => "Complexity of vocabulary used in communication",
        "module" => "PrismaticModalities.VerbalCommunication.VocabularyComplexity"
      }
    }
  end
end
