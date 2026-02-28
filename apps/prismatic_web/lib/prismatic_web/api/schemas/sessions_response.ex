defmodule PrismaticWeb.API.Schemas.SessionsResponse do
  @moduledoc """
  OpenApiSpex schema for listing active sessions.

  Returns all currently active validation sessions.

  ## Example

      {
        "sessions": [
          "val-1728000000000-1",
          "val-1728000001000-2",
          "val-1728000002000-3"
        ],
        "count": 3
      }
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "SessionsResponse",
    description: "List of active validation sessions",
    type: :object,
    properties: %{
      sessions: %Schema{
        type: :array,
        items: %Schema{type: :string},
        description: "Array of session identifiers",
        example: ["val-1728000000000-1", "val-1728000001000-2", "val-1728000002000-3"]
      },
      count: %Schema{
        type: :integer,
        description: "Total number of active sessions",
        example: 3
      }
    },
    required: [:sessions, :count],
    example: %{
      "sessions" => ["val-1728000000000-1", "val-1728000001000-2", "val-1728000002000-3"],
      "count" => 3
    }
  })
end
