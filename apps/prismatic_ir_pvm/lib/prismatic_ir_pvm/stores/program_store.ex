defmodule PrismaticIrPvm.Stores.ProgramStore do
  @moduledoc """
  Context module for managing PVM programs (compiled bytecode).

  Provides CRUD operations for PVM programs with multi-tenancy support.
  """

  import Ecto.Query, warn: false
  alias PrismaticIrPvm.Repo
  alias PrismaticIrPvm.Schemas.PVMProgram

  @doc """
  Returns list of PVM programs for a tenant.

  ## Options
    * `:ir_case_id` - Filter by IR case ID
    * `:preload` - List of associations to preload

  ## Examples

      iex> list_programs("tenant-uuid")
      [%PVMProgram{}, ...]
  """
  @spec list_programs(Ecto.UUID.t(), keyword()) :: [PVMProgram.t()]
  def list_programs(tenant_id, opts \\ []) do
    tenant_id
    |> base_query()
    |> apply_filters(opts)
    |> apply_preloads(Map.get(opts, :preload))
    |> Repo.all()
  end

  @doc """
  Gets a single PVM program by ID.

  Raises `Ecto.NoResultsError` if the program does not exist.
  """
  @spec get_program!(Ecto.UUID.t(), Ecto.UUID.t(), keyword()) :: PVMProgram.t()
  def get_program!(id, tenant_id, opts \\ []) do
    tenant_id
    |> base_query()
    |> where([p], p.id == ^id)
    |> apply_preloads(Map.get(opts, :preload))
    |> Repo.one!()
  end

  @doc """
  Gets a PVM program by program_id.

  Returns `{:ok, program}` or `{:error, :not_found}`.
  """
  @spec get_program_by_program_id(String.t(), Ecto.UUID.t(), keyword()) ::
          {:ok, PVMProgram.t()} | {:error, :not_found}
  def get_program_by_program_id(program_id, tenant_id, opts \\ []) do
    case tenant_id
         |> base_query()
         |> where([p], p.program_id == ^program_id)
         |> apply_preloads(Map.get(opts, :preload))
         |> Repo.one() do
      nil -> {:error, :not_found}
      program -> {:ok, program}
    end
  end

  @doc """
  Creates a PVM program.
  """
  @spec create_program(map()) :: {:ok, PVMProgram.t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Creates program given attrs.

    iex> PrismaticIrPvm.Stores.ProgramStore.create_program(%{})
    {:ok, struct}

    iex> PrismaticIrPvm.Stores.ProgramStore.create_program(%{})
    {:ok, struct}

    iex> PrismaticIrPvm.Stores.ProgramStore.create_program(%{})
    {:ok, struct}
  """
  def create_program(attrs) do
    %PVMProgram{}
    |> PVMProgram.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a PVM program.
  """
  @spec update_program(PVMProgram.t(), map()) ::
          {:ok, PVMProgram.t()} | {:error, Ecto.Changeset.t()}
  def update_program(%PVMProgram{} = program, attrs) do
    program
    |> PVMProgram.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a PVM program.
  """
  @spec delete_program(PVMProgram.t()) :: {:ok, PVMProgram.t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Deletes program.

    iex> PrismaticIrPvm.Stores.ProgramStore.delete_program(match_1)
    :ok

    iex> PrismaticIrPvm.Stores.ProgramStore.delete_program(match_2)
    :ok

    iex> PrismaticIrPvm.Stores.ProgramStore.delete_program(match_3)
    :ok
  """
  def delete_program(%PVMProgram{} = program) do
    Repo.delete(program)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking program changes.
  """
  @spec change_program(PVMProgram.t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes change program.

    iex> PrismaticIrPvm.Stores.ProgramStore.change_program(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Stores.ProgramStore.change_program(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Stores.ProgramStore.change_program(match_3, arg_3)
    result
  """
  def change_program(%PVMProgram{} = program, attrs \\ %{}) do
    PVMProgram.changeset(program, attrs)
  end

  # Private functions

  @spec base_query(Ecto.UUID.t()) :: Ecto.Query.t()
  defp base_query(tenant_id) do
    from p in PVMProgram,
      where: p.tenant_id == ^tenant_id,
      order_by: [desc: p.compiled_at]
  end

  @spec apply_filters(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:ir_case_id, ir_case_id}, q -> where(q, [p], p.ir_case_id == ^ir_case_id)
      _other, q -> q
    end)
  end

  @spec apply_preloads(Ecto.Query.t(), nil | [atom()]) :: Ecto.Query.t()
  defp apply_preloads(query, nil), do: query

  defp apply_preloads(query, preloads) when is_list(preloads) do
    preload(query, ^preloads)
  end
end
