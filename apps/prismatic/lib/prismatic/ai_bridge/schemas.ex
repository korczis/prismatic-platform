defmodule Prismatic.AIBridge.Schemas do
  @moduledoc """
  Canonical JSON Schemas for the handoff protocol.

  These maps are the single source of truth; the `.json` files under
  `priv/schemas/ai_bridge/` are generated from them for external tooling
  (see `mix ai.bridge.schemas.export`, planned). Keeping the source of truth in
  code makes schema validation portable and dependency-free at test time.
  """

  @schema_version "1.0.0"

  @handoff_request %{
    "$schema" => "http://json-schema.org/draft-07/schema#",
    "title" => "AIBridge Handoff Request",
    "type" => "object",
    "required" => ["schema_version", "handoff_id", "mission_id", "intent", "from", "to"],
    "additionalProperties" => true,
    "properties" => %{
      "schema_version" => %{"type" => "string", "pattern" => "^\\d+\\.\\d+\\.\\d+$"},
      "handoff_id" => %{"type" => "string"},
      "mission_id" => %{"type" => "string"},
      "intent" => %{
        "type" => "string",
        "enum" =>
          ~w(analyze implement review challenge verify reconcile summarize continue recover)
      },
      "attempt" => %{"type" => "integer", "minimum" => 1},
      "from" => %{
        "type" => "object",
        "required" => ["participant_id", "type"],
        "properties" => %{
          "participant_id" => %{"type" => "string"},
          "type" => %{"type" => "string"}
        }
      },
      "to" => %{
        "type" => "object",
        "required" => ["participant_id", "type"],
        "properties" => %{
          "participant_id" => %{"type" => "string"},
          "type" => %{"type" => "string"}
        }
      },
      "budgets" => %{
        "type" => "object",
        "properties" => %{
          "max_turns" => %{"type" => "integer", "minimum" => 0},
          "max_tokens" => %{"type" => "integer", "minimum" => 0},
          "max_cost" => %{"type" => "number", "minimum" => 0}
        }
      },
      "correlation" => %{
        "type" => "object",
        "properties" => %{
          "correlation_id" => %{"type" => "string"},
          "causation_id" => %{"type" => ["string", "null"]}
        }
      }
    }
  }

  @handoff_response %{
    "$schema" => "http://json-schema.org/draft-07/schema#",
    "title" => "AIBridge Handoff Response",
    "type" => "object",
    "required" => ["schema_version", "handoff_id", "mission_id", "status"],
    "additionalProperties" => true,
    "properties" => %{
      "schema_version" => %{"type" => "string", "pattern" => "^\\d+\\.\\d+\\.\\d+$"},
      "handoff_id" => %{"type" => "string"},
      "mission_id" => %{"type" => "string"},
      "status" => %{
        "type" => "string",
        "enum" => ~w(completed failed rejected needs_context)
      },
      "summary" => %{"type" => "string"},
      "findings" => %{"type" => "array"},
      "claims" => %{"type" => "array"},
      "artifacts" => %{"type" => "array"},
      "usage" => %{
        "type" => "object",
        "properties" => %{
          "input_tokens" => %{"type" => "integer", "minimum" => 0},
          "output_tokens" => %{"type" => "integer", "minimum" => 0},
          "cost" => %{"type" => "number", "minimum" => 0}
        }
      }
    }
  }

  @doc "Current schema version string."
  @spec version() :: String.t()
  def version, do: @schema_version

  @doc "The handoff request JSON Schema (draft-07) as an Elixir map."
  @spec handoff_request() :: map()
  def handoff_request, do: @handoff_request

  @doc "The handoff response JSON Schema (draft-07) as an Elixir map."
  @spec handoff_response() :: map()
  def handoff_response, do: @handoff_response
end
