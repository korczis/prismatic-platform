defmodule PrismaticWeb.API.Schemas.ValidationRequest do
  @moduledoc """
  OpenApiSpex schema for validation request.

  Defines the request schema for submitting a validation request to the
  tri-modal validation orchestrator.

  ## Example

      {
        "investigation_id": "inv-123",
        "validation_type": "tri_modal",
        "inputs": {
          "prolog": {
            "facts": ["company(navigara, active)", "location(navigara, amsterdam)"],
            "rules": ["verified(X) :- company(X, active), location(X, Y)"],
            "query": "verified(navigara)"
          },
          "lean": {
            "theorem": "theorem company_exists (c : Company) : active c = true",
            "proof": "by refl",
            "axioms": []
          },
          "nabla": {
            "claim": "Alice knows that Navigara is active",
            "evidence": ["company_registry", "website", "linkedin"],
            "belief_strength": 0.95,
            "justification": "strong"
          }
        },
        "options": []
      }
  """

  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "ValidationRequest",
    description: "Request schema for tri-modal validation",
    type: :object,
    properties: %{
      investigation_id: %Schema{
        type: :string,
        description: "Unique identifier for the investigation",
        example: "inv-123"
      },
      validation_type: %Schema{
        type: :string,
        description: "Type of validation to perform",
        enum: ["tri_modal", "prolog_only", "lean_only", "nabla_only"],
        example: "tri_modal"
      },
      inputs: %Schema{
        type: :object,
        description: "Inputs for each validation adapter",
        properties: %{
          prolog: %Schema{
            type: :object,
            nullable: true,
            description: "Prolog logical consistency validation inputs",
            properties: %{
              facts: %Schema{
                type: :array,
                items: %Schema{type: :string},
                description: "List of Prolog facts",
                example: ["company(navigara, active)", "location(navigara, amsterdam)"]
              },
              rules: %Schema{
                type: :array,
                items: %Schema{type: :string},
                description: "List of Prolog rules",
                example: ["verified(X) :- company(X, active), location(X, Y)"]
              },
              query: %Schema{
                type: :string,
                description: "Query to validate",
                example: "verified(navigara)"
              }
            }
          },
          lean: %Schema{
            type: :object,
            nullable: true,
            description: "Lean4 formal proof validation inputs",
            properties: %{
              theorem: %Schema{
                type: :string,
                description: "Theorem statement to prove",
                example: "theorem company_exists (c : Company) : active c = true"
              },
              proof: %Schema{
                type: :string,
                description: "Proof tactics",
                example: "by refl"
              },
              axioms: %Schema{
                type: :array,
                items: %Schema{type: :string},
                description: "Additional axioms",
                example: []
              }
            }
          },
          nabla: %Schema{
            type: :object,
            nullable: true,
            description: "Nabla epistemic validation inputs",
            properties: %{
              claim: %Schema{
                type: :string,
                description: "Epistemic claim to validate",
                example: "Alice knows that Navigara is active"
              },
              evidence: %Schema{
                type: :array,
                items: %Schema{type: :string},
                description: "Supporting evidence",
                example: ["company_registry", "website", "linkedin"]
              },
              belief_strength: %Schema{
                type: :number,
                format: :float,
                minimum: 0.0,
                maximum: 1.0,
                description: "Strength of belief (0.0-1.0)",
                example: 0.95
              },
              justification: %Schema{
                type: :string,
                description: "Justification level",
                enum: ["strong", "moderate", "adequate", "none"],
                example: "strong"
              }
            }
          }
        }
      },
      options: %Schema{
        type: :array,
        items: %Schema{type: :string},
        description: "Additional options for validation",
        example: []
      }
    },
    required: [:investigation_id, :validation_type, :inputs],
    example: %{
      "investigation_id" => "inv-123",
      "validation_type" => "tri_modal",
      "inputs" => %{
        "prolog" => %{
          "facts" => ["company(navigara, active)", "location(navigara, amsterdam)"],
          "rules" => ["verified(X) :- company(X, active), location(X, Y)"],
          "query" => "verified(navigara)"
        },
        "lean" => %{
          "theorem" => "theorem company_exists (c : Company) : active c = true",
          "proof" => "by refl",
          "axioms" => []
        },
        "nabla" => %{
          "claim" => "Alice knows that Navigara is active",
          "evidence" => ["company_registry", "website", "linkedin"],
          "belief_strength" => 0.95,
          "justification" => "strong"
        }
      },
      "options" => []
    }
  })
end
