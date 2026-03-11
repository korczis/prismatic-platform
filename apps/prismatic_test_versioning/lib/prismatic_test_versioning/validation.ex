defmodule PrismaticTestVersioning.Validation do
  @moduledoc """
  Schema validation for versioned test fixtures.

  Validates fixtures against JSON schemas to ensure:
  - Required fields are present
  - Field types are correct
  - Structure follows conventions
  """

  require Logger

  @type fixture_type :: :queries | :responses | :scenarios

  # Fixture schema definitions
  @query_required_fields ["id", "name"]
  @response_required_fields ["id", "fixture_id"]
  @scenario_required_fields ["id", "name", "steps"]

  @doc """
  Validates all fixtures for a version.
  """
  @spec validate_all(String.t()) :: {:ok, :valid} | {:error, list(map())}
  def validate_all(version) do
    case PrismaticTestVersioning.Loader.load_version(version) do
      {:ok, fixtures} ->
        errors =
          []
          |> validate_fixture_list(Map.get(fixtures, :queries), :queries)
          |> validate_fixture_list(Map.get(fixtures, :responses), :responses)
          |> validate_fixture_list(Map.get(fixtures, :scenarios), :scenarios)

        if Enum.empty?(errors) do
          {:ok, :valid}
        else
          {:error, errors}
        end

      {:error, reason} ->
        {:error, [%{type: :load_error, reason: reason}]}
    end
  end

  @doc """
  Validates a single fixture against its type schema.
  """
  @spec validate_fixture(map(), fixture_type()) :: :ok | {:error, map()}
  def validate_fixture(fixture, type) do
    with :ok <- validate_required_fields(fixture, type),
         :ok <- validate_field_types(fixture, type),
         :ok <- validate_structure(fixture, type) do
      :ok
    else
      {:error, reason} ->
        {:error, %{fixture_id: fixture["id"], type: type, error: reason}}
    end
  end

  @doc """
  Returns the JSON schema for a fixture type.
  """
  @spec get_schema(fixture_type()) :: map()
  def get_schema(:queries) do
    %{
      "type" => "object",
      "required" => @query_required_fields,
      "properties" => %{
        "id" => %{"type" => "string", "minLength" => 1},
        "name" => %{"type" => "string", "minLength" => 1},
        "description" => %{"type" => "string"},
        "input" => %{"type" => "object"},
        "expected_output" => %{"type" => "object"},
        "tags" => %{"type" => "array", "items" => %{"type" => "string"}},
        "timeout_ms" => %{"type" => "integer", "minimum" => 0},
        "retry_count" => %{"type" => "integer", "minimum" => 0},
        "priority" => %{"type" => "string", "enum" => ["low", "medium", "high", "critical"]}
      }
    }
  end

  def get_schema(:responses) do
    %{
      "type" => "object",
      "required" => @response_required_fields,
      "properties" => %{
        "id" => %{"type" => "string", "minLength" => 1},
        "fixture_id" => %{"type" => "string", "minLength" => 1},
        "status" => %{"type" => "string", "enum" => ["success", "failure", "error", "timeout"]},
        "data" => %{"type" => "object"},
        "errors" => %{"type" => "array"},
        "metadata" => %{"type" => "object"}
      }
    }
  end

  def get_schema(:scenarios) do
    %{
      "type" => "object",
      "required" => @scenario_required_fields,
      "properties" => %{
        "id" => %{"type" => "string", "minLength" => 1},
        "name" => %{"type" => "string", "minLength" => 1},
        "description" => %{"type" => "string"},
        "preconditions" => %{"type" => "array"},
        "steps" => %{
          "type" => "array",
          "minItems" => 1,
          "items" => %{
            "type" => "object",
            "required" => ["action"],
            "properties" => %{
              "action" => %{"type" => "string"},
              "input" => %{"type" => "object"},
              "expected" => %{"type" => "object"}
            }
          }
        },
        "postconditions" => %{"type" => "array"},
        "tags" => %{"type" => "array", "items" => %{"type" => "string"}}
      }
    }
  end

  # Private helpers

  defp validate_fixture_list(errors, fixtures, type) when is_list(fixtures) do
    fixture_errors =
      fixtures
      |> Enum.map(&validate_fixture(&1, type))
      |> Enum.filter(fn
        {:error, _} -> true
        :ok -> false
      end)
      |> Enum.map(fn {:error, e} -> e end)

    errors ++ fixture_errors
  end

  defp validate_fixture_list(errors, _, _type), do: errors

  defp validate_required_fields(fixture, type) do
    required =
      case type do
        :queries -> @query_required_fields
        :responses -> @response_required_fields
        :scenarios -> @scenario_required_fields
      end

    missing =
      required
      |> Enum.reject(&Map.has_key?(fixture, &1))

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_required_fields, missing}}
    end
  end

  defp validate_field_types(fixture, _type) do
    errors =
      []
      |> maybe_add_error(validate_string(fixture["id"], "id"))
      |> maybe_add_error(validate_string(fixture["name"], "name"))
      |> maybe_add_error(validate_optional_array(fixture["tags"], "tags"))
      |> maybe_add_error(validate_optional_object(fixture["input"], "input"))
      |> maybe_add_error(validate_optional_object(fixture["expected_output"], "expected_output"))

    if Enum.empty?(errors) do
      :ok
    else
      {:error, {:type_errors, errors}}
    end
  end

  defp validate_structure(%{"steps" => steps}, :scenarios) when is_list(steps) do
    step_errors =
      steps
      |> Enum.with_index()
      |> Enum.flat_map(fn {step, idx} ->
        unless is_map(step) and Map.has_key?(step, "action") do
          [{:invalid_step, idx, "step must have 'action' field"}]
        else
          []
        end
      end)

    if Enum.empty?(step_errors) do
      :ok
    else
      {:error, {:invalid_steps, step_errors}}
    end
  end

  defp validate_structure(_, _), do: :ok

  defp validate_string(nil, _field), do: nil
  defp validate_string(value, _field) when is_binary(value) and byte_size(value) > 0, do: nil
  defp validate_string(value, field), do: {:invalid_string, field, value}

  defp validate_optional_array(nil, _field), do: nil
  defp validate_optional_array(value, _field) when is_list(value), do: nil
  defp validate_optional_array(value, field), do: {:invalid_array, field, value}

  defp validate_optional_object(nil, _field), do: nil
  defp validate_optional_object(value, _field) when is_map(value), do: nil
  defp validate_optional_object(value, field), do: {:invalid_object, field, value}

  defp maybe_add_error(errors, nil), do: errors
  defp maybe_add_error(errors, error), do: [error | errors]
end
