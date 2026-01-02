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
  @spec load_and_validate(term()) :: {:ok, list()} | {:error, term()}
  @doc """
  Loads and validate given path.

    iex> PrismaticClaude.load_and_validate("/path/to/file_1")
    result

    iex> PrismaticClaude.load_and_validate("/path/to/file_2")
    result

    iex> PrismaticClaude.load_and_validate("/path/to/file_3")
    result
  """
  def load_and_validate(path) when is_binary(path) do
    with {:ok, items} <- Loader.discover(path),
         :ok <- Validator.validate_all(items) do
      {:ok, items}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Přelož validované .claude manifesty do kanonického modelu (AgentSpec/FlowSpec/ToolSpec/Prompt...).
  """
  @spec to_canonical(term()) :: term()
  @doc """
  Converts to canonical given valid items.

    iex> PrismaticClaude.to_canonical("id_1")
    converted_value

    iex> PrismaticClaude.to_canonical("id_2")
    converted_value

    iex> PrismaticClaude.to_canonical("id_3")
    converted_value
  """
  def to_canonical(valid_items) when is_list(valid_items) do
    Translator.to_canonical(valid_items)
  end

  @doc """
  Exportuj kanonické objekty zpět do .claude YAML (round-trip friendly).
  """
  @spec export_canonical(term(), term()) :: term()
  @doc """
  Executes export canonical.

    iex> PrismaticClaude.export_canonical(arg_1, arg_1)
    result

    iex> PrismaticClaude.export_canonical(arg_2, arg_2)
    result

    iex> PrismaticClaude.export_canonical(arg_3, arg_3)
    result
  """
  def export_canonical(canon_items, out_dir) do
    Exporter.write_all(canon_items, out_dir)
  end
end
