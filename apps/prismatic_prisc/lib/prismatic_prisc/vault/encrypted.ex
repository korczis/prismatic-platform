defmodule PrismaticPrisc.Vault.Encrypted do
  @moduledoc """
  Encrypted Ecto types for PriSC using Cloak.

  Provides automatic encryption/decryption for sensitive data stored in database.
  """

  defmodule Binary do
    @moduledoc """
    Encrypted binary data type.

    Used for:
    - Raw cryptographic material
    - Signature blobs
    - Encrypted payloads
    """
    use Cloak.Ecto.Binary, vault: PrismaticPrisc.Vault
  end

  defmodule Map do
    @moduledoc """
    Encrypted map data type.

    Used for:
    - Secret payloads (structured data)
    - Guardian metadata
    - Sensitive configuration
    """
    use Cloak.Ecto.Map, vault: PrismaticPrisc.Vault
  end

  defmodule String do
    @moduledoc """
    Encrypted string data type.

    Used for:
    - Secret identifiers
    - Recipient information
    - Textual secrets
    """
    use Cloak.Ecto.Binary, vault: PrismaticPrisc.Vault

    @impl true
    def cast(value) when is_binary(value), do: {:ok, value}
    def cast(_), do: :error

    @impl true
    def dump(value) when is_binary(value) do
      {:ok, encrypted} = PrismaticPrisc.Vault.encrypt(value)
      {:ok, encrypted}
    end

    def dump(_), do: :error

    @impl true
    def load(value) when is_binary(value) do
      {:ok, decrypted} = PrismaticPrisc.Vault.decrypt(value)
      {:ok, decrypted}
    end

    def load(_), do: :error
  end
end
