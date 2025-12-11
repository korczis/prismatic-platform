defmodule AIAD.ExecutionPlan.Intent do
  @moduledoc """
  Execution Plan intent structure.

  Defines the specific changes to be made as part of the execution plan.
  """

  @derive {Jason.Encoder, only: [:type, :description, :target_files, :implementation_details]}

  defstruct [
    :type,
    :description,
    :target_files,
    :implementation_details
  ]

  @type intent_type :: :code_change | :infra_change | :doc_update | :config_change

  @type t :: %__MODULE__{
          type: intent_type(),
          description: String.t(),
          target_files: [String.t()],
          implementation_details: map()
        }

  @valid_types [:code_change, :infra_change, :doc_update, :config_change]

  @doc """
  Create a new intent structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    intent = %__MODULE__{
      type: parse_type(attrs["type"]),
      description: attrs["description"] || "",
      target_files: normalize_target_files(attrs["target_files"] || []),
      implementation_details: attrs["implementation_details"] || %{}
    }

    # Validate immediately during creation
    case validate(intent) do
      :ok -> {:ok, intent}
      error -> error
    end
  end

  @doc """
  Validate intent structure.
  """
  def validate(%__MODULE__{} = intent) do
    with :ok <- validate_type(intent.type),
         :ok <- validate_description(intent.description),
         :ok <- validate_target_files(intent.target_files),
         :ok <- validate_implementation_details(intent.implementation_details) do
      :ok
    end
  end

  # Private functions

  defp parse_type(type) when is_binary(type) do
    case type do
      "code_change" -> :code_change
      "infra_change" -> :infra_change
      "doc_update" -> :doc_update
      "config_change" -> :config_change
      _ -> :unknown
    end
  end

  defp parse_type(type) when is_atom(type), do: type
  defp parse_type(_), do: :unknown

  defp normalize_target_files(files) when is_list(files), do: Enum.map(files, &to_string/1)
  defp normalize_target_files(_), do: []

  defp validate_type(type) when type in @valid_types, do: :ok
  defp validate_type(_), do: {:error, "type must be one of: #{inspect(@valid_types)}"}

  defp validate_description(description)
       when is_binary(description) and byte_size(description) > 0, do: :ok

  defp validate_description(_), do: {:error, "description must be a non-empty string"}

  defp validate_target_files(files) when is_list(files) do
    if Enum.all?(files, &is_binary/1) do
      :ok
    else
      {:error, "target_files must be a list of strings"}
    end
  end

  defp validate_target_files(_), do: {:error, "target_files must be a list"}

  defp validate_implementation_details(details) when is_map(details), do: :ok
  defp validate_implementation_details(_), do: {:error, "implementation_details must be a map"}
end
