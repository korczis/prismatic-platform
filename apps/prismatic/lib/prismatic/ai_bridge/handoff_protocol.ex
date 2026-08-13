defmodule Prismatic.AIBridge.HandoffProtocol do
  @moduledoc """
  Build and validate handoff request/response payloads against the canonical
  JSON Schemas (`Prismatic.AIBridge.Schemas`).

  Validation runs before dispatch and after a response is received. An unknown
  *major* schema version is rejected outright; a structurally invalid payload is
  never silently treated as valid.
  """

  alias Prismatic.AIBridge.{Budget, Handoff, Mission, Participant, Schemas}

  @current_major "1"

  @doc """
  Build a request payload (string-keyed map, JSON-ready) from domain structs.

  ## Examples

      iex> mission = Prismatic.AIBridge.Mission.new(title: "t")
      iex> from = Prismatic.AIBridge.Participant.new(:system)
      iex> to = Prismatic.AIBridge.Participant.new(:openai_responses)
      iex> h = Prismatic.AIBridge.Handoff.new(:analyze, mission_id: mission.id)
      iex> payload = Prismatic.AIBridge.HandoffProtocol.build_request(h, mission, from, to)
      iex> Prismatic.AIBridge.HandoffProtocol.validate_request(payload)
      :ok
  """
  @spec build_request(Handoff.t(), Mission.t(), Participant.t(), Participant.t()) :: map()
  def build_request(
        %Handoff{} = handoff,
        %Mission{} = mission,
        %Participant{} = from,
        %Participant{} = to
      ) do
    %{
      "schema_version" => Handoff.schema_version(),
      "handoff_id" => handoff.id,
      "mission_id" => mission.id,
      "intent" => Atom.to_string(handoff.intent),
      # Carried so a provider can tell a retry from a first ask — MockClaude
      # already reads it. Nothing increments it yet: bounded re-dispatch on a
      # failed handoff is Phase B, and until then this is always 1. Omitting it
      # entirely was worse, because the field then read as "first attempt" by
      # absence rather than by statement.
      "attempt" => handoff.attempt,
      "from" => %{"participant_id" => from.id, "type" => Atom.to_string(from.type)},
      "to" => %{"participant_id" => to.id, "type" => Atom.to_string(to.type)},
      "mission" => %{
        "objective" => mission.description,
        "scope" => mission.scope,
        "acceptance_criteria" => mission.acceptance_criteria
      },
      "budgets" => budgets(mission.budget),
      "correlation" => %{
        "correlation_id" => handoff.correlation_id,
        "causation_id" => handoff.causation_id
      }
    }
  end

  # `Budget` documents and tests nil as "unlimited" for any dimension, but the
  # committed schema types max_turns/max_tokens as integer and max_cost as
  # number, with no null alternative. Emitting the nil verbatim made a mission
  # with an unlimited dimension fail validate_request/1 on its very first
  # dispatch — a supported feature of one module breaking the contract of the
  # module that consumes it. An absent key and a null both mean "no limit" to
  # the receiver, so drop it rather than widen the schema and have to defend
  # null against every future consumer.
  @spec budgets(Budget.t()) :: %{optional(String.t()) => number()}
  defp budgets(%Budget{} = budget) do
    %{
      "max_turns" => budget.max_turns,
      "max_tokens" => budget.max_tokens,
      "max_cost" => budget.max_cost
    }
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Map.new()
  end

  @doc "Validate a request payload. Returns `:ok` or `{:error, reasons}`."
  @spec validate_request(map()) :: :ok | {:error, term()}
  def validate_request(payload), do: validate(payload, Schemas.handoff_request())

  @doc "Validate a response payload. Returns `:ok` or `{:error, reasons}`."
  @spec validate_response(map()) :: :ok | {:error, term()}
  def validate_response(payload), do: validate(payload, Schemas.handoff_response())

  defp validate(payload, schema) when is_map(payload) do
    with :ok <- check_major_version(payload) do
      resolved = ExJsonSchema.Schema.resolve(schema)

      case ExJsonSchema.Validator.validate(resolved, payload) do
        :ok -> :ok
        {:error, errors} -> {:error, {:schema_invalid, normalize_errors(errors)}}
      end
    end
  end

  defp validate(_payload, _schema), do: {:error, :payload_not_a_map}

  defp check_major_version(%{"schema_version" => version}) when is_binary(version) do
    case String.split(version, ".") do
      [@current_major | _] -> :ok
      [major | _] -> {:error, {:unsupported_schema_major, major}}
      _ -> {:error, {:invalid_schema_version, version}}
    end
  end

  defp check_major_version(_payload), do: {:error, :missing_schema_version}

  defp normalize_errors(errors) do
    Enum.map(errors, fn
      {message, path} -> %{message: message, path: path}
      other -> %{message: inspect(other), path: nil}
    end)
  end
end
