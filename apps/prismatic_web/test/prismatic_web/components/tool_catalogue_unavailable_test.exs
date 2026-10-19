defmodule PrismaticWeb.Components.ToolCatalogueUnavailableTest do
  @moduledoc """
  Tests for the "OSINT tool catalogue unavailable" notice (GitLab #2114).

  The LiveView tests in `PrismaticWeb.DormantToolRegistryLiveTest` refute
  `[data-tool-catalogue=unavailable]` when the registry answers; these tests are the
  positive control that the notice carries that attribute, so those refutes can fail.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.ToolCatalogueUnavailable

  defp notice(reason, extra \\ %{}) do
    assigns = Map.merge(%{id: "catalogue-notice", reason: reason}, extra)

    render_component(&ToolCatalogueUnavailable.notice/1, assigns)
    |> Floki.parse_fragment!()
  end

  test "renders a status block the LiveView tests can select" do
    html = notice(:tool_registry_not_running)

    assert [_notice] = Floki.find(html, "#catalogue-notice[data-tool-catalogue=unavailable]")
    assert Floki.attribute(html, "#catalogue-notice", "role") == ["status"]
  end

  test "names the catalogue as unavailable, never as empty" do
    text = :tool_registry_not_running |> notice() |> Floki.text()

    assert text =~ "OSINT tool catalogue unavailable"
    assert text =~ "this is not an empty catalogue"
  end

  test "explains each reason with Guard.describe/1" do
    timeout = {:timeout, {GenServer, :call, [PrismaticOsintCore.ToolRegistry, :x, 15_000]}}

    cases = [
      {:tool_registry_not_running, "is not running"},
      {{:tool_registry_exited, :registry_stopped}, "stopped while answering"},
      {{:tool_registry_exited, timeout}, "did not answer in time"},
      {{:unexpected_reply, [:bare, :list]}, "could not be read"}
    ]

    for {reason, sentence} <- cases do
      assert reason |> notice() |> Floki.text() =~ sentence, inspect(reason)
    end
  end

  test "appends the caller's class" do
    html = notice(:tool_registry_not_running, %{class: "mb-6"})

    assert [class] = Floki.attribute(html, "#catalogue-notice", "class")
    assert class =~ "mb-6"
    assert class =~ "border-yellow-700/60"
  end
end
