defmodule Prismatic.Investigations do
  @moduledoc """
  Contract layer for the new Investigations context.

  This is intentionally minimal. Real implementation will replace the raises.
  """

  @type id :: term()
  @type opts :: Keyword.t()

  defmodule Investigation do
    @enforce_keys [:id]
    defstruct [:id, :title, :status, :payload, :inserted_at, :updated_at, :artifacts]

    @type t :: %__MODULE__{
            id: term(),
            title: String.t() | nil,
            status: String.t() | nil,
            payload: map() | nil,
            inserted_at: DateTime.t() | nil,
            updated_at: DateTime.t() | nil,
            artifacts: list() | nil
          }
  end

  @spec list_investigations(opts) ::
          {:ok, list(Investigation.t())} | {:error, term()}
  def list_investigations(_opts \\ []) do
    raise "Prismatic.Investigations.list_investigations/1 NOT IMPLEMENTED"
  end

  @spec get_investigation(id) ::
          {:ok, Investigation.t()} | {:error, :not_found | term()}
  def get_investigation(_id) do
    raise "Prismatic.Investigations.get_investigation/1 NOT IMPLEMENTED"
  end

  @spec create_investigation(map) ::
          {:ok, Investigation.t()} | {:error, Ecto.Changeset.t() | term()}
  def create_investigation(_attrs) do
    raise "Prismatic.Investigations.create_investigation/1 NOT IMPLEMENTED"
  end

  @spec update_investigation(Investigation.t(), map) ::
          {:ok, Investigation.t()} | {:error, Ecto.Changeset.t() | term()}
  def update_investigation(_inv, _attrs) do
    raise "Prismatic.Investigations.update_investigation/2 NOT IMPLEMENTED"
  end
end
