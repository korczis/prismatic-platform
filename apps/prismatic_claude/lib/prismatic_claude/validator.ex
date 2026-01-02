defmodule PrismaticClaude.Validator do
  @moduledoc """
  Validace manifestů proti JSON schema (priv/claude_schemas/*).
  """
  alias ExJsonSchema.Schema
  alias ExJsonSchema.Validator

  @schemas %{
    agent: "claude_schemas/agent.schema.json",
    flow: "claude_schemas/flow.schema.json",
    task: "claude_schemas/task.schema.json"
  }

  @spec validate_all(term()) :: :ok | {:error, term()}
  @doc """
  Validates all given items.

    iex> PrismaticClaude.Validator.validate_all(arg_1)
    {:ok, validated}

    iex> PrismaticClaude.Validator.validate_all(arg_2)
    {:ok, validated}

    iex> PrismaticClaude.Validator.validate_all(arg_3)
    {:ok, validated}
  """
  def validate_all(items) do
    errors =
      items
      |> Enum.flat_map(fn it ->
        with {:ok, schema} <- load_schema(it.kind),
             :ok <- validate_one(schema, it.doc) do
          []
        else
          {:error, reason} -> ["#{it.path}: #{inspect(reason)}"]
          {:invalid, errs} -> ["#{it.path}: #{Enum.map_join(errs, "; ", &format_err/1)}"]
        end
      end)

    case errors do
      [] -> :ok
      errs -> {:error, errs}
    end
  end

  defp load_schema(kind) do
    case Map.fetch(@schemas, kind) do
      {:ok, rel} ->
        path = Path.expand(rel, :code.priv_dir(:prismatic_claude))
        {:ok, Schema.resolve(Jason.decode!(File.read!(path)))}

      :error ->
        {:error, {:schema_not_found, kind}}
    end
  end

  defp validate_one(schema, doc) do
    case Validator.validate(schema, doc) do
      :ok -> :ok
      {:error, errs} -> {:invalid, errs}
    end
  end

  defp format_err({path, msg}), do: "#{Enum.join(path, ".")}: #{msg}"
end
