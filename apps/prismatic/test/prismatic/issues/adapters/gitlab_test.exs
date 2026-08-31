defmodule Prismatic.Issues.Adapters.GitLabTest do
  @moduledoc """
  Tests for the GitLab Issues adapter.

  Every request goes through `Req.Test` (`plug: {Req.Test, Prismatic.Issues.Adapters.GitLab}`),
  injected via `opts[:req_options]` or `config[:req_options]`. No test opens a socket.

  Covers:
  - Configuration handling (`api_base`, `req_options`, missing credentials)
  - Behaviour callbacks (sync, create, update, close, add_comment, fetch, list_remote)
  - Raw REST surface used by milestone planning (milestones, raw issues, issue links)
  - Pagination, error tuples, ANSI sanitisation
  """

  use ExUnit.Case, async: true

  alias Prismatic.Issues.Adapters.GitLab

  @api_base "https://gitlab.example.test/api/v4"
  @project_prefix "/api/v4/projects/test%2Fproject"
  @token "test-token-xxx"
  @req_options [plug: {Req.Test, GitLab}, retry: false]

  # ---------------------------------------------------------------------------
  # Configuration
  # ---------------------------------------------------------------------------

  describe "configuration" do
    test "missing project_id short-circuits to {:error, :missing_project_id} without a request" do
      issue = build_test_issue()

      # No stub is registered: any request through the injected plug would raise.
      assert {:error, :missing_project_id} =
               GitLab.create(issue,
                 config: %{project_id: nil, token: nil},
                 req_options: @req_options
               )
    end

    test "missing token short-circuits to {:error, :missing_token} without a request" do
      issue = build_test_issue()

      assert {:error, :missing_token} =
               GitLab.create(issue,
                 config: %{project_id: "test/project", token: nil},
                 req_options: @req_options
               )
    end

    test "req_options given inside config are honoured" do
      Req.Test.stub(GitLab, fn conn ->
        Req.Test.json(conn, issue_fixture(iid: 5))
      end)

      config = Map.put(test_config(), :req_options, @req_options)

      assert {:ok, %{iid: 5}} = GitLab.get_issue_raw(5, config: config)
    end

    test "label_mapping configuration is applied to the created issue" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:labels, conn.body_params["labels"]})
        conn |> Plug.Conn.put_status(201) |> Req.Test.json(issue_fixture(iid: 42))
      end)

      issue = build_test_issue(labels: [:architecture, :bug])

      assert {:ok, _} = GitLab.create(issue, opts())
      assert_received {:labels, labels}
      assert labels == "priority::medium,status::todo,type::architecture,type::bug"
    end
  end

  describe "auth_scheme" do
    test "defaults to PRIVATE-TOKEN and switches to Authorization: Bearer for OAuth tokens" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(
          test_pid,
          {:headers, Plug.Conn.get_req_header(conn, "private-token"),
           Plug.Conn.get_req_header(conn, "authorization")}
        )

        Req.Test.json(conn, issue_fixture(iid: 5))
      end)

      assert {:ok, %{iid: 5}} = GitLab.get_issue_raw(5, opts())
      assert_received {:headers, ["test-token-xxx"], []}

      assert {:ok, %{iid: 5}} = GitLab.get_issue_raw(5, opts(auth_scheme: :bearer))
      assert_received {:headers, [], ["Bearer test-token-xxx"]}
    end
  end

  describe "api_base regression" do
    test "api_base from config is honoured by every HTTP helper (GET, POST, PUT)" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(
          test_pid,
          {:request, conn.method, conn.scheme, conn.host, conn.port, conn.request_path}
        )

        case conn.method do
          "GET" -> Req.Test.json(conn, issue_fixture(iid: 17))
          "POST" -> conn |> Plug.Conn.put_status(201) |> Req.Test.json(milestone_fixture())
          "PUT" -> Req.Test.json(conn, milestone_fixture())
        end
      end)

      custom = opts(api_base: "https://self-hosted.example:8443/custom/v4/")
      get_path = "/custom/v4/projects/test%2Fproject/issues/17"
      post_path = "/custom/v4/projects/test%2Fproject/milestones"
      put_path = "/custom/v4/projects/test%2Fproject/milestones/42"

      assert {:ok, %{iid: 17}} = GitLab.get_issue_raw(17, custom)
      assert {:ok, %{id: 42}} = GitLab.create_milestone(%{title: "Sprint 12"}, custom)
      assert {:ok, %{id: 42}} = GitLab.update_milestone(42, %{state_event: "close"}, custom)

      assert_received {:request, "GET", :https, "self-hosted.example", 8443, ^get_path}
      assert_received {:request, "POST", :https, "self-hosted.example", 8443, ^post_path}
      assert_received {:request, "PUT", :https, "self-hosted.example", 8443, ^put_path}
    end
  end

  describe "req_options regression" do
    test "req_options route every call through the injected plug, so no socket is opened" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:stubbed, conn.method})
        Req.Test.json(conn, [])
      end)

      # Nothing listens on this port: without the injected plug the call would fail with a
      # transport error instead of reaching the stub.
      unreachable = opts(api_base: "http://127.0.0.1:9/api/v4")

      assert {:ok, []} = GitLab.list_issue_links(17, unreachable)
      assert_received {:stubbed, "GET"}
    end
  end

  # ---------------------------------------------------------------------------
  # Behaviour callbacks
  # ---------------------------------------------------------------------------

  describe "sync/2" do
    test "sync with empty list returns zero counts" do
      assert {:ok, results} = GitLab.sync([], opts())
      assert results == %{created: 0, updated: 0, closed: 0, errors: []}
    end

    test "sync creates new issues and updates existing ones" do
      Req.Test.stub(GitLab, fn conn ->
        case conn.method do
          "POST" -> conn |> Plug.Conn.put_status(201) |> Req.Test.json(issue_fixture(iid: 42))
          "PUT" -> Req.Test.json(conn, issue_fixture(iid: 1))
        end
      end)

      issues = [
        build_test_issue(id: "issue-1", external_id: nil),
        build_test_issue(id: "issue-2", external_id: "1", external_system: :gitlab),
        build_test_issue(id: "issue-3", external_id: nil)
      ]

      assert {:ok, %{created: 2, updated: 1, closed: 0, errors: []}} = GitLab.sync(issues, opts())
    end

    test "sync collects API failures per issue" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(422) |> Req.Test.json(%{"message" => "Unprocessable"})
      end)

      issue = build_test_issue(id: "issue-1")

      assert {:ok, %{created: 0, errors: [error]}} = GitLab.sync([issue], opts())
      assert error.issue_id == "issue-1"
      assert error.operation == :create
      assert error.error == {:api_error, 422, %{"message" => "Unprocessable"}}
    end
  end

  describe "create/2" do
    test "posts the built issue body and returns the external reference" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        send(test_pid, {:token_header, Plug.Conn.get_req_header(conn, "private-token")})
        conn |> Plug.Conn.put_status(201) |> Req.Test.json(issue_fixture(iid: 42))
      end)

      issue =
        build_test_issue(
          hierarchical_id: "L1.2.3",
          title: "Test Feature",
          description: "Feature description",
          priority: :p1,
          status: :in_progress,
          labels: [:architecture, :implementation],
          estimated_minutes: 30
        )

      assert {:ok,
              %{
                external_id: "42",
                external_url: "https://gitlab.example.test/test/project/-/issues/42",
                external_system: :gitlab
              }} = GitLab.create(issue, opts())

      assert_received {:request, "POST", @project_prefix <> "/issues", body}
      assert body["title"] == "[L1.2.3] Test Feature"
      assert body["description"] =~ "Feature description"
      assert body["description"] =~ "**Hierarchical ID:** L1.2.3"

      assert body["labels"] ==
               "priority::high,status::in_progress,type::architecture,type::implementation"

      assert body["time_estimate"] == 1800
      assert_received {:token_header, [@token]}
    end

    test "returns api_error when GitLab rejects the request" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(401) |> Req.Test.json(%{"message" => "401 Unauthorized"})
      end)

      assert {:error, {:api_error, 401, %{"message" => "401 Unauthorized"}}} =
               GitLab.create(build_test_issue(), opts())
    end
  end

  describe "update/2" do
    test "update requires external_id" do
      issue = build_test_issue(external_id: nil)

      assert {:error, :no_external_id} = GitLab.update(issue, opts())
    end

    test "update puts labels and the state event derived from status" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        Req.Test.json(conn, issue_fixture(iid: 1))
      end)

      issue = build_test_issue(external_id: "1", external_system: :gitlab, status: :done)

      assert {:ok, %{"iid" => 1}} = GitLab.update(issue, opts())
      assert_received {:request, "PUT", @project_prefix <> "/issues/1", body}
      assert body["state_event"] == "close"
      assert body["labels"] =~ "status::done"
    end

    test "in-progress status maps to the reopen event" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:state_event, conn.body_params["state_event"]})
        Req.Test.json(conn, issue_fixture(iid: 1))
      end)

      issue = build_test_issue(external_id: "1", external_system: :gitlab, status: :in_progress)

      assert {:ok, _} = GitLab.update(issue, opts())
      assert_received {:state_event, "reopen"}
    end
  end

  describe "close/2" do
    test "close requires external_id" do
      issue = build_test_issue(external_id: nil)

      assert {:error, :no_external_id} = GitLab.close(issue, opts())
    end

    test "close puts state_event=close and returns {:ok, :closed}" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        Req.Test.json(conn, issue_fixture(iid: 1, state: "closed"))
      end)

      issue = build_test_issue(external_id: "1", external_system: :gitlab)

      assert {:ok, :closed} = GitLab.close(issue, opts())

      assert_received {:request, "PUT", @project_prefix <> "/issues/1",
                       %{"state_event" => "close"}}
    end
  end

  describe "add_comment/3" do
    test "add_comment requires external_id" do
      issue = build_test_issue(external_id: nil)

      assert {:error, :no_external_id} = GitLab.add_comment(issue, "Test comment", opts())
    end

    test "add_comment posts the note body" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})

        conn
        |> Plug.Conn.put_status(201)
        |> Req.Test.json(%{"id" => 99_999, "body" => "This is a test comment"})
      end)

      issue = build_test_issue(external_id: "1", external_system: :gitlab)

      assert {:ok, %{"id" => 99_999}} =
               GitLab.add_comment(issue, "This is a test comment", opts())

      assert_received {:request, "POST", @project_prefix <> "/issues/1/notes",
                       %{"body" => "This is a test comment"}}
    end
  end

  describe "fetch/2" do
    test "fetch returns the parsed issue structure with the hierarchical prefix stripped" do
      Req.Test.stub(GitLab, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == @project_prefix <> "/issues/1"

        Req.Test.json(
          conn,
          issue_fixture(
            iid: 1,
            title: "[L1.2.3] Test Issue",
            labels: ["type::bug", "priority::high"]
          )
        )
      end)

      assert {:ok, issue} = GitLab.fetch("1", opts())
      assert issue.external_id == "1"
      assert issue.iid == 1
      assert issue.id == 12_345
      assert issue.title == "Test Issue"
      assert issue.status == :todo
      assert issue.state == "opened"
      assert issue.milestone == "Sprint 12"
      assert issue.metadata.milestone_id == 42
    end

    test "fetch handles not found" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(404) |> Req.Test.json(%{"message" => "404 Not found"})
      end)

      assert {:error, :not_found} = GitLab.fetch("999", opts())
    end
  end

  describe "list_remote/1" do
    test "list_remote forwards filters and returns parsed issues" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:query, conn.request_path, conn.query_params})
        Req.Test.json(conn, [issue_fixture(iid: 1), issue_fixture(iid: 2, state: "closed")])
      end)

      assert {:ok, [first, second]} =
               GitLab.list_remote(opts(state: "opened", per_page: 50, labels: "type::bug"))

      assert first.status == :todo
      assert second.status == :done

      assert_received {:query, @project_prefix <> "/issues", query}
      assert query == %{"state" => "opened", "per_page" => "50", "labels" => "type::bug"}
    end
  end

  # ---------------------------------------------------------------------------
  # Raw surface: milestones
  # ---------------------------------------------------------------------------

  describe "find_milestone_by_title/2" do
    test "filters by title with state=all and returns only the exact match" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.query_params})

        Req.Test.json(conn, [
          milestone_fixture(id: 41, title: "Sprint 12 (old)"),
          milestone_fixture(id: 42, title: "Sprint 12")
        ])
      end)

      assert {:ok, milestone} = GitLab.find_milestone_by_title("Sprint 12", opts())
      assert milestone.id == 42
      assert milestone.title == "Sprint 12"
      assert milestone.due_date == ~D[2026-09-30]
      assert milestone.state == "active"

      assert_received {:request, "GET", @project_prefix <> "/milestones", query}
      assert query == %{"title" => "Sprint 12", "state" => "all", "per_page" => "100"}
    end

    test "returns {:ok, nil} when no milestone matches exactly" do
      Req.Test.stub(GitLab, fn conn ->
        Req.Test.json(conn, [milestone_fixture(id: 43, title: "Sprint 120")])
      end)

      assert {:ok, nil} = GitLab.find_milestone_by_title("Sprint 12", opts())
    end

    test "returns api_error on failure" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(403) |> Req.Test.json(%{"message" => "403 Forbidden"})
      end)

      assert {:error, {:api_error, 403, %{"message" => "403 Forbidden"}}} =
               GitLab.find_milestone_by_title("Sprint 12", opts())
    end
  end

  describe "create_milestone/2" do
    test "posts only non-nil attributes with ISO 8601 dates" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        conn |> Plug.Conn.put_status(201) |> Req.Test.json(milestone_fixture())
      end)

      attrs = %{title: "Sprint 12", description: nil, due_date: ~D[2026-09-30], start_date: nil}

      assert {:ok, %{id: 42, iid: 3, title: "Sprint 12"}} = GitLab.create_milestone(attrs, opts())

      assert_received {:request, "POST", @project_prefix <> "/milestones", body}
      assert body == %{"title" => "Sprint 12", "due_date" => "2026-09-30"}
    end

    test "returns api_error when creation fails" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(400) |> Req.Test.json(%{"message" => "title is missing"})
      end)

      assert {:error, {:api_error, 400, _}} = GitLab.create_milestone(%{}, opts())
    end
  end

  describe "update_milestone/3" do
    test "puts the changed attributes to the milestone id path" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        Req.Test.json(conn, milestone_fixture(state: "closed"))
      end)

      attrs = %{title: "Sprint 12", state_event: "close", description: nil}

      assert {:ok, %{id: 42, state: "closed"}} = GitLab.update_milestone(42, attrs, opts())

      assert_received {:request, "PUT", @project_prefix <> "/milestones/42", body}
      assert body == %{"title" => "Sprint 12", "state_event" => "close"}
    end
  end

  # ---------------------------------------------------------------------------
  # Raw surface: issues
  # ---------------------------------------------------------------------------

  describe "create_issue_raw/2" do
    test "joins labels, includes milestone and assignees, returns the raw issue shape" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})

        conn
        |> Plug.Conn.put_status(201)
        |> Req.Test.json(issue_fixture(iid: 17, labels: ["type::feature", "spec::abc"]))
      end)

      attrs = %{
        title: "Wire it",
        description: "Body",
        labels: ["type::feature", "spec::abc"],
        milestone_id: 42,
        assignee_ids: [7],
        due_date: ~D[2026-09-30]
      }

      assert {:ok, issue} = GitLab.create_issue_raw(attrs, opts())
      assert issue.id == 12_345
      assert issue.iid == 17
      assert issue.web_url == "https://gitlab.example.test/test/project/-/issues/17"
      assert issue.description == "Test description"
      assert issue.labels == ["type::feature", "spec::abc"]
      assert issue.state == "opened"
      assert issue.milestone == %{id: 42, iid: 3, title: "Sprint 12"}
      assert issue.updated_at == "2026-08-30T10:00:00Z"
      # Shape shared with fetch/2 stays intact.
      assert issue.external_id == "17"
      assert issue.status == :todo

      assert_received {:request, "POST", @project_prefix <> "/issues", body}

      assert body == %{
               "title" => "Wire it",
               "description" => "Body",
               "labels" => "type::feature,spec::abc",
               "milestone_id" => 42,
               "assignee_ids" => [7],
               "due_date" => "2026-09-30"
             }
    end

    test "strips ANSI escape codes from the request body" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:title, conn.body_params["title"]})
        conn |> Plug.Conn.put_status(201) |> Req.Test.json(issue_fixture(iid: 17))
      end)

      assert {:ok, _} = GitLab.create_issue_raw(%{title: "\e[31mRed\e[0m alert"}, opts())
      assert_received {:title, "Red alert"}
    end

    test "returns api_error when GitLab rejects the issue" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(422) |> Req.Test.json(%{"message" => "Unprocessable"})
      end)

      assert {:error, {:api_error, 422, %{"message" => "Unprocessable"}}} =
               GitLab.create_issue_raw(%{title: "x"}, opts())
    end
  end

  describe "update_issue_raw/3" do
    test "sends label deltas as csv together with state_event and milestone_id" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        Req.Test.json(conn, issue_fixture(iid: 17, state: "closed"))
      end)

      attrs = %{
        add_labels: ["a", "b"],
        remove_labels: ["c"],
        state_event: "close",
        milestone_id: 42,
        title: nil
      }

      assert {:ok, %{iid: 17, state: "closed"}} = GitLab.update_issue_raw(17, attrs, opts())

      assert_received {:request, "PUT", @project_prefix <> "/issues/17", body}

      assert body == %{
               "add_labels" => "a,b",
               "remove_labels" => "c",
               "state_event" => "close",
               "milestone_id" => 42
             }
    end

    test "accepts a csv string for labels" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:labels, conn.body_params["labels"]})
        Req.Test.json(conn, issue_fixture(iid: 17))
      end)

      assert {:ok, _} = GitLab.update_issue_raw(17, %{labels: "x,y"}, opts())
      assert_received {:labels, "x,y"}
    end
  end

  describe "get_issue_raw/2" do
    test "returns the raw issue shape" do
      Req.Test.stub(GitLab, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == @project_prefix <> "/issues/17"
        Req.Test.json(conn, issue_fixture(iid: 17))
      end)

      assert {:ok, %{iid: 17, milestone: %{id: 42}, labels: ["type::bug", "priority::high"]}} =
               GitLab.get_issue_raw(17, opts())
    end

    test "404 -> {:error, :not_found}" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(404) |> Req.Test.json(%{"message" => "404 Not found"})
      end)

      assert {:error, :not_found} = GitLab.get_issue_raw(999, opts())
    end
  end

  describe "list_issues_raw/2" do
    test "builds the query with defaults and follows x-next-page for two pages then stops" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        page = conn.query_params["page"]
        send(test_pid, {:page, page, conn.request_path, conn.query_params})

        case page do
          "1" ->
            conn
            |> Plug.Conn.put_resp_header("x-next-page", "2")
            |> Plug.Conn.put_resp_header("x-total-pages", "2")
            |> Req.Test.json([issue_fixture(iid: 1)])

          "2" ->
            conn
            |> Plug.Conn.put_resp_header("x-next-page", "")
            |> Plug.Conn.put_resp_header("x-total-pages", "2")
            |> Req.Test.json([issue_fixture(iid: 2)])
        end
      end)

      params = %{
        milestone: "Sprint 12",
        search: "spec:abc",
        in: "description",
        labels: ["a", "b"]
      }

      assert {:ok, [%{iid: 1}, %{iid: 2}]} = GitLab.list_issues_raw(params, opts())

      assert_received {:page, "1", @project_prefix <> "/issues", query}

      assert query == %{
               "page" => "1",
               "state" => "all",
               "per_page" => "100",
               "milestone" => "Sprint 12",
               "search" => "spec:abc",
               "in" => "description",
               "labels" => "a,b"
             }

      assert_received {:page, "2", _, _}
      refute_received {:page, "3", _, _}
    end

    test "fails closed after opts[:max_pages] when more pages are announced" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        page = String.to_integer(conn.query_params["page"])
        send(test_pid, {:page, page})

        conn
        |> Plug.Conn.put_resp_header("x-next-page", Integer.to_string(page + 1))
        |> Req.Test.json([issue_fixture(iid: page)])
      end)

      assert {:error, {:pagination_truncated, 3}} =
               GitLab.list_issues_raw(%{}, opts(max_pages: 2))

      assert_received {:page, 1}
      assert_received {:page, 2}
      refute_received {:page, 3}
    end

    test "falls back to x-total-pages when x-next-page is absent" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        page = conn.query_params["page"]
        send(test_pid, {:page, page})

        conn
        |> Plug.Conn.put_resp_header("x-total-pages", "2")
        |> Req.Test.json([issue_fixture(iid: String.to_integer(page))])
      end)

      assert {:ok, [%{iid: 1}, %{iid: 2}]} = GitLab.list_issues_raw(%{}, opts())
      refute_received {:page, "3"}
    end

    test "starts from params.page and honours state/per_page overrides" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:query, conn.query_params})
        Req.Test.json(conn, [])
      end)

      assert {:ok, []} = GitLab.list_issues_raw(%{page: 3, state: "opened", per_page: 20}, opts())
      assert_received {:query, %{"page" => "3", "state" => "opened", "per_page" => "20"}}
    end

    test "returns api_error on failure" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(500) |> Req.Test.json(%{"message" => "boom"})
      end)

      assert {:error, {:api_error, 500, %{"message" => "boom"}}} =
               GitLab.list_issues_raw(%{}, opts())
    end
  end

  # ---------------------------------------------------------------------------
  # Raw surface: issue links
  # ---------------------------------------------------------------------------

  describe "create_issue_link/4" do
    test "posts target_project_id and target_issue_iid with the default relates_to" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:request, conn.method, conn.request_path, conn.body_params})
        conn |> Plug.Conn.put_status(201) |> Req.Test.json(link_response_fixture(17, 18))
      end)

      assert {:ok, link} = GitLab.create_issue_link(17, 18, opts())
      assert link.link_type == "relates_to"
      assert link.source_iid == 17
      assert link.target_iid == 18
      assert link.iid == 18

      assert_received {:request, "POST", @project_prefix <> "/issues/17/links", body}

      assert body == %{
               "target_project_id" => "test/project",
               "target_issue_iid" => 18,
               "link_type" => "relates_to"
             }
    end

    test "passes an explicit link_type through unchanged" do
      test_pid = self()

      Req.Test.stub(GitLab, fn conn ->
        send(test_pid, {:link_type, conn.body_params["link_type"]})

        conn
        |> Plug.Conn.put_status(201)
        |> Req.Test.json(link_response_fixture(17, 18, "blocks"))
      end)

      assert {:ok, %{link_type: "blocks"}} = GitLab.create_issue_link(17, 18, "blocks", opts())
      assert_received {:link_type, "blocks"}
    end

    test "409 (link already exists) -> {:ok, :already_linked}" do
      Req.Test.stub(GitLab, fn conn ->
        conn
        |> Plug.Conn.put_status(409)
        |> Req.Test.json(%{"message" => "Issue(s) already assigned"})
      end)

      assert {:ok, :already_linked} = GitLab.create_issue_link(17, 18, "relates_to", opts())
    end

    test "other failures return api_error" do
      Req.Test.stub(GitLab, fn conn ->
        conn
        |> Plug.Conn.put_status(404)
        |> Req.Test.json(%{"message" => "404 Project Not Found"})
      end)

      assert {:error, {:api_error, 404, _}} =
               GitLab.create_issue_link(17, 18, "relates_to", opts())
    end
  end

  describe "list_issue_links/2" do
    test "returns linked issues with link metadata" do
      Req.Test.stub(GitLab, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == @project_prefix <> "/issues/17/links"

        Req.Test.json(conn, [
          %{
            "iid" => 18,
            "title" => "Other issue",
            "state" => "opened",
            "link_type" => "relates_to",
            "issue_link_id" => 5
          }
        ])
      end)

      assert {:ok, [link]} = GitLab.list_issue_links(17, opts())

      assert %{
               iid: 18,
               link_type: "relates_to",
               state: "opened",
               title: "Other issue",
               issue_link_id: 5
             } = link
    end

    test "returns api_error on failure" do
      Req.Test.stub(GitLab, fn conn ->
        conn |> Plug.Conn.put_status(403) |> Req.Test.json(%{"message" => "403 Forbidden"})
      end)

      assert {:error, {:api_error, 403, _}} = GitLab.list_issue_links(17, opts())
    end
  end

  # ---------------------------------------------------------------------------
  # Transport errors and CLI helpers
  # ---------------------------------------------------------------------------

  describe "error handling" do
    test "transport errors surface as {:error, %Req.TransportError{}}" do
      Req.Test.stub(GitLab, fn conn ->
        Req.Test.transport_error(conn, :econnrefused)
      end)

      assert {:error, %Req.TransportError{reason: :econnrefused}} =
               GitLab.get_issue_raw(17, opts())
    end
  end

  describe "CLI helpers" do
    test "priority_color/1 maps known priorities and falls back to white" do
      assert GitLab.priority_color(:p0) == :red
      assert GitLab.priority_color(:p3) == :green
      assert GitLab.priority_color(:unknown) == :white
    end

    test "status_color/1 maps known statuses and falls back to white" do
      assert GitLab.status_color(:blocked) == :red
      assert GitLab.status_color(:done) == :green
      assert GitLab.status_color(:other) == :white
    end

    test "label_color/1 colours by label namespace" do
      assert GitLab.label_color("priority::high") == :yellow
      assert GitLab.label_color("status::todo") == :cyan
      assert GitLab.label_color("type::bug") == :red
      assert GitLab.label_color("type::unknown") == :magenta
      assert GitLab.label_color("domain::osint") == :light_blue
      assert GitLab.label_color("plain") == :white
      assert GitLab.label_color(nil) == :white
    end

    test "strip_ansi/1 removes SGR, RGB and orphaned bracket sequences" do
      assert GitLab.strip_ansi("\e[38;2;248;248;242mHello\e[0m") == "Hello"
      assert GitLab.strip_ansi("[38;2;248;248;242mHello[0m") == "Hello"
      assert GitLab.strip_ansi("No ANSI here") == "No ANSI here"
      assert GitLab.strip_ansi(:not_a_string) == :not_a_string
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp opts(overrides \\ []) do
    {config_overrides, opts_overrides} =
      Keyword.split(overrides, [:api_base, :project_id, :token, :auth_scheme])

    [config: test_config(config_overrides), req_options: @req_options] ++ opts_overrides
  end

  defp test_config(overrides \\ []) do
    Map.merge(
      %{
        project_id: "test/project",
        token: @token,
        api_base: @api_base,
        label_mapping: %{
          architecture: "type::architecture",
          implementation: "type::implementation",
          testing: "type::testing",
          bug: "type::bug",
          osint: "domain::osint"
        }
      },
      Map.new(overrides)
    )
  end

  defp issue_fixture(attrs) do
    iid = Keyword.fetch!(attrs, :iid)

    %{
      "id" => Keyword.get(attrs, :id, 12_345),
      "iid" => iid,
      "title" => Keyword.get(attrs, :title, "Test Issue #{iid}"),
      "description" => Keyword.get(attrs, :description, "Test description"),
      "state" => Keyword.get(attrs, :state, "opened"),
      "web_url" => "https://gitlab.example.test/test/project/-/issues/#{iid}",
      "labels" => Keyword.get(attrs, :labels, ["type::bug", "priority::high"]),
      "milestone" =>
        Keyword.get(attrs, :milestone, %{"id" => 42, "iid" => 3, "title" => "Sprint 12"}),
      "due_date" => Keyword.get(attrs, :due_date, "2026-09-30"),
      "time_stats" => %{"time_estimate" => 1800, "total_time_spent" => 600},
      "created_at" => "2026-08-30T09:00:00Z",
      "updated_at" => "2026-08-30T10:00:00Z"
    }
  end

  defp milestone_fixture(attrs \\ []) do
    %{
      "id" => Keyword.get(attrs, :id, 42),
      "iid" => Keyword.get(attrs, :iid, 3),
      "title" => Keyword.get(attrs, :title, "Sprint 12"),
      "description" => Keyword.get(attrs, :description, "Twelfth sprint"),
      "state" => Keyword.get(attrs, :state, "active"),
      "due_date" => Keyword.get(attrs, :due_date, "2026-09-30"),
      "start_date" => Keyword.get(attrs, :start_date, "2026-09-01"),
      "web_url" => "https://gitlab.example.test/test/project/-/milestones/3"
    }
  end

  defp link_response_fixture(source_iid, target_iid, link_type \\ "relates_to") do
    %{
      "source_issue" => issue_fixture(iid: source_iid),
      "target_issue" => issue_fixture(iid: target_iid),
      "link_type" => link_type
    }
  end

  defp build_test_issue(attrs \\ []) do
    %{
      id: Keyword.get(attrs, :id, "test-issue-#{:rand.uniform(10_000)}"),
      title: Keyword.get(attrs, :title, "Test Issue"),
      description: Keyword.get(attrs, :description, "Test description"),
      status: Keyword.get(attrs, :status, :todo),
      priority: Keyword.get(attrs, :priority, :p2),
      labels: Keyword.get(attrs, :labels, []),
      hierarchical_id: Keyword.get(attrs, :hierarchical_id, nil),
      assignee: Keyword.get(attrs, :assignee, nil),
      estimated_minutes: Keyword.get(attrs, :estimated_minutes, nil),
      external_id: Keyword.get(attrs, :external_id, nil),
      external_system: Keyword.get(attrs, :external_system, nil),
      external_url: Keyword.get(attrs, :external_url, nil)
    }
  end
end
