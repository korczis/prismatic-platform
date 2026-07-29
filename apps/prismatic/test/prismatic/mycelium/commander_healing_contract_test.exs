defmodule Prismatic.Mycelium.CommanderHealingContractTest do
  @moduledoc """
  Pins the honest-reporting contract of `heal_network/1`.

  🇨🇿 Proč tento test existuje:
    `heal_issues/2` dřív rozhodovalo o úspěchu hodem kostkou (`:rand.uniform(10) > 2`),
    takže volající viděl `healed: true` u poruch, kterých se nic nedotklo. Remediation
    backend neexistuje, takže se teď každá detekovaná porucha hlásí jako neopravená
    s důvodem. Bez tohoto testu by se fabrikované „healing" mohlo tiše vrátit — nebo
    by mohlo zmizet to poctivé hlášení.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  setup do
    if is_nil(Process.whereis(Commander)) do
      {:ok, pid} = Commander.start_link([])

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
      end)
    end

    :ok
  end

  describe "heal_network/1 reporting contract" do
    test "never claims a heal while no remediation backend exists" do
      assert {:ok, result} = Commander.heal_network()

      assert is_list(result.issues_detected)
      assert result.issues_healed == 0

      Enum.each(result.issues_detected, fn issue ->
        assert issue.healed == false
        assert issue.heal_status == :no_remediation_available
      end)
    end

    test "issues_healed always matches the issues actually marked healed" do
      assert {:ok, result} = Commander.heal_network()

      healed_count = Enum.count(result.issues_detected, & &1.healed)
      assert result.issues_healed == healed_count
    end

    test "health cannot improve when nothing was healed" do
      assert {:ok, result} = Commander.heal_network()

      assert is_float(result.health_before)
      assert is_float(result.health_after)
      # Nothing is repaired, so the reading must not drift upwards.
      assert result.health_after <= result.health_before
    end

    test "a dry run reports the same non-healing outcome" do
      assert {:ok, result} = Commander.heal_network(dry_run: true)

      assert result.issues_healed == 0
      assert result.health_after == result.health_before
    end

    test "targeted healing keeps the same contract" do
      assert {:ok, result} = Commander.heal_network(target: "broken-links")

      assert result.issues_healed == 0
      Enum.each(result.issues_detected, fn issue -> assert issue.healed == false end)
    end
  end
end
