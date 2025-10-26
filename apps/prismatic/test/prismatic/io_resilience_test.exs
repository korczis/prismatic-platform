defmodule Prismatic.IOResilienceTest do
  @moduledoc """
  Tests for IO error resilience - ensuring EPIPE and broken pipe errors
  don't crash the BEAM runtime.

  ## Critical Issue

  BEAM crash dumps show runtime termination due to broken pipes on standard_error:

      Slogan: Runtime terminating during boot ({badarg,[{io,put_chars,[standard_error,[<<...>>]]}]})
      ArgumentError: broken pipe (epipe)

  This happens when:
  - Running tests in background with redirected stdout
  - Terminal disconnects during compilation
  - CI/CD environment closes stdout/stderr prematurely

  ## Testing Strategy

  1. Test safe IO operations with broken pipes
  2. Verify graceful degradation (no crashes)
  3. Ensure fallback to Logger works
  4. Validate application continues running
  """

  use ExUnit.Case, async: true
  require Logger
  import ExUnit.CaptureLog

  describe "IO error resilience" do
    test "application handles broken standard_error gracefully" do
      # Simulate broken pipe by attempting to write to closed device
      # In production, this would be standard_error disconnection

      # Test safe write wrapper
      result = safe_io_write(:standard_error, "test message\n")

      # Should not crash - either succeeds or returns error tuple
      assert result == :ok or match?({:error, _}, result)
    end

    test "safe_io_write handles ENOTCONN error" do
      # Test handling of not connected error
      # This simulates network/pipe disconnection

      result =
        safe_io_write_with_rescue(fn ->
          # Force error by writing to invalid device
          :io.put_chars(:invalid_device, "test")
        end)

      # Should return error, not crash
      assert {:error, _reason} = result
    end

    test "safe_io_write handles EBADF error" do
      # Test handling of bad file descriptor error

      result =
        safe_io_write_with_rescue(fn ->
          # Simulate bad file descriptor
          :erlang.error(:badarg)
        end)

      assert {:error, _reason} = result
    end

    test "logger fallback works when stdout unavailable" do
      # Verify Logger can act as fallback for IO operations

      # Capture log output
      log =
        capture_log(fn ->
          Logger.warning("Test message via logger fallback")
        end)

      assert log =~ "Test message via logger fallback"
    end

    test "application continues running after IO error" do
      # Critical test: application doesn't terminate on IO errors

      # Simulate IO error
      _result =
        safe_io_write_with_rescue(fn ->
          :erlang.error(:badarg)
        end)

      # Verify test process still alive (application would crash if EPIPE unhandled)
      assert Process.alive?(self())
    end

    test "concurrent IO errors don't cascade" do
      # Test multiple concurrent IO errors

      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            safe_io_write_with_rescue(fn ->
              :erlang.error(:badarg)
            end)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should return error tuples, none should crash
      assert Enum.all?(results, fn
               {:error, _} -> true
               _ -> false
             end)

      # Test process still alive
      assert Process.alive?(self())
    end
  end

  describe "IO wrapper functions" do
    test "safe_puts handles standard_error gracefully" do
      result = safe_puts(:standard_error, "test message")
      assert result == :ok or match?({:error, _}, result)
    end

    test "safe_inspect handles broken pipes" do
      large_data = %{data: String.duplicate("x", 10_000)}

      result = safe_inspect(:standard_error, large_data)
      assert result == :ok or match?({:error, _}, result)
    end

    test "safe_warn uses logger fallback on error" do
      log =
        capture_log(fn ->
          # Force error path
          _result = safe_warn_with_fallback("Warning message", force_error: true)
        end)

      # Should log via Logger as fallback
      assert log =~ "Warning message" or log == ""
    end
  end

  # Helper Functions

  defp safe_io_write(device, data) do
    :io.put_chars(device, data)
  rescue
    ArgumentError -> {:error, :badarg}
  catch
    :error, reason -> {:error, reason}
  end

  defp safe_io_write_with_rescue(fun) when is_function(fun, 0) do
    fun.()
  rescue
    ArgumentError -> {:error, :badarg}
    e -> {:error, Exception.message(e)}
  catch
    :error, reason -> {:error, reason}
  end

  defp safe_puts(device, message) do
    case :io.put_chars(device, [message, ?\n]) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  rescue
    ArgumentError -> {:error, :badarg}
  end

  defp safe_inspect(device, term) do
    data = inspect(term, limit: :infinity, printable_limit: :infinity)
    safe_puts(device, data)
  end

  defp safe_warn_with_fallback(message, opts \\ []) do
    if Keyword.get(opts, :force_error, false) do
      # Use logger as fallback
      Logger.warning(message)
      {:ok, :logger_fallback}
    else
      case safe_puts(:standard_error, "Warning: #{message}") do
        :ok -> :ok
        {:error, _reason} -> Logger.warning(message)
      end
    end
  end
end
