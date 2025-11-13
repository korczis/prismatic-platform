defmodule PrismaticStorageCore.Traits.Identifiable do
  @moduledoc """
  Key identification and validation trait.

  This trait provides key normalization and validation capabilities.
  It ensures that keys conform to adapter-specific rules and provides
  utilities for key generation and manipulation.

  ## Examples

      defmodule MyAdapter do
        @behaviour PrismaticStorageCore.Traits.Identifiable

        def validate_key(key) when is_binary(key) and byte_size(key) > 0, do: :ok
        def validate_key(_), do: {:error, :invalid_key}

        def normalize_key(key) when is_binary(key) do
          String.downcase(key)
        end

        def normalize_key(key), do: to_string(key)
      end

  ## Doctests

      iex> defmodule TestIdentifiableAdapter do
      ...>   @behaviour PrismaticStorageCore.Traits.Identifiable
      ...>
      ...>   def validate_key(key) when is_binary(key) and byte_size(key) > 0 do
      ...>     if String.length(key) <= 255, do: :ok, else: {:error, :key_too_long}
      ...>   end
      ...>   def validate_key(_), do: {:error, :invalid_key}
      ...>
      ...>   def normalize_key(key) when is_binary(key) do
      ...>     String.downcase(key)
      ...>   end
      ...>
      ...>   def normalize_key(key) do
      ...>     key |> to_string() |> String.downcase()
      ...>   end
      ...>
      ...>   def generate_key do
      ...>     "generated_#{System.unique_integer([:positive])}"
      ...>   end
      ...> end
      iex> TestIdentifiableAdapter.validate_key("valid_key")
      :ok
      iex> TestIdentifiableAdapter.validate_key("")
      {:error, :invalid_key}
      iex> TestIdentifiableAdapter.normalize_key("USER:123")
      "user:123"
      iex> TestIdentifiableAdapter.normalize_key(123)
      "123"
      iex> key = TestIdentifiableAdapter.generate_key()
      iex> String.starts_with?(key, "generated_")
      true

  """

  @type key :: term()
  @type error :: term()

  @doc """
  Validates a key according to adapter-specific rules.

  Returns `:ok` if the key is valid, or `{:error, reason}` if invalid.

  ## Examples

      iex> MyAdapter.validate_key("user:123")
      :ok

      iex> MyAdapter.validate_key("")
      {:error, :invalid_key}

      iex> MyAdapter.validate_key(nil)
      {:error, :invalid_key}

  """
  @callback validate_key(key()) :: :ok | {:error, error()}

  @doc """
  Normalizes a key to a canonical form.

  This function should be idempotent - calling it multiple times
  on the same input should always return the same result.

  ## Examples

      iex> MyAdapter.normalize_key("USER:123")
      "user:123"

      iex> MyAdapter.normalize_key(123)
      "123"

      iex> MyAdapter.normalize_key(:atom_key)
      "atom_key"

  """
  @callback normalize_key(key()) :: key()

  @doc """
  Generates a unique key.

  Optional callback with default UUID implementation.
  Implementations should strive to generate globally unique keys.

  ## Examples

      iex> key1 = MyAdapter.generate_key()
      iex> key2 = MyAdapter.generate_key()
      iex> key1 != key2
      true

      iex> key = MyAdapter.generate_key()
      iex> is_binary(key)
      true

  """
  @callback generate_key() :: key()

  @optional_callbacks generate_key: 0

  @doc """
  Returns the associated types for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Identifiable.associated_types(MyAdapter)
      %{key: :term}

  """
  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{key: :term}
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Identifiable.associated_constants(MyAdapter)
      %{key_format: :string, case_sensitive: false}

  """
  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      key_format: :string,
      case_sensitive: false
    }
  end
end
