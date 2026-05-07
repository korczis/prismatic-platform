defmodule Prismatic.Contact do
  @moduledoc """
  Contact and inquiry management context.

  Handles contact form submissions, enterprise inquiries, and customer support requests.
  """

  import Ecto.Query, warn: false
  alias Prismatic.Contact.Inquiry
  alias Prismatic.Repo

  # Type definitions
  @type inquiry_attrs :: map()
  @type changeset :: Ecto.Changeset.t()
  @type inquiry_id :: term()
  @type status :: String.t()
  @type assigned_to :: String.t()
  @type notes :: String.t()

  @doc """
  Returns the list of inquiries.

  ## Examples

      iex> list_inquiries()
      [%Inquiry{}, ...]

  """
  @spec list_inquiries() :: [Inquiry.t()]
  def list_inquiries do
    Repo.all(from i in Inquiry, order_by: [desc: i.inserted_at], limit: 1000)
  end

  @doc """
  Returns the list of inquiries filtered by status.

  ## Examples

      iex> list_inquiries_by_status("new")
      [%Inquiry{}, ...]

  """
  @spec list_inquiries_by_status(status()) :: [Inquiry.t()]
  def list_inquiries_by_status(status) do
    Repo.all(
      from i in Inquiry, where: i.status == ^status, order_by: [desc: i.inserted_at], limit: 1000
    )
  end

  @doc """
  Gets a single inquiry.

  Raises `Ecto.NoResultsError` if the Inquiry does not exist.

  ## Examples

      iex> get_inquiry!(123)
      %Inquiry{}

      iex> get_inquiry!(456)
      ** (Ecto.NoResultsError)

  """
  @spec get_inquiry!(inquiry_id()) :: Inquiry.t()
  def get_inquiry!(id), do: Repo.get!(Inquiry, id)

  @doc """
  Creates an inquiry.

  ## Examples

      iex> create_inquiry(%{field: value})
      {:ok, %Inquiry{}}

      iex> create_inquiry(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_inquiry(inquiry_attrs()) :: {:ok, Inquiry.t()} | {:error, changeset()}
  def create_inquiry(attrs \\ %{}) do
    %Inquiry{}
    |> Inquiry.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an inquiry.

  ## Examples

      iex> update_inquiry(inquiry, %{field: new_value})
      {:ok, %Inquiry{}}

      iex> update_inquiry(inquiry, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_inquiry(Inquiry.t(), inquiry_attrs()) :: {:ok, Inquiry.t()} | {:error, changeset()}
  def update_inquiry(%Inquiry{} = inquiry, attrs) do
    inquiry
    |> Inquiry.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes an inquiry.

  ## Examples

      iex> delete_inquiry(inquiry)
      {:ok, %Inquiry{}}

      iex> delete_inquiry(inquiry)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_inquiry(Inquiry.t()) :: {:ok, Inquiry.t()} | {:error, changeset()}
  def delete_inquiry(%Inquiry{} = inquiry) do
    Repo.delete(inquiry)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking inquiry changes.

  ## Examples

      iex> change_inquiry(inquiry)
      %Ecto.Changeset{data: %Inquiry{}}

  """
  @spec change_inquiry(Inquiry.t(), inquiry_attrs()) :: changeset()
  def change_inquiry(%Inquiry{} = inquiry, attrs \\ %{}) do
    Inquiry.changeset(inquiry, attrs)
  end

  @doc """
  Updates the status of an inquiry.

  ## Examples

      iex> update_inquiry_status(inquiry, "in_progress")
      {:ok, %Inquiry{}}

  """
  @spec update_inquiry_status(Inquiry.t(), status()) :: {:ok, Inquiry.t()} | {:error, changeset()}
  def update_inquiry_status(%Inquiry{} = inquiry, status) do
    update_inquiry(inquiry, %{status: status})
  end

  @doc """
  Assigns an inquiry to a team member.

  ## Examples

      iex> assign_inquiry(inquiry, "user@example.com")
      {:ok, %Inquiry{}}

  """
  @spec assign_inquiry(Inquiry.t(), assigned_to()) :: {:ok, Inquiry.t()} | {:error, changeset()}
  def assign_inquiry(%Inquiry{} = inquiry, assigned_to) do
    update_inquiry(inquiry, %{assigned_to: assigned_to})
  end

  @doc """
  Adds notes to an inquiry.

  ## Examples

      iex> add_inquiry_notes(inquiry, "Customer called back...")
      {:ok, %Inquiry{}}

  """
  @spec add_inquiry_notes(Inquiry.t(), notes()) :: {:ok, Inquiry.t()} | {:error, changeset()}
  def add_inquiry_notes(%Inquiry{} = inquiry, notes) do
    existing_notes = inquiry.notes || ""
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()
    new_notes = "#{existing_notes}\n[#{timestamp}] #{notes}"

    update_inquiry(inquiry, %{notes: String.trim(new_notes)})
  end
end
