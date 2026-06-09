defmodule Prismatic.EarlyAccess do
  @moduledoc """
  Early-access registration context.

  Handles intake of limited early-access requests submitted from the public
  landing page. Validation lives in `Prismatic.EarlyAccess.Request`; this
  context provides changeset, create (with email deduplication), and listing
  operations.
  """

  import Ecto.Query, warn: false

  alias Prismatic.EarlyAccess.Request
  alias Prismatic.Repo

  @type attrs :: map()
  @type changeset :: Ecto.Changeset.t()

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking early-access request changes.
  """
  @spec change_request(Request.t(), attrs()) :: changeset()
  def change_request(%Request{} = request \\ %Request{}, attrs \\ %{}) do
    Request.changeset(request, attrs)
  end

  @doc """
  Creates an early-access request.

  Validates the attributes and inserts the request. If an active request with
  the same (normalized) email already exists, returns
  `{:error, :already_registered}` instead of surfacing a raw constraint error.

  ## Examples

      iex> create_request(%{name: "A", email: "a@b.cz", use_case: "osint", consent: true})
      {:ok, %Request{}}

      iex> create_request(%{email: "bad"})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_request(attrs()) ::
          {:ok, Request.t()} | {:error, changeset() | :already_registered}
  def create_request(attrs \\ %{}) do
    %Request{}
    |> Request.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, request} ->
        {:ok, request}

      {:error, %Ecto.Changeset{errors: errors} = changeset} ->
        if email_unique_violation?(errors) do
          {:error, :already_registered}
        else
          {:error, changeset}
        end
    end
  end

  @doc """
  Lists early-access requests, newest first.

  ## Options

    * `:status` - filter by status string (e.g. `"pending"`)
    * `:limit` - cap the number of rows (default `1000`)
  """
  @spec list_requests(keyword()) :: [Request.t()]
  def list_requests(opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)
    status = Keyword.get(opts, :status)

    Request
    |> maybe_filter_status(status)
    |> order_by([r], desc: r.inserted_at)
    |> limit(^limit)
    |> Repo.all()
  end

  defp maybe_filter_status(query, nil), do: query
  defp maybe_filter_status(query, status), do: where(query, [r], r.status == ^status)

  # Detect a unique-constraint violation on :email directly from the changeset
  # error metadata produced by `unique_constraint(:email)`. Avoids a second
  # SELECT round-trip and the TOCTOU window of a confirm-by-query approach.
  defp email_unique_violation?(errors) do
    case Keyword.get(errors, :email) do
      {_message, meta} -> Keyword.get(meta, :constraint) == :unique
      _ -> false
    end
  end
end
