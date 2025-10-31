defmodule PrismaticClaude do
  @moduledoc """
  Vstupní brána pro import/validaci/export .claude manifestů a převod do kanonického modelu.
  """

  alias PrismaticClaude.Loader
  alias PrismaticClaude.Validator
  alias PrismaticClaude.Translator
  alias PrismaticClaude.Exporter

  @type source_ref :: %{
          uri: String.t(),
          sha256: String.t(),
          schema_version: String.t(),
          imported_at: DateTime.t()
        }

  @doc """
  Načti a validuj .claude manifesty z dané cesty.
  Vrací `{ok, items}` nebo `{:error, list_of_errors}`.
  """
  def load_and_validate(path) when is_binary(path) do
    with {:ok, items} <- Loader.discover(path),
         :ok <- Validator.validate_all(items) do
      {:ok, items}
    end
  end

  @doc """
  Přelož validované .claude manifesty do kanonického modelu (AgentSpec/FlowSpec/ToolSpec/Prompt...).
  """
  def to_canonical(valid_items) when is_list(valid_items) do
    Translator.to_canonical(valid_items)
  end

  @doc """
  Exportuj kanonické objekty zpět do .claude YAML (round-trip friendly).
  """
  def export_canonical(canon_items, out_dir) do
    Exporter.write_all(canon_items, out_dir)
  end
end
