defmodule PrismaticWeb.CzechRegistriesLiveFormatErrorTest do
  @moduledoc """
  The message `CzechRegistriesLive.format_error/1` shows for an ARES search
  that did not answer (GitLab #2143).

  `Prismatic.Registries.AresClient` answers a non-200 status as
  `{:api_error, status, body}`, but `format_error/1` matched only
  `{:api_error, status}` and its doctest pinned that two-element shape. A real
  ARES 503 therefore rendered "An unexpected error occurred" without the
  status, and `{:unexpected_response, body}` and `{:unexpected_error, reason}`
  fell through to the same catch-all.
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechRegistriesLive

  doctest CzechRegistriesLive, only: [format_error: 1]

  @catch_all CzechRegistriesLive.format_error(:something_unexpected)
  @no_results CzechRegistriesLive.format_error(:not_found)

  describe "format_error/1 for AresClient's error shapes" do
    test "an ARES HTTP error names its status and never shows the body" do
      message = CzechRegistriesLive.format_error({:api_error, 503, "<html>"})

      assert message =~ "503"
      refute message =~ "<html>"
      refute message == @catch_all
    end

    test "JusticeClient's two-element HTTP error still names its status" do
      message = CzechRegistriesLive.format_error({:api_error, 404})

      assert message =~ "404"
      refute message == @catch_all
    end

    test "an unreadable ARES answer says the registry was not checked" do
      message = CzechRegistriesLive.format_error({:unexpected_response, "<html>"})

      assert message =~ "not checked"
      refute message =~ "<html>"
      refute message == @no_results
      refute message == @catch_all
    end

    test "an unexpected ARES failure says the registry was not checked" do
      message = CzechRegistriesLive.format_error({:unexpected_error, :closed})

      assert message =~ "not checked"
      refute message == @no_results
      refute message == @catch_all
    end
  end
end
