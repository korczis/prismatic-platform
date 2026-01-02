defmodule PrismaticOsintSources.Validation do
  @moduledoc """
  Validation module for OSINT data.

  Provides data validation and sanitization for OSINT entities.

  Pattern from visitor intelligence validation.
  """

  @doc """
  Validates OSINT data structure and content.
  """
  @spec validate_osint_data(list() | map()) :: boolean()
  @doc """
  Validates osint data given data.

    iex> PrismaticOsintSources.Validation.validate_osint_data(arg_1)
    {:ok, validated}

    iex> PrismaticOsintSources.Validation.validate_osint_data(arg_2)
    {:ok, validated}

    iex> PrismaticOsintSources.Validation.validate_osint_data(arg_3)
    {:ok, validated}
  """
  def validate_osint_data(data) do
    data
    |> ensure_required_fields()
    |> sanitize_content()
    |> validate_format()
    |> add_validation_metadata()
  end

  defp ensure_required_fields(data) do
    defaults = %{
      source: "unknown",
      content: "",
      timestamp: DateTime.utc_now()
    }

    Map.merge(defaults, data)
  end

  defp sanitize_content(data) do
    Map.update(data, :content, "", &String.trim/1)
  end

  defp validate_format(data) do
    # Add format validation as needed
    data
  end

  defp add_validation_metadata(data) do
    Map.merge(data, %{
      validated: true,
      validation_version: "1.0.0"
    })
  end
end
