defmodule PrismaticOsintSources.Adapters.Global.LinkedInAuthenticatedTest do
  use ExUnit.Case, async: true

  alias PrismaticBrowser.Types.Target
  alias PrismaticOsintSources.Adapters.Global.LinkedInAuthenticated

  # Browser adapter double for fetch/2 (#2086 item 9). fetch/2 runs in the
  # calling process, so the double reports each call to the test process and
  # reads its scripted answers from the process dictionary.
  defmodule FakeBrowser do
    @moduledoc false

    def new_session(opts) do
      send(self(), {:browser, :new_session, opts})
      {:ok, "fake-session"}
    end

    def goto(session, url) do
      send(self(), {:browser, :goto, session, url})
      {:ok, %{url: url}}
    end

    def wait_for(session, target, timeout_ms) do
      send(self(), {:browser, :wait_for, session, target, timeout_ms})
      Process.get(:fake_wait_for, {:ok, %{}})
    end

    def dom(session) do
      send(self(), {:browser, :dom, session})
      {:ok, Process.get(:fake_dom, "<html><body><main><h1>Jane Doe</h1></main></body></html>")}
    end

    def close_session(session) do
      send(self(), {:browser, :close_session, session})
      :ok
    end
  end

  defp with_storage_state(fun) do
    tmp = Path.join(System.tmp_dir!(), "li-state-#{System.unique_integer([:positive])}.json")
    File.write!(tmp, ~s|{"cookies":[],"origins":[]}|)

    try do
      fun.(tmp)
    after
      File.rm(tmp)
    end
  end

  defp fake_state(storage_path, extra \\ []) do
    opts =
      [
        storage_state_path: storage_path,
        browser: FakeBrowser,
        rate_limit_key: "linkedin_authenticated_test_#{System.unique_integer([:positive])}"
      ] ++ extra

    {:ok, state} = LinkedInAuthenticated.init(opts)
    state
  end

  # Every {:browser, ...} message received so far, in call order.
  defp browser_calls(acc \\ []) do
    receive do
      message when is_tuple(message) and elem(message, 0) == :browser ->
        browser_calls([message | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  describe "tool registration" do
    test "exposes correct slug, category, and api_style" do
      config = LinkedInAuthenticated.get_tool_config()

      assert config.slug == "global-linkedin-authenticated"
      assert config.category == :global
      assert config.api_style == :provider
      assert config.requires_auth == true
      assert config.auth_env_var == "LINKEDIN_STORAGE_STATE_PATH"
    end

    test "declares profile_url input field as required url" do
      config = LinkedInAuthenticated.get_tool_config()
      [field] = config.input_fields

      assert field.name == :profile_url
      assert field.type == :url
      assert field.required == true
    end

    test "advertises authenticated + playwright tags" do
      tags = LinkedInAuthenticated.get_tool_config().tags
      assert "authenticated" in tags
      assert "playwright" in tags
      assert "linkedin" in tags
    end
  end

  describe "name/0" do
    test "returns canonical provider atom" do
      assert LinkedInAuthenticated.name() == :linkedin_authenticated
    end
  end

  describe "normalize_subject/1" do
    test "accepts canonical https URL" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject("https://www.linkedin.com/in/korczis/")
    end

    test "accepts country-prefixed host (cz.linkedin.com)" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject("https://cz.linkedin.com/in/korczis/")
    end

    test "strips trailing query parameters" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject(
                 "https://www.linkedin.com/in/korczis/?trk=public_profile_browsemap"
               )
    end

    test "expands bare slug into full URL" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject("korczis")
    end

    test "accepts profile_url map (atom and string keys)" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject(%{
                 profile_url: "https://www.linkedin.com/in/korczis/"
               })

      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject(%{
                 "profile_url" => "https://www.linkedin.com/in/korczis/"
               })
    end

    test "accepts slug map" do
      assert {:ok, "https://www.linkedin.com/in/jane-doe/"} =
               LinkedInAuthenticated.normalize_subject(%{slug: "jane-doe"})
    end

    test "rejects non-LinkedIn URLs" do
      assert {:error, {:invalid_subject, _}} =
               LinkedInAuthenticated.normalize_subject("https://twitter.com/jack")
    end

    test "rejects whitespace-only string" do
      assert {:error, {:invalid_subject, _}} = LinkedInAuthenticated.normalize_subject("  ")
    end

    test "rejects unsupported subject types" do
      assert {:error, {:invalid_subject, _}} = LinkedInAuthenticated.normalize_subject(:atom)
      assert {:error, {:invalid_subject, _}} = LinkedInAuthenticated.normalize_subject(123)
    end
  end

  describe "fetch/2 page readiness (#2086 item 9)" do
    test "waits for the profile-ready element instead of sleeping, then reads the DOM" do
      with_storage_state(fn path ->
        state = fake_state(path, page_settle_ms: 7_000)

        assert {:ok, %{profile_url: "https://www.linkedin.com/in/jane-doe/"}} =
                 LinkedInAuthenticated.fetch("jane-doe", state)

        calls = browser_calls()

        assert Enum.map(calls, &elem(&1, 1)) ==
                 [:new_session, :goto, :wait_for, :dom, :close_session]

        assert {:browser, :wait_for, "fake-session",
                %Target{strategy: :css, value: "main h1 >> nth=0"}, 7_000} in calls
      end)
    end

    test "a zero or invalid page_settle_ms uses the default deadline, never 0 (no timeout)" do
      with_storage_state(fn path ->
        for settle <- [0, -5, nil, "15000"] do
          state = fake_state(path, page_settle_ms: settle)

          assert {:ok, _} = LinkedInAuthenticated.fetch("jane-doe", state)

          assert {:browser, :wait_for, "fake-session",
                  %Target{strategy: :css, value: "main h1 >> nth=0"}, 15_000} in browser_calls()
        end
      end)
    end

    test "a profile that never becomes ready is an error, not a half-rendered capture" do
      with_storage_state(fn path ->
        Process.put(:fake_wait_for, {:error, :timeout})
        state = fake_state(path)

        assert {:error, {:page_not_ready, :timeout}} =
                 LinkedInAuthenticated.fetch("jane-doe", state)

        assert_received {:browser, :close_session, "fake-session"}
      end)
    end

    test "a login wall is still reported as an expired session when readiness fails" do
      with_storage_state(fn path ->
        Process.put(:fake_wait_for, {:error, :timeout})

        Process.put(
          :fake_dom,
          ~s|<html><body><form id="login-form"><input name="session_key"></form></body></html>|
        )

        state = fake_state(path)

        assert {:error, :session_expired} = LinkedInAuthenticated.fetch("jane-doe", state)
      end)
    end

    test "honours a custom ready selector" do
      with_storage_state(fn path ->
        state = fake_state(path, ready_selector: "h1.text-heading-xlarge")

        assert {:ok, _} = LinkedInAuthenticated.fetch("jane-doe", state)

        assert_received {:browser, :wait_for, _session,
                         %Target{strategy: :css, value: "h1.text-heading-xlarge"}, _timeout}
      end)
    end
  end

  describe "init/1" do
    test "fails with :missing_storage_state when path does not exist" do
      missing =
        Path.join(System.tmp_dir!(), "definitely-not-here-#{:rand.uniform(1_000_000)}.json")

      refute File.exists?(missing)

      assert {:error, {:missing_storage_state, ^missing}} =
               LinkedInAuthenticated.init(storage_state_path: missing)
    end

    test "succeeds when storage state file exists" do
      tmp = Path.join(System.tmp_dir!(), "li-state-#{:rand.uniform(1_000_000)}.json")
      File.write!(tmp, ~s|{"cookies":[],"origins":[]}|)

      try do
        assert {:ok, state} = LinkedInAuthenticated.init(storage_state_path: tmp)
        assert state.storage_state_path == tmp
        assert state.headless == true
        assert is_integer(state.page_settle_ms)
        assert state.rate_limit_key == "linkedin_authenticated"
        assert state.ready_selector == "main h1 >> nth=0"
        assert state.browser == PrismaticBrowser.Adapters.Playwright
      after
        File.rm(tmp)
      end
    end

    test "honors :headless override" do
      tmp = Path.join(System.tmp_dir!(), "li-state-#{:rand.uniform(1_000_000)}.json")
      File.write!(tmp, "{}")

      try do
        assert {:ok, state} =
                 LinkedInAuthenticated.init(storage_state_path: tmp, headless: false)

        assert state.headless == false
      after
        File.rm(tmp)
      end
    end
  end
end
