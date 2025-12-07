defmodule PrismaticWeb.CerDashboardLive.VettingDataHelpers do
  @moduledoc """
  Helper functions for safely accessing vetting data with mixed key formats.

  Production data from external APIs often uses STRING keys ("name", "risk_level")
  while Elixir conventionally uses ATOM keys (:name, :risk_level).

  These helpers ensure template rendering never crashes regardless of key format.

  ## Examples

      iex> VettingDataHelpers.get_owner_name(%{"name" => "Jan Novak"})
      "Jan Novak"

      iex> VettingDataHelpers.get_owner_name(%{name: "Jan Novak"})
      "Jan Novak"

  ## Background

  Created during ARCHER SUPREME VET-20251207-915696 incident where production
  VET modal crashed due to string key access on template expecting atom keys.

  Created: 2025-12-07
  """

  @doc """
  Gets owner name from map with either atom or string key.

  ## Examples

      iex> get_owner_name(%{name: "Test"})
      "Test"

      iex> get_owner_name(%{"name" => "Test"})
      "Test"

      iex> get_owner_name(nil)
      nil
  """
  @spec get_owner_name(map() | nil) :: String.t() | nil
  def get_owner_name(owner) when is_map(owner) do
    Map.get(owner, :name) || Map.get(owner, "name")
  end

  def get_owner_name(_), do: nil

  @doc """
  Gets owner share percentage from map with either atom or string key.
  """
  @spec get_owner_share(map() | nil) :: number() | nil
  def get_owner_share(owner) when is_map(owner) do
    Map.get(owner, :share) || Map.get(owner, "share")
  end

  def get_owner_share(_), do: nil

  @doc """
  Gets owner ownership percentage from map with either atom or string key.
  """
  @spec get_owner_ownership(map() | nil) :: number() | nil
  def get_owner_ownership(owner) when is_map(owner) do
    Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage")
  end

  def get_owner_ownership(_), do: nil

  @doc """
  Gets owner role from map with either atom or string key.
  """
  @spec get_owner_role(map() | nil) :: String.t() | nil
  def get_owner_role(owner) when is_map(owner) do
    Map.get(owner, :role) || Map.get(owner, "role")
  end

  def get_owner_role(_), do: nil

  @doc """
  Gets a field from a vetting map, handling both atom and string keys.

  ## Examples

      iex> get_vetting_field(%{risk_level: :high}, :risk_level)
      :high

      iex> get_vetting_field(%{"risk_level" => "high"}, :risk_level)
      "high"
  """
  @spec get_vetting_field(map() | nil, atom()) :: any()
  def get_vetting_field(vetting, field) when is_map(vetting) and is_atom(field) do
    field_string = Atom.to_string(field)
    vetting[field] || vetting[field_string]
  end

  def get_vetting_field(_, _), do: nil

  @doc """
  Safely gets a nested field from a vetting map, handling nil values and mixed keys.

  ## Examples

      iex> safe_get_nested(%{nominee: %{level: :high}}, :nominee, :level)
      :high

      iex> safe_get_nested(%{"nominee" => %{"level" => "high"}}, :nominee, :level)
      "high"

      iex> safe_get_nested(nil, :any, :field)
      nil
  """
  @spec safe_get_nested(map() | nil, atom(), atom()) :: any()
  def safe_get_nested(map, key1, key2) when is_map(map) do
    case get_vetting_field(map, key1) do
      nested_map when is_map(nested_map) ->
        get_vetting_field(nested_map, key2)

      _ ->
        nil
    end
  end

  def safe_get_nested(_, _, _), do: nil

  @doc """
  Gets the effective ownership percentage, preferring :share over :ownership_percentage.
  Returns 0 if neither is available.
  """
  @spec get_effective_ownership(map() | nil) :: number()
  def get_effective_ownership(owner) when is_map(owner) do
    get_owner_share(owner) || get_owner_ownership(owner) || 0
  end

  def get_effective_ownership(_), do: 0

  @doc """
  Sorts a list of owners by ownership percentage (descending).
  Handles both atom and string keys.
  """
  @spec sort_owners_by_share(list()) :: list()
  def sort_owners_by_share(owners) when is_list(owners) do
    Enum.sort_by(owners, &get_effective_ownership/1, :desc)
  end

  def sort_owners_by_share(_), do: []
end
