defmodule PrismaticConvergence.Pipeline.StateTest do
  use ExUnit.Case, async: true

  alias PrismaticConvergence.Pipeline.State

  describe "new/1" do
    test "creates state with domain" do
      state = State.new(domain: "example.com")

      assert state.domain == "example.com"
      assert state.status == :idle
      assert state.frameworks == [:nis2, :zkb]
      assert state.discovery_opts == []
      assert state.surface == nil
      assert state.rating == nil
      assert state.compliance == nil
      assert state.dd_case == nil
      assert state.learn_targets == nil
      assert state.api_endpoints == nil
      assert state.timings == %{}
      assert state.errors == %{}
      assert state.started_at == nil
      assert state.total_duration_ms == nil
    end

    test "generates unique ID" do
      state1 = State.new(domain: "a.example.com")
      state2 = State.new(domain: "b.example.com")

      assert is_binary(state1.id)
      assert is_binary(state2.id)
      assert state1.id != state2.id
    end

    test "ID has expected format" do
      state = State.new(domain: "example.com")

      assert String.starts_with?(state.id, "conv-")
      # Format: conv-YYYYMMDD-HHMMSS-xxxxxxxx
      parts = String.split(state.id, "-")
      assert length(parts) >= 4
    end

    test "accepts custom frameworks" do
      state = State.new(domain: "example.com", frameworks: [:nis2])
      assert state.frameworks == [:nis2]
    end

    test "accepts custom discovery_opts" do
      state = State.new(domain: "example.com", discovery_opts: [depth: :deep])
      assert state.discovery_opts == [depth: :deep]
    end

    test "raises on missing domain" do
      assert_raise KeyError, ~r/key :domain not found/, fn ->
        State.new(frameworks: [:nis2])
      end
    end
  end

  describe "record_timing/3" do
    test "stores timing for a stage" do
      state = State.new(domain: "example.com")
      updated = State.record_timing(state, :discover, 150)

      assert updated.timings == %{discover: 150}
    end

    test "accumulates timings across stages" do
      state =
        State.new(domain: "example.com")
        |> State.record_timing(:discover, 150)
        |> State.record_timing(:rate, 50)
        |> State.record_timing(:comply, 75)

      assert state.timings == %{discover: 150, rate: 50, comply: 75}
    end

    test "overwrites timing for same stage" do
      state =
        State.new(domain: "example.com")
        |> State.record_timing(:discover, 150)
        |> State.record_timing(:discover, 200)

      assert state.timings == %{discover: 200}
    end
  end

  describe "record_error/3" do
    test "stores error for a stage" do
      state = State.new(domain: "example.com")
      updated = State.record_error(state, :discover, :timeout)

      assert updated.errors == %{discover: :timeout}
    end

    test "accumulates errors across stages" do
      state =
        State.new(domain: "example.com")
        |> State.record_error(:discover, :timeout)
        |> State.record_error(:rate, :not_available)

      assert state.errors == %{discover: :timeout, rate: :not_available}
    end
  end

  describe "set_current_stage/2" do
    test "sets current stage" do
      state = State.new(domain: "example.com")
      updated = State.set_current_stage(state, :rate)

      assert updated.current_stage == :rate
    end

    test "can set to nil for completion" do
      state = State.new(domain: "example.com")
      updated = State.set_current_stage(state, nil)

      assert updated.current_stage == nil
    end
  end

  describe "has_errors?/1" do
    test "returns false for no errors" do
      state = State.new(domain: "example.com")
      refute State.has_errors?(state)
    end

    test "returns true when errors present" do
      state =
        State.new(domain: "example.com")
        |> State.record_error(:discover, :timeout)

      assert State.has_errors?(state)
    end
  end

  describe "failed_stages/1" do
    test "returns empty list when no errors" do
      state = State.new(domain: "example.com")
      assert State.failed_stages(state) == []
    end

    test "returns stages that failed" do
      state =
        State.new(domain: "example.com")
        |> State.record_error(:discover, :timeout)
        |> State.record_error(:rate, :unavailable)

      failed = State.failed_stages(state)
      assert :discover in failed
      assert :rate in failed
      assert length(failed) == 2
    end
  end

  describe "successful_stages/1" do
    test "returns empty list when no timings" do
      state = State.new(domain: "example.com")
      assert State.successful_stages(state) == []
    end

    test "returns stages with timings but no errors" do
      state =
        State.new(domain: "example.com")
        |> State.record_timing(:discover, 100)
        |> State.record_timing(:rate, 50)
        |> State.record_error(:rate, :unavailable)

      successful = State.successful_stages(state)
      assert :discover in successful
      refute :rate in successful
      assert length(successful) == 1
    end
  end

  describe "to_map/1" do
    test "serializes state to map" do
      state =
        State.new(domain: "example.com")
        |> State.record_timing(:discover, 100)
        |> State.record_timing(:rate, 50)
        |> State.record_error(:rate, :unavailable)

      result = State.to_map(state)

      assert result.id == state.id
      assert result.domain == "example.com"
      assert result.status == :idle
      assert result.frameworks == [:nis2, :zkb]
      assert result.has_surface == false
      assert result.has_rating == false
      assert result.has_compliance == false
      assert result.has_dd_case == false
      assert result.learn_target_count == 0
      assert result.api_endpoint_count == 0
      assert is_map(result.timings)
      assert is_map(result.errors)
      assert is_list(result.successful_stages)
      assert is_list(result.failed_stages)
    end

    test "serializes errors as inspected strings" do
      state =
        State.new(domain: "example.com")
        |> State.record_error(:discover, {:timeout, 25_000})

      result = State.to_map(state)

      assert result.errors[:discover] == "{:timeout, 25000}"
    end

    test "counts learn_targets correctly" do
      state = %{State.new(domain: "example.com") | learn_targets: [%{}, %{}, %{}]}
      result = State.to_map(state)

      assert result.learn_target_count == 3
    end

    test "counts api_endpoints correctly" do
      state = %{State.new(domain: "example.com") | api_endpoints: [%{}, %{}]}
      result = State.to_map(state)

      assert result.api_endpoint_count == 2
    end

    test "handles nil learn_targets and api_endpoints" do
      state = State.new(domain: "example.com")
      result = State.to_map(state)

      assert result.learn_target_count == 0
      assert result.api_endpoint_count == 0
    end
  end
end
