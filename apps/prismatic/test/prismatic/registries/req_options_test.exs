defmodule Prismatic.Registries.ReqOptionsTest do
  @moduledoc "The registry clients' Req option seam: env overrides win, absence is a no-op."

  use ExUnit.Case, async: false

  alias Prismatic.Registries.ReqOptions

  @env_key :registries_req_options

  setup do
    previous = Application.get_env(:prismatic, @env_key)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:prismatic, @env_key, previous),
        else: Application.delete_env(:prismatic, @env_key)
    end)

    :ok
  end

  test "without configuration the client options are returned unchanged" do
    Application.delete_env(:prismatic, @env_key)
    options = [url: "https://ares.gov.cz/x", retry: :transient, max_retries: 3]
    assert ReqOptions.merge(options) == options
  end

  test "configured keys override the client's own keys and new keys are appended" do
    Application.put_env(:prismatic, @env_key,
      plug: {Req.Test, Prismatic.Registries},
      retry: false
    )

    merged = ReqOptions.merge(url: "https://ares.gov.cz/x", retry: :transient)

    assert merged[:url] == "https://ares.gov.cz/x"
    assert merged[:retry] == false
    assert merged[:plug] == {Req.Test, Prismatic.Registries}
    assert Keyword.keys(merged) |> Enum.sort() == [:plug, :retry, :url]
  end
end
