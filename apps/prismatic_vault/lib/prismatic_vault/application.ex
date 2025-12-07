defmodule PrismaticVault.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Only start if Vault is properly configured
    vault_url = Application.get_env(:prismatic_vault, :vault_url)
    vault_token = Application.get_env(:prismatic_vault, :vault_token)

    children =
      if vault_url && vault_token do
        [PrismaticVault.Client]
      else
        # Vault not configured - start without client
        []
      end

    opts = [strategy: :one_for_one, name: PrismaticVault.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
