defmodule PrismaticApi.DevTools.MockServerTest do
  @moduledoc """
  Comprehensive tests for Mock Server.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.DevTools.MockServer

  setup do
    case GenServer.whereis(MockServer) do
      nil -> start_supervised!(MockServer)
      _pid -> :ok
    end

    # Reset mock server state
    MockServer.disable()
    MockServer.clear_mocks()

    :ok
  end

  describe "enable/0" do
    test "enables mock mode" do
      result = MockServer.enable()
      assert result == :ok
      assert MockServer.enabled?() == true
    end
  end

  describe "disable/0" do
    test "disables mock mode" do
      MockServer.enable()
      result = MockServer.disable()
      assert result == :ok
      assert MockServer.enabled?() == false
    end
  end

  describe "enabled?/0" do
    test "returns false by default" do
      MockServer.disable()
      assert MockServer.enabled?() == false
    end

    test "returns true when enabled" do
      MockServer.enable()
      assert MockServer.enabled?() == true
    end
  end

  describe "add_mock/3" do
    test "adds mock response" do
      result =
        MockServer.add_mock("test_app", "test_action", %{
          response: %{success: true},
          status: 200
        })

      assert result == :ok
    end

    test "adds mock with delay" do
      result =
        MockServer.add_mock("delayed_app", "action", %{
          response: %{data: "test"},
          delay: 100
        })

      assert result == :ok
    end

    test "adds mock with error injection" do
      result =
        MockServer.add_mock("error_app", "action", %{
          response: %{},
          error: :simulated_error
        })

      assert result == :ok
    end
  end

  describe "remove_mock/2" do
    test "removes mock response" do
      MockServer.add_mock("remove_app", "action", %{response: %{}})
      result = MockServer.remove_mock("remove_app", "action")
      assert result == :ok
    end
  end

  describe "clear_mocks/0" do
    test "clears all mocks" do
      MockServer.add_mock("clear1", "action", %{response: %{}})
      MockServer.add_mock("clear2", "action", %{response: %{}})

      result = MockServer.clear_mocks()
      assert result == :ok
    end
  end

  describe "get_mock_response/3" do
    test "returns mock response when exists" do
      MockServer.add_mock("get_app", "action", %{
        response: %{data: "mocked"},
        status: 200
      })

      result = MockServer.get_mock_response("get_app", "action")
      assert {:ok, config} = result
      assert config.response == %{data: "mocked"}
    end

    test "returns error when no mock exists" do
      result = MockServer.get_mock_response("nonexistent", "action")
      assert result == {:error, :no_mock}
    end
  end

  describe "apply_mock/1" do
    test "applies mock response" do
      config = %{
        response: %{data: "test"},
        status: 200,
        delay: 0,
        headers: %{},
        error: nil
      }

      result = MockServer.apply_mock(config)
      assert {:ok, response} = result
      assert response.body == %{data: "test"}
      assert response.status == 200
    end

    test "applies mock with error" do
      config = %{
        response: %{},
        status: 500,
        delay: 0,
        headers: %{},
        error: :test_error
      }

      result = MockServer.apply_mock(config)
      assert result == {:error, :test_error}
    end
  end

  describe "start_recording/0" do
    test "starts recording mode" do
      result = MockServer.start_recording()
      assert result == :ok
    end
  end

  describe "stop_recording/0" do
    test "stops recording mode" do
      MockServer.start_recording()
      result = MockServer.stop_recording()
      assert result == :ok
    end
  end

  describe "record/4" do
    test "records request/response pair" do
      MockServer.start_recording()
      result = MockServer.record("app", "action", %{param: "value"}, %{result: "data"})
      assert result == :ok
      MockServer.stop_recording()
    end
  end

  describe "get_recordings/0" do
    test "returns list of recordings" do
      MockServer.start_recording()
      MockServer.record("app", "action", %{}, %{})
      MockServer.stop_recording()

      result = MockServer.get_recordings()
      assert is_list(result)
    end
  end

  describe "stats/0" do
    test "returns mock server statistics" do
      result = MockServer.stats()
      assert is_map(result)
      assert Map.has_key?(result, :enabled)
      assert Map.has_key?(result, :mock_count)
    end
  end
end
