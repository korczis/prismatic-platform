defmodule SocialVault.Vault do
  @moduledoc """
  Cloak Vault for encrypting social media credentials.

  Uses AES-256-GCM encryption to protect sensitive credential data at rest.

  ## Configuration

  Add to config.exs:

      config :social_vault, SocialVault.Vault,
        ciphers: [
          default: {Cloak.Ciphers.AES.GCM, tag: "AES.GCM.V1", key: Base.decode64!("your-key")}
        ]

  Generate encryption key:

      :crypto.strong_rand_bytes(32) |> Base.encode64()

  """

  use Cloak.Vault, otp_app: :social_vault
end
