defmodule PrismaticWeb.AudioChannelTest do
  use PrismaticWeb.ChannelCase, async: true

  alias PrismaticWeb.AudioChannel

  setup do
    user = %{id: "test_user_123"}

    {:ok, _, socket} =
      PrismaticWeb.UserSocket
      |> socket("user_id", %{current_user: user})
      |> subscribe_and_join(AudioChannel, "audio:test_user_123")

    {:ok, socket: socket, user: user}
  end

  test "receives session_started message after join", %{socket: socket} do
    assert_push "session_started", %{session_id: _session_id}
  end

  test "processes audio chunks", %{socket: socket} do
    # Send a base64-encoded audio chunk
    audio_data = 1024 |> :crypto.strong_rand_bytes() |> Base.encode64()

    ref = push(socket, "audio_chunk", %{"data" => audio_data})
    assert_reply ref, :ok
  end

  test "responds to ping", %{socket: socket} do
    ref = push(socket, "ping", %{})
    assert_reply ref, :ok, %{pong: true}
  end

  test "can update config", %{socket: socket} do
    ref = push(socket, "config_update", %{language: "en"})
    assert_reply ref, :ok, %{message: "Config updated"}
  end
end
