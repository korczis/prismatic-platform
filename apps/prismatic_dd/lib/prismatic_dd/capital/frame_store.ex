defmodule PrismaticDd.Capital.FrameStore do
  @moduledoc """
  File-based persistence for Capital Executive Frames.

  Stores frames as `frame.json` inside the case directory,
  following the existing `PrismaticDd.Case.Store` convention.

  Storage path: data/cases/{case_id}/frame.json
  """

  alias PrismaticDd.Capital.Frame

  require Logger

  @doc """
  Persists a frame to disk as JSON.
  """
  @spec save(Frame.t()) :: :ok | {:error, term()}
  def save(%Frame{} = frame) do
    dir = case_dir(frame.case_id)
    path = frame_path(frame.case_id)

    with :ok <- File.mkdir_p(dir) do
      json = Jason.encode!(Frame.to_map(frame), pretty: true)
      File.write(path, json)
    end
  end

  @doc """
  Loads a frame from disk.
  """
  @spec load(String.t()) :: {:ok, Frame.t()} | {:error, :not_found}
  def load(case_id) do
    path = frame_path(case_id)

    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            {:ok, Frame.from_map(data)}

          {:error, reason} ->
            Logger.warning("[Capital.FrameStore] Failed to parse #{path}: #{inspect(reason)}")
            {:error, :not_found}
        end

      {:error, :enoent} ->
        {:error, :not_found}

      {:error, reason} ->
        Logger.warning("[Capital.FrameStore] Failed to read #{path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Checks if a frame exists for a case.
  """
  @spec exists?(String.t()) :: boolean()
  def exists?(case_id) do
    File.exists?(frame_path(case_id))
  end

  defp cases_dir do
    Path.join(PrismaticDd.Application.data_dir(), "cases")
  end

  defp case_dir(case_id) do
    Path.join(cases_dir(), case_id)
  end

  defp frame_path(case_id) do
    Path.join(case_dir(case_id), "frame.json")
  end
end
