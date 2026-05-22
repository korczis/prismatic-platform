defmodule PrismaticEmbodiment.IdentityInvariantEngine.PersonaRollbackManagerTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.IdentityInvariantEngine.PersonaRollbackManager

  describe "start_link/1" do
    test "starts GenServer registered under avatar_id" do
      avatar_id = :rand.uniform(1_000_000) + 3_000_000_000

      {:ok, pid} = PersonaRollbackManager.start_link(avatar_id)

      assert is_pid(pid)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "record_checkpoint/2" do
    test "accepts checkpoint data" do
      avatar_id = :rand.uniform(1_000_000) + 4_000_000_000

      {:ok, pid} = PersonaRollbackManager.start_link(avatar_id)

      assert :ok = PersonaRollbackManager.record_checkpoint(avatar_id, %{version: "0.1.0"})

      GenServer.stop(pid)
    end
  end
end
