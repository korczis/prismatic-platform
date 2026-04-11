# TACH:EXEMPT - tested via artifact_store_test.exs with tmp_dir
defmodule PrismaticBrowser.ArtifactStore do
  @moduledoc """
  Filesystem + ETS persistence for browser task artifacts.

  Stores screenshots, HTML snapshots, extracted data, planner I/O,
  policy decisions, and error logs. Each artifact is indexed in ETS
  for fast lookup and written to disk for durability.

  ## Storage layout

      priv/browser_artifacts/{task_id}/
        {timestamp}_{type}.{ext}

  ## Artifact types

  - `:screenshot` - PNG image
  - `:snapshot` - JSON page state
  - `:extraction` - JSON extracted data
  - `:planner_input` - JSON planner request
  - `:planner_output` - JSON planner response
  - `:policy_decision` - JSON policy evaluation
  - `:error` - JSON error details
  """

  use GenServer

  require Logger

  @type artifact_type ::
          :screenshot
          | :snapshot
          | :extraction
          | :planner_input
          | :planner_output
          | :policy_decision
          | :error

  @type artifact_entry :: %{
          task_id: String.t(),
          type: artifact_type(),
          path: String.t(),
          size_bytes: non_neg_integer(),
          created_at: DateTime.t()
        }

  @table_name :browser_artifacts

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store an artifact for a browser task.

  Returns the filesystem path where the artifact was written.
  """
  @spec store(String.t(), artifact_type(), binary() | map()) :: {:ok, String.t()} | {:error, term()}
  def store(task_id, type, data) when is_binary(task_id) do
    GenServer.call(__MODULE__, {:store, task_id, type, data}, 15_000)
  end

  @doc """
  List all artifacts for a task.
  """
  @spec list(String.t()) :: [artifact_entry()]
  def list(task_id) when is_binary(task_id) do
    case :ets.lookup(@table_name, task_id) do
      [] -> []
      entries -> Enum.map(entries, fn {_key, entry} -> entry end)
    end
  end

  @doc """
  Read an artifact from disk by path.
  """
  @spec read(String.t()) :: {:ok, binary()} | {:error, term()}
  def read(path) when is_binary(path) do
    File.read(path)
  end

  @doc """
  Get the base directory for artifacts.
  """
  @spec base_dir() :: String.t()
  def base_dir do
    Application.get_env(:prismatic_browser, :artifact_dir, default_base_dir())
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [:named_table, :bag, :public, read_concurrency: true])
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:store, task_id, type, data}, _from, state) do
    case write_artifact(task_id, type, data) do
      {:ok, path, size} ->
        entry = %{
          task_id: task_id,
          type: type,
          path: path,
          size_bytes: size,
          created_at: DateTime.utc_now()
        }

        :ets.insert(@table_name, {task_id, entry})
        Logger.debug("Artifact stored: #{type} for task #{task_id} at #{path} (#{size} bytes)")

        :telemetry.execute(
          [:prismatic_browser, :artifact, :stored],
          %{size_bytes: size},
          %{task_id: task_id, type: type, path: path}
        )

        {:reply, {:ok, path}, state}

      {:error, reason} = error ->
        Logger.warning("Failed to store artifact #{type} for task #{task_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  # Private helpers

  defp write_artifact(task_id, type, data) do
    dir = Path.join(base_dir(), task_id)
    File.mkdir_p!(dir)

    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    ext = extension_for(type)
    filename = "#{timestamp}_#{type}.#{ext}"
    path = Path.join(dir, filename)

    content = encode_artifact(type, data)

    case File.write(path, content) do
      :ok -> {:ok, path, byte_size(content)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp encode_artifact(:screenshot, data) when is_binary(data), do: data

  defp encode_artifact(_type, data) when is_binary(data), do: data

  defp encode_artifact(_type, data) when is_map(data) or is_list(data) do
    Jason.encode!(data, pretty: true)
  end

  defp encode_artifact(_type, data), do: inspect(data)

  defp extension_for(:screenshot), do: "png"
  defp extension_for(_), do: "json"

  defp default_base_dir do
    Path.join(:code.priv_dir(:prismatic_browser), "browser_artifacts")
  end
end
