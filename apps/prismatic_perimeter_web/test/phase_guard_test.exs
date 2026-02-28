defmodule PrismaticPerimeterWeb.PhaseGuardTest do
  use ExUnit.Case, async: true
  alias PrismaticPerimeterWeb.PhaseGuard

  describe "phase_enabled?/1" do
    test "returns true for enabled phases" do
      # Save current config
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3])

        assert PhaseGuard.phase_enabled?(1) == true
        assert PhaseGuard.phase_enabled?(2) == true
        assert PhaseGuard.phase_enabled?(3) == true
        assert PhaseGuard.phase_enabled?(4) == false
        assert PhaseGuard.phase_enabled?(5) == false
      after
        # Restore original config
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end

    test "returns false for invalid phase numbers" do
      assert PhaseGuard.phase_enabled?(0) == false
      assert PhaseGuard.phase_enabled?(6) == false
      assert PhaseGuard.phase_enabled?(-1) == false
    end

    test "defaults to Phase 1 only when not configured" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.delete_env(:prismatic_perimeter_web, :enabled_phases)

        assert PhaseGuard.phase_enabled?(1) == true
        assert PhaseGuard.phase_enabled?(2) == false
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end
  end

  describe "can_proceed_to?/1" do
    test "requires all prior phases to be enabled" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        # Valid progression
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3])
        assert PhaseGuard.can_proceed_to?(1) == true
        assert PhaseGuard.can_proceed_to?(2) == true
        assert PhaseGuard.can_proceed_to?(3) == true
        assert PhaseGuard.can_proceed_to?(4) == false

        # Invalid progression (gap in phases)
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 3])
        assert PhaseGuard.can_proceed_to?(1) == true
        assert PhaseGuard.can_proceed_to?(2) == false  # Missing
        assert PhaseGuard.can_proceed_to?(3) == false  # Can't proceed due to missing Phase 2
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end
  end

  describe "guard/2" do
    test "executes function when phase is enabled" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2])

        result = PhaseGuard.guard(2, fn -> {:ok, "executed"} end)
        assert result == {:ok, "executed"}
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end

    test "returns error when phase is disabled" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1])

        result = PhaseGuard.guard(2, fn -> {:ok, "executed"} end)
        assert result == {:error, :phase_disabled}
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end
  end

  describe "guard_with_fallback/3" do
    test "uses primary function when phase is enabled" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3, 4, 5])

        result = PhaseGuard.guard_with_fallback(5,
          fn -> {:ok, "database"} end,
          fn -> {:ok, "memory"} end
        )

        assert result == {:ok, "database"}
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end

    test "uses fallback function when phase is disabled" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3])

        result = PhaseGuard.guard_with_fallback(5,
          fn -> {:ok, "database"} end,
          fn -> {:ok, "memory"} end
        )

        assert result == {:ok, "memory"}
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end
  end

  describe "validate_configuration/0" do
    test "validates proper progressive configuration" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3])
        assert PhaseGuard.validate_configuration() == :ok
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end

    test "detects gaps in phase progression" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 3, 5])
        {:error, message} = PhaseGuard.validate_configuration()
        assert message =~ "Missing intermediate phases"
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end

    test "detects invalid phase numbers" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 6])
        {:error, message} = PhaseGuard.validate_configuration()
        assert message =~ "Invalid phase numbers"
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end

    test "detects empty configuration" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [])
        {:error, message} = PhaseGuard.validate_configuration()
        assert message =~ "No phases enabled"
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end
  end

  describe "status/0" do
    test "returns comprehensive phase status" do
      original = Application.get_env(:prismatic_perimeter_web, :enabled_phases)

      try do
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1])

        status = PhaseGuard.status()

        assert status.enabled_phases == [1]
        assert status.phase_status.health == true
        assert status.phase_status.discovery == false
        assert status.phase_status.rating == false
        assert status.phase_status.query == false
        assert status.phase_status.database == false
        assert status.configuration.canonical == true
        assert status.configuration.progressive == true
      after
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, original)
      end
    end
  end
end
