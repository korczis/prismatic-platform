defmodule AIAD.ExecutionPlan.Context do
  @moduledoc """
  Execution Plan context structure.

  Contains project and domain information for proper scoping.
  """

  @derive {Jason.Encoder, only: [:project, :apps, :domains]}

  defstruct [
    :project,
    :apps,
    :domains
  ]

  @type t :: %__MODULE__{
          project: String.t(),
          apps: [String.t()],
          domains: [String.t()]
        }

  @doc """
  Create a new context structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    context = %__MODULE__{
      project: attrs["project"] || "unknown",
      apps: normalize_apps(attrs["apps"] || []),
      domains: normalize_domains(attrs["domains"] || [])
    }

    {:ok, context}
  end

  @doc """
  Validate context structure.
  """
  def validate(%__MODULE__{} = context) do
    with :ok <- validate_project(context.project),
         :ok <- validate_apps(context.apps),
         :ok <- validate_domains(context.domains) do
      :ok
    end
  end

  # Private functions

  defp normalize_apps(apps) when is_list(apps), do: Enum.map(apps, &to_string/1)
  defp normalize_apps(_), do: []

  defp normalize_domains(domains) when is_list(domains), do: Enum.map(domains, &to_string/1)
  defp normalize_domains(_), do: []

  defp validate_project(project) when is_binary(project) and byte_size(project) > 0, do: :ok
  defp validate_project(_), do: {:error, "project must be a non-empty string"}

  defp validate_apps(apps) when is_list(apps) do
    if Enum.all?(apps, &is_binary/1) do
      :ok
    else
      {:error, "apps must be a list of strings"}
    end
  end

  defp validate_apps(_), do: {:error, "apps must be a list"}

  defp validate_domains(domains) when is_list(domains) do
    if Enum.all?(domains, &is_binary/1) do
      :ok
    else
      {:error, "domains must be a list of strings"}
    end
  end

  defp validate_domains(_), do: {:error, "domains must be a list"}
end
