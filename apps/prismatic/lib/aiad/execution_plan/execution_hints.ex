defmodule AIAD.ExecutionPlan.ExecutionHints do
  @moduledoc """
  Execution Plan execution hints structure.

  Provides guidance for the execution engine on how to safely apply changes.
  """

  @derive {Jason.Encoder,
           only: [
             :branch_base,
             :target_branch,
             :allow_migrations,
             :max_files_touched,
             :max_diff_size
           ]}

  defstruct [
    :branch_base,
    :target_branch,
    :allow_migrations,
    :max_files_touched,
    :max_diff_size
  ]

  @type t :: %__MODULE__{
          branch_base: String.t(),
          target_branch: String.t(),
          allow_migrations: boolean(),
          max_files_touched: integer(),
          max_diff_size: integer()
        }

  @doc """
  Create a new execution hints structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    hints = %__MODULE__{
      branch_base: attrs["branch_base"] || "main",
      target_branch: attrs["target_branch"] || generate_target_branch(),
      allow_migrations: parse_boolean(attrs["allow_migrations"]),
      max_files_touched: parse_integer(attrs["max_files_touched"], 10),
      max_diff_size: parse_integer(attrs["max_diff_size"], 1000)
    }

    {:ok, hints}
  end

  @doc """
  Validate execution hints structure.
  """
  def validate(%__MODULE__{} = hints) do
    with :ok <- validate_branch_base(hints.branch_base),
         :ok <- validate_target_branch(hints.target_branch),
         :ok <- validate_allow_migrations(hints.allow_migrations),
         :ok <- validate_max_files_touched(hints.max_files_touched),
         :ok <- validate_max_diff_size(hints.max_diff_size) do
      :ok
    end
  end

  # Private functions

  defp generate_target_branch do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "aiad/execution-#{timestamp}"
  end

  defp parse_boolean(value) when is_boolean(value), do: value
  defp parse_boolean("true"), do: true
  defp parse_boolean("false"), do: false
  defp parse_boolean(_), do: false

  defp parse_integer(value, _default) when is_integer(value), do: value

  defp parse_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      _ -> default
    end
  end

  defp parse_integer(_, default), do: default

  defp validate_branch_base(branch) when is_binary(branch) and byte_size(branch) > 0, do: :ok
  defp validate_branch_base(_), do: {:error, "branch_base must be a non-empty string"}

  defp validate_target_branch(branch) when is_binary(branch) and byte_size(branch) > 0, do: :ok
  defp validate_target_branch(_), do: {:error, "target_branch must be a non-empty string"}

  defp validate_allow_migrations(value) when is_boolean(value), do: :ok
  defp validate_allow_migrations(_), do: {:error, "allow_migrations must be a boolean"}

  defp validate_max_files_touched(value) when is_integer(value) and value > 0, do: :ok
  defp validate_max_files_touched(_), do: {:error, "max_files_touched must be a positive integer"}

  defp validate_max_diff_size(value) when is_integer(value) and value > 0, do: :ok
  defp validate_max_diff_size(_), do: {:error, "max_diff_size must be a positive integer"}
end
