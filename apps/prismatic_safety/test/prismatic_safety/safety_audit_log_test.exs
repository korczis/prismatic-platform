defmodule Prismatic.Safety.SafetyAuditLogTest do
  # async: false - the recovery tests stop the application's globally named
  # SafetyAuditLog and reuse its fixed DETS table name, so nothing else may log to it
  # or open that table while they run.
  use ExUnit.Case, async: false

  alias Prismatic.Safety.SafetyAuditLog

  @app_supervisor PrismaticSafety.Supervisor
  @fixture_table :safety_audit_log_test_fixture

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(SafetyAuditLog)
    end

    test "exports log function" do
      assert function_exported?(SafetyAuditLog, :log, 5)
    end
  end

  describe "corruption_reason?/1 (#2031)" do
    # Only damage to the file itself may trigger a quarantine. Quarantining on an
    # environmental error renames a perfectly readable log aside and starts a new
    # chain beside it - the silent separation of evidence the log exists to prevent.

    test "file damage reported by DETS is corruption" do
      for reason <- [
            {:not_a_dets_file, ~c"/tmp/x.dets"},
            {:tooshort, ~c"/tmp/x.dets"},
            {:bad_version, ~c"/tmp/x.dets"},
            {:needs_repair, ~c"/tmp/x.dets"},
            {:cannot_repair, ~c"/tmp/x.dets"},
            {:bad_freelists, ~c"/tmp/x.dets"},
            {:premature_eof, ~c"/tmp/x.dets"},
            {:bad_object_header, ~c"/tmp/x.dets"},
            {{:bad_object, :do_trav_bins}, ~c"/tmp/x.dets"},
            {{:bad_object, :do_trav_bins, <<0>>}, ~c"/tmp/x.dets"}
          ] do
        assert SafetyAuditLog.corruption_reason?(reason),
               "expected corruption: #{inspect(reason)}"
      end
    end

    test "environmental and configuration errors are not corruption" do
      for reason <- [
            {:file_error, ~c"/tmp/x.dets", :eacces},
            {:file_error, ~c"/tmp/x.dets", :eisdir},
            {:file_error, ~c"/tmp/x.dets", :enospc},
            {:file_error, ~c"/tmp/x.dets", :emfile},
            :incompatible_arguments,
            {:type_mismatch, ~c"/tmp/x.dets"},
            {:keypos_mismatch, ~c"/tmp/x.dets"},
            {:access_mode, ~c"/tmp/x.dets"},
            {:unexpected_dets_info, :undefined},
            :not_owner
          ] do
        refute SafetyAuditLog.corruption_reason?(reason),
               "expected not corruption: #{inspect(reason)}"
      end
    end
  end

  describe "an unreadable log is quarantined, not fatal (#2031)" do
    # SafetyAuditLog is an always-on child of PrismaticSafety.Application, so init/1
    # failing takes the whole application down. compute_next_id/1 used to add 1 to
    # whatever :dets.foldl/3 returned; on a damaged table that is {:error, reason}, so a
    # corrupt file raised ArithmeticError. Refusing to start is no better: it bricks
    # the app over a local file any unclean shutdown can damage. Continuing silently is
    # worse still, because restarting the entry sequence on top of an unreadable log is
    # exactly the gap a tamper-evident trail exists to close.

    setup do
      dir = Path.join(System.tmp_dir!(), "audit_log_test_#{System.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf(dir) end)
      suspend_app_audit_log()
      %{dir: dir, path: Path.join(dir, "safety_audit.dets")}
    end

    test "a healthy log with entries is opened normally and nothing is quarantined",
         %{dir: dir, path: path} do
      # Negative control: without it, the quarantine tests below would also pass if the
      # code quarantined unconditionally.
      write_dets_fixture!(path, [fixture_object(1), fixture_object(2)])

      assert {:ok, _pid} = start_log(path)
      assert SafetyAuditLog.count() == 2
      assert quarantined_files(dir) == []
    end

    test "a missing log is created empty and nothing is quarantined", %{dir: dir, path: path} do
      assert {:ok, _pid} = start_log(path)
      assert SafetyAuditLog.count() == 0
      assert SafetyAuditLog.by_category(:audit_log_quarantined) == []
      assert quarantined_files(dir) == []
    end

    test "a file :dets.open_file/2 refuses is moved aside and the supervisor still boots",
         %{dir: dir, path: path} do
      File.write!(path, "this is not a dets file")

      # The same shape as the application's tree: SafetyAuditLog under a :rest_for_one
      # supervisor with the application's restart budget. The original failure surfaced
      # as Supervisor.start_link/2 failing, not only as start_link/1 failing.
      assert {:ok, sup} =
               Supervisor.start_link(
                 [Supervisor.child_spec({SafetyAuditLog, dets_path: path}, restart: :temporary)],
                 strategy: :rest_for_one,
                 max_restarts: 5,
                 max_seconds: 60
               )

      # Unlinked so the test process exiting does not kill the child before
      # stop_log/1 closes its DETS table through terminate/2.
      Process.unlink(sup)
      assert [{SafetyAuditLog, pid, :worker, _}] = Supervisor.which_children(sup)
      assert is_pid(pid) and Process.alive?(pid)

      on_exit(fn ->
        stop_log(pid)
        Supervisor.stop(sup)
      end)

      # The damaged file is preserved under a timestamped name, not deleted and not
      # written over. Losing it would destroy whatever evidence it still held.
      assert [quarantined] = quarantined_files(dir)

      assert File.read!(Path.join(dir, quarantined)) == "this is not a dets file",
             "the quarantined file must still hold its original bytes"

      assert File.exists?(path), "a fresh log must be open at the original path"
      assert [genesis] = SafetyAuditLog.by_category(:audit_log_quarantined)
      assert genesis.metadata.quarantined_path == Path.join(dir, quarantined)
      assert genesis.metadata.reason =~ "not_a_dets_file"
    end

    test "a log that opens but fails traversal is quarantined and the new chain records it",
         %{dir: dir, path: path} do
      # A properly closed DETS file whose header is intact but whose object bytes are
      # not. DETS opens it without repair (so auto-repair cannot hide the damage) and
      # :dets.foldl/3 then returns {:error, _}: the opens-then-fails path that used to
      # raise ArithmeticError in compute_next_id/1.
      damaged = fixture_object(2)
      write_dets_fixture!(path, [fixture_object(1), damaged])
      damage_object!(path, damaged)
      assert_opens_then_fails_traversal!(path)

      damaged_bytes = File.read!(path)
      expected_sha256 = :crypto.hash(:sha256, damaged_bytes) |> Base.encode16(case: :lower)

      assert {:ok, _pid} = start_log(path)

      assert [quarantined] = quarantined_files(dir)
      quarantined_path = Path.join(dir, quarantined)

      assert File.read!(quarantined_path) == damaged_bytes,
             "the quarantined file must still hold its original bytes"

      # The quarantine is the first entry of the new log, not only a log line: without
      # it the new chain starts at id 1 with a zero previous hash and nothing in it
      # shows that an earlier log existed.
      assert [genesis] = SafetyAuditLog.by_category(:audit_log_quarantined)
      assert genesis.id == 1
      assert genesis.severity == :critical
      assert genesis.source == SafetyAuditLog
      assert genesis.metadata.quarantined_path == quarantined_path
      assert genesis.metadata.reason =~ "bad_object"

      # Digest and size bind the new chain to the quarantined bytes, so a later swap of
      # the .unreadable-* file is detectable from the tamper-evident log.
      assert genesis.metadata.sha256 == expected_sha256
      assert genesis.metadata.size_bytes == byte_size(damaged_bytes)

      assert SafetyAuditLog.count() == 1
      assert SafetyAuditLog.verify_integrity() == {:ok, :valid}
    end

    test "a failed reopen after the quarantine moves the damaged file back for the next start",
         %{dir: dir, path: path} do
      # The rename comes first. If the new log then cannot be opened (or its genesis
      # entry cannot be written, for instance on ENOSPC), stopping alone is not enough:
      # the supervisor and the application's fallback trees restart this child at once,
      # and that start would find no file at the path and begin a chain with no record
      # of the quarantined log.
      File.write!(path, "this is not a dets file")
      opens = :counters.new(1, [])

      open_file = fn name, args ->
        :counters.add(opens, 1, 1)

        case :counters.get(opens, 1) do
          1 -> :dets.open_file(name, args)
          _reopen -> {:error, {:file_error, Keyword.fetch!(args, :file), :enospc}}
        end
      end

      result = GenServer.start(SafetyAuditLog, dets_path: path, open_file: open_file)
      with {:ok, pid} <- result, do: on_exit(fn -> stop_log(pid) end)

      assert {:error, {:dets_open_failed, {:file_error, _file, :enospc}}} = result
      assert :counters.get(opens, 1) == 2, "the fixture must reach the reopen"
      assert quarantined_files(dir) == [], "the damaged file must not stay aside"
      assert File.read!(path) == "this is not a dets file"

      # The next start sees the same damage and quarantines it with a genesis entry.
      assert {:ok, _pid} = start_log(path)
      assert [quarantined] = quarantined_files(dir)
      assert File.read!(Path.join(dir, quarantined)) == "this is not a dets file"
      assert [genesis] = SafetyAuditLog.by_category(:audit_log_quarantined)
      assert genesis.metadata.quarantined_path == Path.join(dir, quarantined)
    end

    test "an environmental error leaves the file in place and refuses to start",
         %{dir: dir, path: path} do
      # A directory at the log path makes :dets.open_file/2 fail with
      # {:file_error, _, :eisdir}: nothing is wrong with any bytes, so nothing may be
      # renamed aside. (Permissions would also do, but chmod is ignored under root.)
      File.mkdir_p!(path)
      marker = Path.join(path, "marker")
      File.write!(marker, "untouched")

      assert {:error, {:dets_open_failed, {:file_error, _file, :eisdir}}} =
               GenServer.start(SafetyAuditLog, dets_path: path)

      assert File.dir?(path), "the path must not have been moved aside"
      assert File.read!(marker) == "untouched"
      assert quarantined_files(dir) == []
    end
  end

  # Stops the application's SafetyAuditLog through its supervisor and restarts it
  # after the test. GenServer.stop/3 on the :permanent child would be restarted at
  # once, race the test's own instance for the registered name and DETS table, and
  # spend the supervisor's max_restarts budget.
  defp suspend_app_audit_log do
    if Process.whereis(@app_supervisor) do
      case Supervisor.terminate_child(@app_supervisor, SafetyAuditLog) do
        :ok ->
          on_exit(fn ->
            assert {:ok, _pid} = Supervisor.restart_child(@app_supervisor, SafetyAuditLog)
          end)

        {:error, :not_found} ->
          :ok
      end
    end

    :ok
  end

  # Starts the log under its registered name, because the public API calls it by
  # name, but unlinked, and registers a stop. on_exit callbacks run in reverse order,
  # so the stop runs before the application's instance is restarted.
  defp start_log(path) do
    case GenServer.start(SafetyAuditLog, [dets_path: path], name: SafetyAuditLog) do
      {:ok, pid} = started ->
        on_exit(fn -> stop_log(pid) end)
        started

      other ->
        other
    end
  end

  # GenServer.stop/3 runs terminate/2, which closes the DETS table synchronously. A
  # :shutdown exit would not (the process does not trap exits), leaving the table
  # name registered to the test file while the application's instance reopens it.
  defp stop_log(pid) do
    if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    :ok
  end

  defp quarantined_files(dir) do
    dir |> File.ls!() |> Enum.filter(&String.contains?(&1, ".unreadable-"))
  end

  defp fixture_object(id), do: {id, %{id: id, marker: "safety-audit-fixture-entry-#{id}"}}

  defp write_dets_fixture!(path, objects) do
    {:ok, table} =
      :dets.open_file(@fixture_table, file: String.to_charlist(path), type: :set)

    :ok = :dets.insert(table, objects)
    :ok = :dets.close(table)
  end

  # DETS stores each object as term_to_binary(object) behind a slot header, and the
  # header MD5 covers only the file header. Overwriting the external-term-format
  # version byte (131) of one stored object leaves the header, the closed-properly
  # flag and the file size intact, so the file opens without repair and fails only
  # when traversal decodes that object.
  defp damage_object!(path, object) do
    bytes = File.read!(path)
    encoded = :erlang.term_to_binary(object)

    assert [{offset, _length}] = :binary.matches(bytes, encoded),
           "the fixture object must appear exactly once in the DETS file"

    <<head::binary-size(offset), 131, rest::binary>> = bytes
    File.write!(path, [head, <<0>>, rest])
  end

  # Proves the fixture exercises the path it is meant to: it opens with repair
  # disabled, and traversal reports corruption. If a future OTP release changed
  # either, this fails here instead of letting the test pass on another path.
  defp assert_opens_then_fails_traversal!(path) do
    assert {:ok, table} =
             :dets.open_file(@fixture_table,
               file: String.to_charlist(path),
               type: :set,
               access: :read,
               repair: false
             )

    try do
      assert is_integer(:dets.info(table, :size))
      assert {:error, reason} = :dets.foldl(fn object, acc -> [object | acc] end, [], table)
      # Checked against the reason itself, not corruption_reason?/1: the precondition
      # must hold on code that predates that function, so the test goes red there for
      # the boot failure and not for an undefined function.
      assert inspect(reason) =~ "bad_object", inspect(reason)
    after
      :dets.close(table)
    end
  end
end
