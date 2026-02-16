defmodule PrismaticDd.Capital.OverrideStore do
  @moduledoc """
  Append-only file-based persistence for Capital Overrides.

  Each override is stored as a separate JSON file inside the case directory:
    data/cases/{case_id}/overrides/{override_id}.json

  The append-only guarantee: files are written once, never updated or deleted.
  Listing returns overrides sorted by creation time (oldest first).
  """

  alias PrismaticDd.Capital.Override

  require Logger

  @doc """
  Persists an override to disk. Once written, the file is never modified.
  """
  @spec save(Override.t()) :: :ok | {:error, term()}
  def save(%Override{} = override) do
    dir = overrides_dir(override.case_id)
    path = override_path(override.case_id, override.id)

    with :ok <- File.mkdir_p(dir) do
      json = Jason.encode!(Override.to_map(override), pretty: true)
      File.write(path, json)
    end
  end

  @doc """
  Loads a single override by case_id and override_id.
  """
  @spec load(String.t(), String.t()) :: {:ok, Override.t()} | {:error, :not_found}
  def load(case_id, override_id) do
    path = override_path(case_id, override_id)

    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            {:ok, Override.from_map(data)}

          {:error, reason} ->
            Logger.warning("[Capital.OverrideStore] Failed to parse #{path}: #{inspect(reason)}")
            {:error, :not_found}
        end

      {:error, :enoent} ->
        {:error, :not_found}

      {:error, reason} ->
        Logger.warning("[Capital.OverrideStore] Failed to read #{path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Lists all overrides for a case, sorted by creation time (oldest first).
  """
  @spec list(String.t()) :: [Override.t()]
  def list(case_id) do
    dir = overrides_dir(case_id)

    case File.ls(dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.map(fn file ->
          override_id = String.replace_suffix(file, ".json", "")

          case load(case_id, override_id) do
            {:ok, override} -> override
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(& &1.created_at, DateTime)

      {:error, :enoent} ->
        []

      {:error, reason} ->
        Logger.warning("[Capital.OverrideStore] Failed to list #{dir}: #{inspect(reason)}")
        []
    end
  end

  @doc """
  Returns the latest override for a specific field, or nil if none exists.
  """
  @spec latest_for_field(String.t(), Override.override_field()) :: Override.t() | nil
  def latest_for_field(case_id, field) do
    case_id
    |> list()
    |> Enum.filter(&(&1.field == field))
    |> List.last()
  end

  @doc """
  Returns the count of overrides for a case.
  """
  @spec count(String.t()) :: non_neg_integer()
  def count(case_id) do
    dir = overrides_dir(case_id)

    case File.ls(dir) do
      {:ok, files} -> Enum.count(files, &String.ends_with?(&1, ".json"))
      _ -> 0
    end
  end

  defp cases_dir do
    Path.join(PrismaticDd.Application.data_dir(), "cases")
  end

  defp overrides_dir(case_id) do
    Path.join([cases_dir(), case_id, "overrides"])
  end

  defp override_path(case_id, override_id) do
    Path.join(overrides_dir(case_id), "#{override_id}.json")
  end
end
