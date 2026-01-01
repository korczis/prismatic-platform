defmodule PrismaticPrisc.Vault do
  @moduledoc """
  Cloak Vault for encrypting PriSC sensitive data.

  Uses AES-256-GCM encryption to protect:
  - Secret payloads for Grand Finale execution
  - Guardian signing keys
  - Cryptographic material for hash chains

  ## Configuration

  Add to config.exs:

      config :prismatic_prisc, PrismaticPrisc.Vault,
        ciphers: [
          default: {
            Cloak.Ciphers.AES.GCM,
            tag: "AES.GCM.V1",
            key: Base.decode64!(System.get_env("PRISC_VAULT_KEY"))
          }
        ]

  Generate encryption key:

      :crypto.strong_rand_bytes(32) |> Base.encode64()

  ## Security Model

  - All secrets encrypted at rest
  - Separate key from SocialVault (isolation)
  - Keys must be externally managed (HSM recommended for production)
  - No key material stored in code or database
  """

  use Cloak.Vault, otp_app: :prismatic_prisc
end
