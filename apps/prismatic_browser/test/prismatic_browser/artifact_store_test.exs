defmodule PrismaticBrowser.ArtifactStoreTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowser.ArtifactStore

  @moduletag :tmp_dir

  setup %{tmp_dir: tmp_dir} do
    Application.put_env(:prismatic_browser, :artifact_dir, tmp_dir)

    # Start the ArtifactStore if not running
    case GenServer.whereis(ArtifactStore) do
      nil ->
        {:ok, _pid} = ArtifactStore.start_link([])
        :ok

      _pid ->
        :ok
    end

    :ok
  end

  test "stores and lists binary artifacts" do
    task_id = "test_#{System.unique_integer([:positive])}"
    assert {:ok, path} = ArtifactStore.store(task_id, :screenshot, <<1, 2, 3>>)
    assert File.exists?(path)
    assert {:ok, <<1, 2, 3>>} = ArtifactStore.read(path)

    entries = ArtifactStore.list(task_id)
    assert length(entries) == 1
    assert hd(entries).type == :screenshot
  end

  test "stores JSON-encodable map artifacts" do
    task_id = "test_#{System.unique_integer([:positive])}"
    data = %{key: "value", nested: %{a: 1}}
    assert {:ok, path} = ArtifactStore.store(task_id, :extraction, data)
    assert String.ends_with?(path, ".json")

    {:ok, content} = ArtifactStore.read(path)
    assert Jason.decode!(content)["key"] == "value"
  end

  test "stores multiple artifacts for same task" do
    task_id = "test_#{System.unique_integer([:positive])}"
    ArtifactStore.store(task_id, :screenshot, <<1>>)
    ArtifactStore.store(task_id, :snapshot, %{url: "https://example.com"})
    ArtifactStore.store(task_id, :policy_decision, %{verdict: "allow"})

    entries = ArtifactStore.list(task_id)
    assert length(entries) == 3
  end

  test "returns empty list for unknown task" do
    assert [] = ArtifactStore.list("nonexistent_task")
  end

  test "read returns error for missing file" do
    assert {:error, :enoent} = ArtifactStore.read("/tmp/nonexistent_file.json")
  end
end
