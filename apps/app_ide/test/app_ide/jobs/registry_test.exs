defmodule AppIde.Jobs.RegistryTest do
  use ExUnit.Case, async: false

  alias AppIde.Jobs.Registry

  setup do
    # Start the registry if not already started
    case GenServer.whereis(Registry) do
      nil ->
        {:ok, _pid} = Registry.start_link([])
        :ok

      _pid ->
        :ok
    end

    # Clean ETS table
    :ets.delete_all_objects(:app_ide_jobs)

    %{session_id: "test_ses_#{System.unique_integer([:positive])}"}
  end

  describe "register_job/4" do
    test "creates a new job entry", %{session_id: session_id} do
      assert {:ok, job_id} =
               Registry.register_job(session_id, :read_file, "read_file:main.ex", "/tmp/ws")

      assert is_binary(job_id)
      assert String.starts_with?(job_id, "job_")
    end

    test "registered job has pending status", %{session_id: session_id} do
      {:ok, job_id} =
        Registry.register_job(session_id, :read_file, "read_file:main.ex", "/tmp/ws")

      assert {:ok, job} = Registry.get_job(job_id)
      assert job.status == :pending
      assert job.session_id == session_id
      assert job.type == :read_file
    end
  end

  describe "update_status/3" do
    test "transitions job through lifecycle", %{session_id: session_id} do
      {:ok, job_id} =
        Registry.register_job(session_id, :read_file, "read_file:main.ex", "/tmp/ws")

      assert :ok = Registry.update_status(job_id, :running)
      {:ok, job} = Registry.get_job(job_id)
      assert job.status == :running
      assert job.started_at != nil

      assert :ok = Registry.update_status(job_id, :completed, %{result: "content"})
      {:ok, job} = Registry.get_job(job_id)
      assert job.status == :completed
      assert job.completed_at != nil
    end

    test "returns error for non-existent job" do
      assert {:error, :not_found} = Registry.update_status("nonexistent", :running)
    end
  end

  describe "list_jobs/1" do
    test "lists jobs for a specific session", %{session_id: session_id} do
      {:ok, _} = Registry.register_job(session_id, :read_file, "read:a.ex", "/tmp/ws")
      {:ok, _} = Registry.register_job(session_id, :read_file, "read:b.ex", "/tmp/ws")
      {:ok, _} = Registry.register_job("other_session", :read_file, "read:c.ex", "/tmp/ws")

      jobs = Registry.list_jobs(session_id)
      assert length(jobs) == 2
      assert Enum.all?(jobs, &(&1.session_id == session_id))
    end
  end

  describe "running_count/1" do
    test "counts only running jobs", %{session_id: session_id} do
      {:ok, id1} = Registry.register_job(session_id, :read_file, "read:a.ex", "/tmp/ws")
      {:ok, id2} = Registry.register_job(session_id, :read_file, "read:b.ex", "/tmp/ws")
      {:ok, _id3} = Registry.register_job(session_id, :read_file, "read:c.ex", "/tmp/ws")

      Registry.update_status(id1, :running)
      Registry.update_status(id2, :running)

      assert Registry.running_count(session_id) == 2
    end
  end
end
