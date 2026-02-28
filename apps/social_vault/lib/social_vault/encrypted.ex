defmodule SocialVault.Encrypted.Binary do
  @moduledoc """
  Custom Ecto type for encrypting binary data using Cloak.

  Automatically encrypts data before storing in database and decrypts when loading.
  """

  use Cloak.Ecto.Binary, vault: SocialVault.Vault
end
