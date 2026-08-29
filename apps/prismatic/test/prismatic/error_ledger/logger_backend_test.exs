defmodule Prismatic.ErrorLedger.LoggerBackendTest do
  @moduledoc """
  Behavioural tests for `Prismatic.ErrorLedger.LoggerBackend`.

  The backend is a `:gen_event` handler, so it is driven directly through
  `init/1`, `handle_event/2`, `handle_call/2` and `terminate/2` rather than by
  attaching it to the live Logger.

  Includes the regression test for the layering fix: `broadcast_to_pubsub/1`
  publishes the plain domain tuple `{:new_error, map}` on `Prismatic.PubSub`
  instead of reaching into `PrismaticWeb.Endpoint` by runtime reflection. The
  endpoint path wrapped the payload in a `%Phoenix.Socket.Broadcast{}` struct,
  which forced this domain app to depend on :phoenix. If the reflection is
  restored, subscribers receive a struct and the tuple match below fails.
  """

  # Not async: the backend reads its whole configuration from the global
  # :prismatic/:logger application environment, which these tests mutate.
  use ExUnit.Case, async: false

  alias Prismatic.ErrorLedger.LoggerBackend
  alias Prismatic.ErrorLedger.Writer

  @moduletag :unit

  @base_dir "test/tmp/error_ledger_logger_backend"

  # Logger's legacy 2-tuple timestamp shape accepted by Event.new/4.
  @timestamp {{2026, 8, 28}, {10, 30, 0}}
  @iso_timestamp "2026-08-28T10:30:00Z"

  setup do
    test_dir = Path.join(@base_dir, Base.encode16(:crypto.strong_rand_bytes(8), case: :lower))
    File.rm_rf!(test_dir)
    File.mkdir_p!(test_dir)

    Application.put_env(:prismatic, :error_ledger,
      enabled: true,
      storage_dir: test_dir,
      blackboard_enabled: false,
      knowledge_saver_enabled: false,
      pubsub_enabled: false
    )

    Application.put_env(:logger, LoggerBackend, level: :warning)

    on_exit(fn ->
      File.rm_rf!(test_dir)
      Application.delete_env(:prismatic, :error_ledger)
      Application.delete_env(:logger, LoggerBackend)
    end)

    {:ok, test_dir: test_dir}
  end

  describe "init/1" do
    test "the bare-module form and the {module, []} form build the same state" do
      assert {:ok, from_module} = LoggerBackend.init(LoggerBackend)
      assert {:ok, from_tuple} = LoggerBackend.init({LoggerBackend, []})

      assert from_module == from_tuple
      assert from_module.level == :warning
      assert from_module.metadata == :all
      assert from_module.enabled == true
      assert from_module.writer_state.file == nil
      assert from_module.writer_state.events_written == 0
    end

    test "opts win over the :logger application env, which wins over the defaults" do
      Application.put_env(:logger, LoggerBackend, level: :warning, metadata: [:session_id])

      assert {:ok, state} = LoggerBackend.init({LoggerBackend, level: :error})

      assert state.level == :error
      assert state.metadata == [:session_id]
    end

    test "integration switches are read from the :prismatic error_ledger env" do
      update_ledger_env(
        blackboard_enabled: true,
        knowledge_saver_enabled: false,
        pubsub_enabled: true
      )

      assert {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      assert state.integrations == %{blackboard: true, knowledge_saver: false, pubsub: true}
    end

    test "fails with {:writer_init_failed, _} when the storage directory cannot be created",
         %{test_dir: test_dir} do
      blocker = Path.join(test_dir, "blocker")
      File.write!(blocker, "a regular file, not a directory")
      update_ledger_env(storage_dir: Path.join(blocker, "nested"))

      assert {:error, {:writer_init_failed, {:mkdir_failed, :enotdir}}} =
               LoggerBackend.init({LoggerBackend, []})
    end
  end

  describe "handle_call/2" do
    test ":state echoes the state back as both reply and next state" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      assert {:ok, ^state, ^state} = LoggerBackend.handle_call(:state, state)
    end

    test "{:configure, opts} replies :ok, re-levels, and keeps the open writer state" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :warning})
      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "before reconfigure"), state)

      assert {:ok, :ok, reconfigured} =
               LoggerBackend.handle_call({:configure, [level: :error, metadata: [:pid]]}, state)

      assert reconfigured.level == :error
      assert reconfigured.metadata == [:pid]
      # The file handle and the write counters survive a reconfigure.
      assert reconfigured.writer_state == state.writer_state
      assert reconfigured.writer_state.events_written == 1

      assert :ok = LoggerBackend.terminate(:normal, reconfigured)
    end

    test "configure takes enabled/integration flags from app env and ignores them in opts" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      assert state.enabled == true
      assert state.integrations.pubsub == false

      update_ledger_env(enabled: false, pubsub_enabled: true)

      opts = [enabled: true, pubsub_enabled: false]
      assert {:ok, :ok, reconfigured} = LoggerBackend.handle_call({:configure, opts}, state)

      # opts are merged only over the :logger env; :enabled and the integration
      # switches are always re-read from :prismatic, :error_ledger.
      assert reconfigured.enabled == false
      assert reconfigured.integrations.pubsub == true
    end
  end

  describe "handle_event/2 level filtering" do
    test "captures :error when the configured level is :warning" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :warning})

      assert {:ok, written} = LoggerBackend.handle_event(log_event(:error, "boom"), state)
      assert written.writer_state.events_written == 1

      assert [event] = drain(written)
      assert event.level == :error
      assert event.message == "boom"
    end

    test "captures :warning when the configured level is :warning" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :warning})

      assert {:ok, written} = LoggerBackend.handle_event(log_event(:warning, "careful"), state)

      assert [event] = drain(written)
      assert event.level == :warning
    end

    test "drops :warning when the configured level is :error, leaving state untouched" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :error})

      assert {:ok, ^state} = LoggerBackend.handle_event(log_event(:warning, "ignored"), state)
      assert state.writer_state.events_written == 0
      assert drain(state) == []
    end

    test "never captures :info or :debug, even when the configured level is :debug" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :debug})

      assert {:ok, ^state} = LoggerBackend.handle_event(log_event(:info, "fyi"), state)
      assert {:ok, ^state} = LoggerBackend.handle_event(log_event(:debug, "trace"), state)

      assert drain(state) == []
    end

    test "drops every event while the ledger is disabled" do
      update_ledger_env(enabled: false)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      assert state.enabled == false

      assert {:ok, ^state} = LoggerBackend.handle_event(log_event(:error, "suppressed"), state)
      assert drain(state) == []
    end

    test "ignores messages that are not Logger events" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      assert {:ok, ^state} =
               LoggerBackend.handle_event({:error, self(), :not_a_logger_event}, state)

      assert {:ok, ^state} = LoggerBackend.handle_event(:some_unrelated_event, state)
      assert drain(state) == []
    end
  end

  describe "flush, info, code_change and terminate" do
    test ":flush on a writer that never opened a file is a no-op" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      assert {:ok, ^state} = LoggerBackend.handle_event(:flush, state)
    end

    test ":flush makes already-written events readable without closing the writer" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "flushed"), state)

      assert {:ok, ^state} = LoggerBackend.handle_event(:flush, state)

      assert {:ok, [event]} = Writer.read_events_for_date(Date.utc_today())
      assert event.message == "flushed"

      # Still open: a further event appends to the same file.
      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "after flush"), state)
      assert Enum.map(drain(state), & &1.message) == ["flushed", "after flush"]
    end

    test "stray info messages and code_change/3 leave the state alone" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      assert {:ok, ^state} = LoggerBackend.handle_info(:tick, state)

      assert {:ok, ^state} =
               LoggerBackend.handle_info({:DOWN, make_ref(), :process, self(), :x}, state)

      assert {:ok, ^state} = LoggerBackend.code_change("1.0.0", state, nil)
    end

    test "terminate/2 closes the writer so buffered events land on disk" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "durable"), state)

      assert :ok = LoggerBackend.terminate(:shutdown, state)

      assert {:ok, [event]} = Writer.read_events_for_date(Date.utc_today())
      assert event.message == "durable"
    end
  end

  describe "event map shaping" do
    test "hoists known metadata to top-level fields and drops nil-valued ones" do
      subscribe_to_errors()
      update_ledger_env(pubsub_enabled: true)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      metadata = [
        module: Prismatic.ErrorLedger.LoggerBackend,
        function: :handle_event,
        file: "lib/prismatic/error_ledger/logger_backend.ex",
        line: 138,
        session_id: "sess-1",
        job_id: "job-1",
        request_id: "req-9",
        attempt: 3
      ]

      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "shaped", metadata), state)

      assert_receive {:new_error, map}, 2_000

      assert map.level == "error"
      assert map.node == Atom.to_string(node())
      assert map.ts == @iso_timestamp
      assert map.message == "shaped"
      assert map.component == "Prismatic.ErrorLedger.LoggerBackend"
      assert map.function == "handle_event"
      assert map.file == "lib/prismatic/error_ledger/logger_backend.ex"
      assert map.line == 138
      assert map.session_id == "sess-1"
      assert map.job_id == "job-1"
      assert String.starts_with?(map.id, "evt_")

      # Hoisted keys are removed from the free-form metadata bag; the rest stays.
      assert map.metadata == %{request_id: "req-9", attempt: 3}

      # Fields with no value are omitted entirely rather than serialized as null.
      refute Map.has_key?(map, :stacktrace)
      refute Map.has_key?(map, :artifact_id)
      refute Map.has_key?(map, :pid)
      refute Map.has_key?(map, :app)

      assert :ok = LoggerBackend.terminate(:normal, state)
    end

    test "omits :metadata when every supplied key is hoisted, and formats iodata messages" do
      subscribe_to_errors()
      update_ledger_env(pubsub_enabled: true)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      message = ["io", ?d, ["ata ", "message"]]
      metadata = [module: Prismatic.ErrorLedger.Writer, line: 7]

      {:ok, state} = LoggerBackend.handle_event(log_event(:error, message, metadata), state)

      assert_receive {:new_error, map}, 2_000

      assert map.message == "iodata message"
      assert map.component == "Prismatic.ErrorLedger.Writer"
      refute Map.has_key?(map, :metadata)

      assert :ok = LoggerBackend.terminate(:normal, state)
    end

    test "the shaped map is exactly what gets persisted as JSONL" do
      subscribe_to_errors()
      update_ledger_env(pubsub_enabled: true)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      metadata = [module: Prismatic.ErrorLedger.LoggerBackend, session_id: "sess-42"]
      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "persisted", metadata), state)

      assert_receive {:new_error, broadcast_map}, 2_000
      assert [event] = drain(state)

      assert event.id == broadcast_map.id
      assert event.message == broadcast_map.message
      assert event.session_id == broadcast_map.session_id
      assert Atom.to_string(event.level) == broadcast_map.level
      assert DateTime.to_iso8601(event.ts) == broadcast_map.ts
    end
  end

  describe "PubSub layering (regression)" do
    test "publishes a plain {:new_error, map} domain tuple, not a web broadcast struct" do
      subscribe_to_errors()
      update_ledger_env(pubsub_enabled: true)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "layering"), state)

      # The reverted implementation went through PrismaticWeb.Endpoint.broadcast/3,
      # which delivers %Phoenix.Socket.Broadcast{topic:, event:, payload:} instead
      # of this tuple. This match is what pins the domain-only contract.
      assert_receive {:new_error, payload}, 2_000

      assert is_map(payload)
      refute is_struct(payload)
      assert payload.message == "layering"
      assert payload.level == "error"

      assert :ok = LoggerBackend.terminate(:normal, state)
    end

    test "publishes on the \"errors\" topic of Prismatic.PubSub only" do
      subscribe_to_errors()
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "log_stream")
      update_ledger_env(pubsub_enabled: true)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "topic check"), state)

      assert_receive {:new_error, %{message: "topic check"}}, 2_000
      refute_receive {:new_log, _}, 200

      assert :ok = LoggerBackend.terminate(:normal, state)
    end

    test "publishes nothing when the pubsub integration is switched off" do
      subscribe_to_errors()
      update_ledger_env(pubsub_enabled: false)
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      {:ok, state} = LoggerBackend.handle_event(log_event(:error, "silent"), state)

      refute_receive {:new_error, _}, 300
      # The event is still persisted; only the broadcast is suppressed.
      assert [%{message: "silent"}] = drain(state)
    end

    test "publishes nothing for events filtered out by level" do
      subscribe_to_errors()
      update_ledger_env(pubsub_enabled: true)
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :error})

      {:ok, ^state} = LoggerBackend.handle_event(log_event(:warning, "below threshold"), state)

      refute_receive {:new_error, _}, 300
    end
  end

  ## Helpers

  defp log_event(level, message, metadata \\ []) do
    {level, self(), {Logger, message, @timestamp, metadata}}
  end

  defp update_ledger_env(overrides) do
    current = Application.get_env(:prismatic, :error_ledger, [])
    Application.put_env(:prismatic, :error_ledger, Keyword.merge(current, overrides))
  end

  # Closes the backend's writer (flushing the delayed-write buffer) and reads
  # back every event the backend persisted for today.
  defp drain(state) do
    :ok = LoggerBackend.terminate(:normal, state)
    {:ok, events} = Writer.read_events_for_date(Date.utc_today())
    events
  end

  defp subscribe_to_errors do
    if is_nil(Process.whereis(Prismatic.PubSub)) do
      start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
    end

    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "errors")
  end
end
