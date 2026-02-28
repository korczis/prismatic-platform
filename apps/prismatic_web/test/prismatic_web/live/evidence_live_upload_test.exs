defmodule PrismaticWeb.EvidenceLiveUploadTest do
  @moduledoc """
  Tests for PrismaticWeb.EvidenceLive upload functionality.

  Tests the file upload configuration, event handlers, filtering, sorting,
  PubSub handlers, and upload-adjacent logic using direct callback invocation
  to bypass authentication requirements.

  Coverage:
  - Upload configuration (accepted types, max entries, max file size)
  - Mount assigns initialization (including vault_id, investigation_id defaults)
  - Upload validation event handler (validate_upload)
  - Save evidence event handler (save_evidence without investigation)
  - Filter event handlers (filter_type, filter_source)
  - Search event handler (search_evidence)
  - Sort event handler (sort_evidence with toggling)
  - PubSub handlers (evidence_added, evidence_verified, unhandled messages)
  - Verify chain event handler
  - Handle_params without investigation_id
  - Combined filter/sort/search scenarios
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.EvidenceLive

  # Accepted upload types as defined in EvidenceLive
  @expected_upload_types ~w(.pdf .doc .docx .txt .json .xml .csv .jpg .jpeg .png)
  @expected_max_file_size 10_000_000
  @expected_max_entries 5

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_socket do
    %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, flash: %{}},
      endpoint: PrismaticWeb.Endpoint,
      private: %{
        lifecycle: %Phoenix.LiveView.Lifecycle{},
        connect_info: %{},
        assign_new: %{},
        live_temp: %{}
      }
    }
  end

  defp mounted_socket do
    {:ok, socket} = EvidenceLive.mount(%{}, %{}, build_socket())
    socket
  end

  # The accept field may be stored as a comma-separated string or a list
  # depending on the Phoenix LiveView version. This helper normalizes it.
  defp accepted_types(socket) do
    accept = socket.assigns.uploads.evidence_file.accept

    case accept do
      types when is_list(types) -> types
      types when is_binary(types) -> String.split(types, ",")
    end
  end

  # ---------------------------------------------------------------------------
  # Mount / Assign Initialization
  # ---------------------------------------------------------------------------

  describe "mount/3 - initial assigns" do
    test "returns {:ok, socket}" do
      assert {:ok, _socket} = EvidenceLive.mount(%{}, %{}, build_socket())
    end

    test "sets page_title to Evidence Vault" do
      socket = mounted_socket()
      assert socket.assigns.page_title == "Evidence Vault"
    end

    test "initializes evidence_entries as empty list" do
      socket = mounted_socket()
      assert socket.assigns.evidence_entries == []
    end

    test "initializes selected_entry as nil" do
      socket = mounted_socket()
      assert is_nil(socket.assigns.selected_entry)
    end

    test "initializes chain_status as empty map" do
      socket = mounted_socket()
      assert socket.assigns.chain_status == %{}
    end

    test "initializes filter_type as all" do
      socket = mounted_socket()
      assert socket.assigns.filter_type == "all"
    end

    test "initializes filter_source as all" do
      socket = mounted_socket()
      assert socket.assigns.filter_source == "all"
    end

    test "initializes search_query as empty string" do
      socket = mounted_socket()
      assert socket.assigns.search_query == ""
    end

    test "initializes sort_by as timestamp" do
      socket = mounted_socket()
      assert socket.assigns.sort_by == "timestamp"
    end

    test "initializes sort_order as desc" do
      socket = mounted_socket()
      assert socket.assigns.sort_order == "desc"
    end

    test "initializes verification_in_progress as false" do
      socket = mounted_socket()
      assert socket.assigns.verification_in_progress == false
    end

    test "initializes vault_id as nil" do
      socket = mounted_socket()
      assert is_nil(socket.assigns.vault_id)
    end

    test "initializes investigation_id as nil" do
      socket = mounted_socket()
      assert is_nil(socket.assigns.investigation_id)
    end
  end

  # ---------------------------------------------------------------------------
  # Upload Configuration
  # ---------------------------------------------------------------------------

  describe "upload configuration" do
    test "configures evidence_file upload" do
      socket = mounted_socket()
      assert Map.has_key?(socket.assigns.uploads, :evidence_file)
    end

    test "accepts all expected file types" do
      socket = mounted_socket()
      types = accepted_types(socket)

      for ext <- @expected_upload_types do
        assert ext in types,
               "Expected #{ext} to be in accepted upload types, got: #{inspect(types)}"
      end
    end

    test "accepts exactly the expected number of file types" do
      socket = mounted_socket()
      types = accepted_types(socket)
      assert length(types) == length(@expected_upload_types)
    end

    test "limits maximum entries to #{@expected_max_entries}" do
      socket = mounted_socket()
      upload_config = socket.assigns.uploads.evidence_file
      assert upload_config.max_entries == @expected_max_entries
    end

    test "limits maximum file size to #{@expected_max_file_size} bytes (10MB)" do
      socket = mounted_socket()
      upload_config = socket.assigns.uploads.evidence_file
      assert upload_config.max_file_size == @expected_max_file_size
    end

    test "upload entries start empty" do
      socket = mounted_socket()
      upload_config = socket.assigns.uploads.evidence_file
      assert upload_config.entries == []
    end
  end

  # ---------------------------------------------------------------------------
  # Upload Event Handlers
  # ---------------------------------------------------------------------------

  describe "handle_event validate_upload" do
    test "returns {:noreply, socket} without modification" do
      socket = mounted_socket()

      assert {:noreply, result_socket} =
               EvidenceLive.handle_event("validate_upload", %{}, socket)

      # validate_upload is a no-op passthrough
      assert result_socket.assigns.evidence_entries == socket.assigns.evidence_entries
    end
  end

  describe "handle_event save_evidence - without investigation_id" do
    test "returns {:noreply, socket} when no investigation_id set" do
      socket = mounted_socket()

      assert {:noreply, result_socket} =
               EvidenceLive.handle_event("save_evidence", %{}, socket)

      # Without investigation_id, consume_uploaded_entries yields 0 files
      assert result_socket.assigns.flash["info"] =~ "Uploaded 0 evidence file(s)"
    end
  end

  # ---------------------------------------------------------------------------
  # Filter Event Handlers
  # ---------------------------------------------------------------------------

  describe "handle_event filter_type" do
    test "sets filter_type to document" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_type", %{"type" => "document"}, socket)

      assert result.assigns.filter_type == "document"
    end

    test "sets filter_type to image" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_type", %{"type" => "image"}, socket)

      assert result.assigns.filter_type == "image"
    end

    test "sets filter_type to data" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_type", %{"type" => "data"}, socket)

      assert result.assigns.filter_type == "data"
    end

    test "sets filter_type to other" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_type", %{"type" => "other"}, socket)

      assert result.assigns.filter_type == "other"
    end

    test "resets filter_type to all" do
      socket = mounted_socket()

      {:noreply, filtered} =
        EvidenceLive.handle_event("filter_type", %{"type" => "document"}, socket)

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_type", %{"type" => "all"}, filtered)

      assert result.assigns.filter_type == "all"
    end
  end

  describe "handle_event filter_source" do
    test "sets filter_source to user_upload" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_source", %{"source" => "user_upload"}, socket)

      assert result.assigns.filter_source == "user_upload"
    end

    test "sets filter_source to court_registry" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event(
                 "filter_source",
                 %{"source" => "court_registry"},
                 socket
               )

      assert result.assigns.filter_source == "court_registry"
    end

    test "sets filter_source to api" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_source", %{"source" => "api"}, socket)

      assert result.assigns.filter_source == "api"
    end

    test "resets filter_source to all" do
      socket = mounted_socket()

      {:noreply, filtered} =
        EvidenceLive.handle_event("filter_source", %{"source" => "api"}, socket)

      assert {:noreply, result} =
               EvidenceLive.handle_event("filter_source", %{"source" => "all"}, filtered)

      assert result.assigns.filter_source == "all"
    end
  end

  # ---------------------------------------------------------------------------
  # Search Event Handler
  # ---------------------------------------------------------------------------

  describe "handle_event search_evidence" do
    test "sets search_query" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event(
                 "search_evidence",
                 %{"query" => "test document"},
                 socket
               )

      assert result.assigns.search_query == "test document"
    end

    test "clears search_query with empty string" do
      socket = mounted_socket()

      {:noreply, searched} =
        EvidenceLive.handle_event("search_evidence", %{"query" => "test"}, socket)

      assert {:noreply, result} =
               EvidenceLive.handle_event("search_evidence", %{"query" => ""}, searched)

      assert result.assigns.search_query == ""
    end

    test "handles special characters in search query" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event(
                 "search_evidence",
                 %{"query" => "file (1).pdf"},
                 socket
               )

      assert result.assigns.search_query == "file (1).pdf"
    end
  end

  # ---------------------------------------------------------------------------
  # Sort Event Handler
  # ---------------------------------------------------------------------------

  describe "handle_event sort_evidence" do
    test "sorts by type with default desc order" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("sort_evidence", %{"by" => "type"}, socket)

      assert result.assigns.sort_by == "type"
      assert result.assigns.sort_order == "desc"
    end

    test "sorts by source with default desc order" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("sort_evidence", %{"by" => "source"}, socket)

      assert result.assigns.sort_by == "source"
      assert result.assigns.sort_order == "desc"
    end

    test "toggles sort order when clicking same column" do
      socket = mounted_socket()

      # Default sort_by is "timestamp", sort_order is "desc"
      # Clicking timestamp should toggle to "asc"
      assert {:noreply, result} =
               EvidenceLive.handle_event("sort_evidence", %{"by" => "timestamp"}, socket)

      assert result.assigns.sort_by == "timestamp"
      assert result.assigns.sort_order == "asc"
    end

    test "toggles sort order back to desc on third click" do
      socket = mounted_socket()

      # Click timestamp: desc -> asc
      {:noreply, asc_socket} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "timestamp"}, socket)

      assert asc_socket.assigns.sort_order == "asc"

      # Click timestamp again: asc -> desc
      {:noreply, desc_socket} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "timestamp"}, asc_socket)

      assert desc_socket.assigns.sort_order == "desc"
    end

    test "resets sort order to desc when switching columns" do
      socket = mounted_socket()

      # Sort by type first
      {:noreply, type_socket} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "type"}, socket)

      # Toggle to asc
      {:noreply, asc_socket} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "type"}, type_socket)

      assert asc_socket.assigns.sort_order == "asc"

      # Switch to source -- should reset to desc
      {:noreply, source_socket} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "source"}, asc_socket)

      assert source_socket.assigns.sort_by == "source"
      assert source_socket.assigns.sort_order == "desc"
    end

    test "handles unknown sort column gracefully" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event("sort_evidence", %{"by" => "nonexistent"}, socket)

      assert result.assigns.sort_by == "nonexistent"
      assert result.assigns.sort_order == "desc"
    end
  end

  # ---------------------------------------------------------------------------
  # Verify Chain Event Handler
  # ---------------------------------------------------------------------------

  describe "handle_event verify_chain" do
    test "sets verification_in_progress to true" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_event(
                 "verify_chain",
                 %{"vault_id" => "test-vault"},
                 socket
               )

      assert result.assigns.verification_in_progress == true
    end

    test "starts verification task asynchronously" do
      socket = mounted_socket()

      # This should not block or crash even though Vault.verify_chain will fail
      assert {:noreply, _result} =
               EvidenceLive.handle_event(
                 "verify_chain",
                 %{"vault_id" => "nonexistent-vault"},
                 socket
               )
    end
  end

  # ---------------------------------------------------------------------------
  # PubSub Handlers (handle_info)
  # ---------------------------------------------------------------------------

  describe "handle_info {:evidence_added, entry}" do
    test "prepends entry to evidence_entries" do
      socket = mounted_socket()
      entry = %{id: "entry-1", type: :document, filename: "test.pdf", source: "user_upload"}

      assert {:noreply, result} = EvidenceLive.handle_info({:evidence_added, entry}, socket)
      assert length(result.assigns.evidence_entries) == 1
      assert hd(result.assigns.evidence_entries) == entry
    end

    test "prepends multiple entries in order" do
      socket = mounted_socket()
      entry1 = %{id: "entry-1", type: :document, filename: "first.pdf"}
      entry2 = %{id: "entry-2", type: :image, filename: "second.jpg"}

      {:noreply, socket2} = EvidenceLive.handle_info({:evidence_added, entry1}, socket)
      {:noreply, socket3} = EvidenceLive.handle_info({:evidence_added, entry2}, socket2)

      assert length(socket3.assigns.evidence_entries) == 2
      # Most recent entry should be first (prepended)
      assert hd(socket3.assigns.evidence_entries).id == "entry-2"
    end

    test "sets flash info message" do
      socket = mounted_socket()
      entry = %{id: "entry-1", type: :document, filename: "test.pdf"}

      {:noreply, result} = EvidenceLive.handle_info({:evidence_added, entry}, socket)
      assert result.assigns.flash["info"] == "New evidence entry added"
    end
  end

  describe "handle_info {:evidence_verified, vault_id, status}" do
    test "updates chain_status for valid verification" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_info({:evidence_verified, "vault-1", :valid}, socket)

      assert result.assigns.chain_status["vault-1"] == :valid
    end

    test "sets verification_in_progress to false" do
      socket = mounted_socket()
      # Simulate verification started
      socket = Phoenix.Component.assign(socket, :verification_in_progress, true)

      {:noreply, result} =
        EvidenceLive.handle_info({:evidence_verified, "vault-1", :valid}, socket)

      assert result.assigns.verification_in_progress == false
    end

    test "sets flash info message with status" do
      socket = mounted_socket()

      {:noreply, result} =
        EvidenceLive.handle_info({:evidence_verified, "vault-1", :valid}, socket)

      assert result.assigns.flash["info"] =~ "Chain verification completed"
      assert result.assigns.flash["info"] =~ "valid"
    end

    test "tracks verification with snapshot_created status" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_info(
                 {:evidence_verified, "vault-1", :snapshot_created},
                 socket
               )

      assert result.assigns.chain_status["vault-1"] == :snapshot_created
    end

    test "tracks multiple vault verifications" do
      socket = mounted_socket()

      {:noreply, socket2} =
        EvidenceLive.handle_info({:evidence_verified, "vault-1", :valid}, socket)

      {:noreply, socket3} =
        EvidenceLive.handle_info(
          {:evidence_verified, "vault-2", :invalid},
          socket2
        )

      assert socket3.assigns.chain_status["vault-1"] == :valid
      assert socket3.assigns.chain_status["vault-2"] == :invalid
    end
  end

  describe "handle_info - unhandled messages" do
    test "handles unknown tuple messages gracefully" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_info({:completely_unknown, %{data: "test"}}, socket)

      # Socket should be unchanged
      assert result.assigns.evidence_entries == socket.assigns.evidence_entries
    end

    test "handles atom messages gracefully" do
      socket = mounted_socket()
      assert {:noreply, _result} = EvidenceLive.handle_info(:ping, socket)
    end

    test "handles string messages gracefully" do
      socket = mounted_socket()
      assert {:noreply, _result} = EvidenceLive.handle_info("unexpected", socket)
    end
  end

  # ---------------------------------------------------------------------------
  # Handle Params
  # ---------------------------------------------------------------------------

  describe "handle_params/3 - without investigation_id" do
    test "applies default filters" do
      socket = mounted_socket()

      assert {:noreply, result} =
               EvidenceLive.handle_params(%{}, "http://localhost/evidence", socket)

      assert result.assigns.filter_type == "all"
      assert result.assigns.filter_source == "all"
      assert result.assigns.search_query == ""
    end

    test "applies filter params from URL" do
      socket = mounted_socket()

      params = %{"type" => "document", "source" => "api", "q" => "report"}

      assert {:noreply, result} =
               EvidenceLive.handle_params(params, "http://localhost/evidence", socket)

      assert result.assigns.filter_type == "document"
      assert result.assigns.filter_source == "api"
      assert result.assigns.search_query == "report"
    end
  end

  # ---------------------------------------------------------------------------
  # Upload Type Coverage (accepted file extensions)
  # ---------------------------------------------------------------------------

  describe "accepted file types coverage" do
    test "accepts PDF documents (.pdf)" do
      socket = mounted_socket()
      assert ".pdf" in accepted_types(socket)
    end

    test "accepts Word documents (.doc)" do
      socket = mounted_socket()
      assert ".doc" in accepted_types(socket)
    end

    test "accepts Word documents (.docx)" do
      socket = mounted_socket()
      assert ".docx" in accepted_types(socket)
    end

    test "accepts text files (.txt)" do
      socket = mounted_socket()
      assert ".txt" in accepted_types(socket)
    end

    test "accepts JSON files (.json)" do
      socket = mounted_socket()
      assert ".json" in accepted_types(socket)
    end

    test "accepts XML files (.xml)" do
      socket = mounted_socket()
      assert ".xml" in accepted_types(socket)
    end

    test "accepts CSV files (.csv)" do
      socket = mounted_socket()
      assert ".csv" in accepted_types(socket)
    end

    test "accepts JPEG images (.jpg)" do
      socket = mounted_socket()
      assert ".jpg" in accepted_types(socket)
    end

    test "accepts JPEG images (.jpeg)" do
      socket = mounted_socket()
      assert ".jpeg" in accepted_types(socket)
    end

    test "accepts PNG images (.png)" do
      socket = mounted_socket()
      assert ".png" in accepted_types(socket)
    end

    test "does not accept executable files (.exe)" do
      socket = mounted_socket()
      refute ".exe" in accepted_types(socket)
    end

    test "does not accept shell scripts (.sh)" do
      socket = mounted_socket()
      refute ".sh" in accepted_types(socket)
    end

    test "does not accept zip archives (.zip)" do
      socket = mounted_socket()
      refute ".zip" in accepted_types(socket)
    end
  end

  # ---------------------------------------------------------------------------
  # Combined filter + sort scenarios
  # ---------------------------------------------------------------------------

  describe "combined filter and sort operations" do
    test "filter then sort preserves filter" do
      socket = mounted_socket()

      {:noreply, filtered} =
        EvidenceLive.handle_event("filter_type", %{"type" => "document"}, socket)

      {:noreply, sorted} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "source"}, filtered)

      assert sorted.assigns.filter_type == "document"
      assert sorted.assigns.sort_by == "source"
    end

    test "sort then filter preserves sort" do
      socket = mounted_socket()

      {:noreply, sorted} =
        EvidenceLive.handle_event("sort_evidence", %{"by" => "type"}, socket)

      {:noreply, filtered} =
        EvidenceLive.handle_event("filter_source", %{"source" => "api"}, sorted)

      assert filtered.assigns.sort_by == "type"
      assert filtered.assigns.filter_source == "api"
    end

    test "search then filter preserves search" do
      socket = mounted_socket()

      {:noreply, searched} =
        EvidenceLive.handle_event("search_evidence", %{"query" => "report"}, socket)

      {:noreply, filtered} =
        EvidenceLive.handle_event("filter_type", %{"type" => "image"}, searched)

      assert filtered.assigns.search_query == "report"
      assert filtered.assigns.filter_type == "image"
    end
  end

  # ---------------------------------------------------------------------------
  # Upload constraints validation
  # ---------------------------------------------------------------------------

  describe "upload constraints" do
    test "upload configuration enforces max 5 files" do
      socket = mounted_socket()
      assert socket.assigns.uploads.evidence_file.max_entries == 5
    end

    test "upload configuration enforces 10MB file size limit" do
      socket = mounted_socket()
      assert socket.assigns.uploads.evidence_file.max_file_size == 10_000_000
    end

    test "upload configuration has exactly 10 accepted types" do
      socket = mounted_socket()
      types = accepted_types(socket)
      assert length(types) == 10
    end

    test "upload ref is generated" do
      socket = mounted_socket()
      assert is_binary(socket.assigns.uploads.evidence_file.ref)
      assert String.length(socket.assigns.uploads.evidence_file.ref) > 0
    end
  end
end
