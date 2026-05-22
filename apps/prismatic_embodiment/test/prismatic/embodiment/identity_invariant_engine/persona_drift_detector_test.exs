defmodule PrismaticEmbodiment.IdentityInvariantEngine.PersonaDriftDetectorTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.IdentityInvariantEngine.PersonaDriftDetector

  describe "module attributes" do
    test "is a GenServer module" do
      assert PersonaDriftDetector.__info__(:attributes)
             |> Enum.any?(fn {key, _} -> key == :behaviour end)
    end
  end

  describe "start_link/1" do
    test "starts GenServer registered under avatar_id" do
      avatar_id = :rand.uniform(1_000_000) + 1_000_000_000

      {:ok, pid} = PersonaDriftDetector.start_link(avatar_id)

      assert is_pid(pid)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "record_observation/2" do
    test "accepts tonal vector observation" do
      avatar_id = :rand.uniform(1_000_000) + 2_000_000_000

      {:ok, pid} = PersonaDriftDetector.start_link(avatar_id)

      assert :ok = PersonaDriftDetector.record_observation(avatar_id, [0.5, 0.6, 0.7, 0.8])

      GenServer.stop(pid)
    end
  end
end
