defmodule PrismaticAudio.SessionTest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.Session

  setup do
    session_id = "test_session_#{:rand.uniform(1000)}"

    {:ok, pid} = start_supervised({Session,
      session_id: session_id,
      user_id: "test_user",
      channel_pid: self()
    })

    {:ok, session_id: session_id, pid: pid}
  end

  describe "session lifecycle" do
    test "starts with correct initial state", %{session_id: session_id} do
      stats = Session.get_stats(session_id)

      assert stats.session_id == session_id
      assert stats.user_id == "test_user"
      assert stats.total_chunks == 0
      assert stats.buffer_size == 0
    end

    test "processes audio chunks", %{session_id: session_id} do
      # Send a small audio chunk
      audio_data = :crypto.strong_rand_bytes(1024)
      Session.process_audio(session_id, audio_data)

      # Wait a bit for async processing
      Process.sleep(10)

      stats = Session.get_stats(session_id)
      assert stats.buffer_size > 0
    end

    test "updates configuration", %{session_id: session_id} do
      new_config = %{language: "en"}
      assert :ok = Session.update_config(session_id, new_config)

      stats = Session.get_stats(session_id)
      assert stats.config.language == "en"
    end
  end
end
