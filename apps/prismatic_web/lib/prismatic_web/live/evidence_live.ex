defmodule PrismaticWeb.EvidenceLive do
  @moduledoc """
  Evidence Management Live - Cryptographic evidence vault browser.

  Features:
  - Evidence vault browser with chain integrity visualization
  - Cryptographic verification interface
  - Evidence upload and management
  - Snapshot creation and download
  - Audit trail viewer
  - Real-time integrity monitoring

  Integrates with:
  - Prismatic.Evidence.Vault
  - Prismatic.Evidence.ChainValidator
  - Prismatic.Evidence.Snapshot
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Evidence.Vault
  alias Prismatic.Investigations

  require Logger

  @upload_types ~w(.pdf .doc .docx .txt .json .xml .csv .jpg .jpeg .png)
  # 10MB
  @max_file_size 10_000_000

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Evidence Vault")
      |> assign(:evidence_entries, [])
      |> assign(:selected_entry, nil)
      |> assign(:chain_status, %{})
      |> assign(:filter_type, "all")
      |> assign(:filter_source, "all")
      |> assign(:search_query, "")
      |> assign(:sort_by, "timestamp")
      |> assign(:sort_order, "desc")
      |> assign(:verification_in_progress, false)
      |> assign(:vault_id, nil)
      |> assign(:investigation_id, nil)
      |> allow_upload(:evidence_file,
        accept: @upload_types,
        max_entries: 5,
        max_file_size: @max_file_size
      )

    if connected?(socket) do
      # Subscribe to evidence updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "evidence:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "evidence:verification")
    end

    {:ok, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"investigation_id" => inv_id} = params, _uri, socket) do
    socket =
      socket
      |> assign(:investigation_id, inv_id)
      |> load_investigation_evidence(inv_id)
      |> apply_filters(params)

    {:noreply, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    {:noreply, apply_filters(socket, params)}
  end

  # Real-time event handlers
  def handle_info({:evidence_added, entry}, socket) do
    socket =
      socket
      |> update(:evidence_entries, fn entries -> [entry | entries] end)
      |> put_flash(:info, "New evidence entry added")

    {:noreply, socket}
  end

  def handle_info({:evidence_verified, vault_id, status}, socket) do
    socket =
      socket
      |> update(:chain_status, &Map.put(&1, vault_id, status))
      |> assign(:verification_in_progress, false)
      |> put_flash(:info, "Chain verification completed: #{status}")

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("EvidenceLive received unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Event handlers
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("verify_chain", %{"vault_id" => vault_id}, socket) do
    socket = assign(socket, :verification_in_progress, true)

    # Async verification to prevent blocking UI
    Task.start(fn ->
      case Vault.verify_chain(vault_id) do
        {:ok, :valid} ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "evidence:verification",
            {:evidence_verified, vault_id, :valid}
          )

        {:error, reason} ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "evidence:verification",
            {:evidence_verified, vault_id, {:invalid, reason}}
          )
      end
    end)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_snapshot", %{"vault_id" => vault_id}, socket) do
    case create_vault_snapshot(vault_id) do
      {:ok, snapshot} ->
        socket =
          socket
          |> put_flash(:info, "Snapshot created successfully")
          |> push_event("download-snapshot", %{
            url: snapshot.download_url,
            filename: snapshot.filename
          })

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create snapshot: #{inspect(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_evidence", %{"entry_id" => entry_id}, socket) do
    case get_evidence_entry(entry_id, socket.assigns.investigation_id) do
      {:ok, entry} ->
        socket =
          push_event(socket, "download-file", %{
            data: Base.encode64(Map.get(entry, :content, "")),
            filename: Map.get(entry, :filename, "evidence_#{entry_id}.dat"),
            mimetype: Map.get(entry, :content_type, "application/octet-stream")
          })

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to download: #{inspect(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    socket =
      socket
      |> assign(:filter_type, type)
      |> reload_evidence()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_source", %{"source" => source}, socket) do
    socket =
      socket
      |> assign(:filter_source, source)
      |> reload_evidence()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_evidence", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> reload_evidence()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort_evidence", %{"by" => sort_by}, socket) do
    {new_sort_by, new_sort_order} =
      if socket.assigns.sort_by == sort_by do
        # Toggle order if clicking same column
        {sort_by, if(socket.assigns.sort_order == "asc", do: "desc", else: "asc")}
      else
        # Default to desc for new column
        {sort_by, "desc"}
      end

    socket =
      socket
      |> assign(:sort_by, new_sort_by)
      |> assign(:sort_order, new_sort_order)
      |> reload_evidence()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_entry", %{"entry_id" => entry_id}, socket) do
    case get_evidence_entry(entry_id, socket.assigns.investigation_id) do
      {:ok, entry} ->
        {:noreply, assign(socket, :selected_entry, entry)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Evidence entry not found")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_upload", _params, socket) do
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :evidence_file, ref)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_evidence", _params, socket) do
    investigation_id = Map.get(socket.assigns, :investigation_id)

    if !investigation_id do
      {:noreply, put_flash(socket, :error, "No investigation selected")}
    end

    uploaded_files =
      consume_uploaded_entries(socket, :evidence_file, fn %{path: path}, entry ->
        # Read file content
        content = File.read!(path)

        # Store in evidence vault
        evidence_data = %{
          type: determine_evidence_type(entry.client_type),
          content: content,
          filename: entry.client_name,
          content_type: entry.client_type,
          source: "user_upload",
          metadata: %{
            uploaded_at: DateTime.truncate(DateTime.utc_now(), :second),
            original_size: byte_size(content),
            uploader:
              case Map.get(socket.assigns, :current_user) do
                %{email: email} -> email
                _ -> "unknown"
              end
          }
        }

        case store_evidence(investigation_id, evidence_data) do
          {:ok, entry} -> {:ok, entry}
          {:error, reason} -> {:postpone, reason}
        end
      end)

    socket =
      socket
      |> put_flash(:info, "Uploaded #{length(uploaded_files)} evidence file(s)")
      |> reload_evidence()

    {:noreply, socket}
  end

  # Private functions
  defp load_investigation_evidence(socket, inv_id) do
    case Investigations.get_investigation(inv_id) do
      {:ok, investigation} ->
        vault_id = investigation.evidence_vault_id
        evidence_entries = list_evidence_entries(vault_id)
        chain_status = get_chain_status(vault_id)

        socket
        |> assign(:investigation, investigation)
        |> assign(:vault_id, vault_id)
        |> assign(:evidence_entries, evidence_entries)
        |> assign(:chain_status, chain_status)

      {:error, _} ->
        socket
        |> put_flash(:error, "Investigation not found")
        |> assign(:evidence_entries, [])
    end
  end

  defp reload_evidence(socket) do
    vault_id = Map.get(socket.assigns, :vault_id)

    if vault_id do
      evidence_entries =
        vault_id
        |> list_evidence_entries()
        |> apply_evidence_filters(socket.assigns)
        |> sort_evidence(socket.assigns.sort_by, socket.assigns.sort_order)

      assign(socket, :evidence_entries, evidence_entries)
    else
      socket
    end
  end

  defp apply_filters(socket, params) do
    socket
    |> assign(:filter_type, Map.get(params, "type", "all"))
    |> assign(:filter_source, Map.get(params, "source", "all"))
    |> assign(:search_query, Map.get(params, "q", ""))
    |> reload_evidence()
  end

  defp apply_evidence_filters(entries, assigns) do
    entries
    |> filter_by_type(assigns.filter_type)
    |> filter_by_source(assigns.filter_source)
    |> filter_by_search(assigns.search_query)
  end

  defp filter_by_type(entries, "all"), do: entries
  defp filter_by_type(entries, type), do: Enum.filter(entries, &(&1.type == type))

  defp filter_by_source(entries, "all"), do: entries
  defp filter_by_source(entries, source), do: Enum.filter(entries, &(&1.source == source))

  defp filter_by_search(entries, ""), do: entries

  defp filter_by_search(entries, query) do
    query_lower = String.downcase(query)

    Enum.filter(entries, fn entry ->
      String.contains?(String.downcase(entry.filename || ""), query_lower) ||
        String.contains?(String.downcase(to_string(entry.type)), query_lower)
    end)
  end

  defp sort_evidence(entries, "timestamp", "asc") do
    Enum.sort_by(entries, & &1.timestamp, DateTime)
  end

  defp sort_evidence(entries, "timestamp", "desc") do
    Enum.sort_by(entries, & &1.timestamp, {:desc, DateTime})
  end

  defp sort_evidence(entries, "type", order) do
    sorted = Enum.sort_by(entries, & &1.type)
    if order == "desc", do: Enum.reverse(sorted), else: sorted
  end

  defp sort_evidence(entries, "source", order) do
    sorted = Enum.sort_by(entries, & &1.source)
    if order == "desc", do: Enum.reverse(sorted), else: sorted
  end

  defp sort_evidence(entries, _sort_by, _order), do: entries

  # Evidence.Vault API Integration

  # PLAT-335: List evidence entries from Vault ✅
  defp list_evidence_entries(investigation_id) do
    case get_or_start_vault(investigation_id) do
      {:ok, vault} ->
        # Get all evidence IDs
        {:ok, ids} = Vault.list_evidence_ids(vault)

        # Batch load evidence entries
        {:ok, entries} = Vault.get_evidence_batch(vault, ids)

        # Transform to display format
        Enum.map(entries, fn entry ->
          %{
            id: entry.id,
            type: Map.get(entry.data, :type, :unknown),
            content: Map.get(entry.data, :content),
            source: Map.get(entry.data, :source),
            timestamp: entry.timestamp,
            hash: Base.encode16(entry.hash, case: :lower),
            chain_index: entry.chain_index,
            metadata: entry.metadata
          }
        end)

      {:error, reason} ->
        Logger.error("Failed to access vault for investigation #{investigation_id}: #{inspect(reason)}")
        []
    end
  rescue
    error ->
      Logger.error("Error listing evidence entries: #{inspect(error)}")
      []
  end

  # PLAT-336: Get chain status from Vault ✅
  defp get_chain_status(investigation_id) do
    case get_or_start_vault(investigation_id) do
      {:ok, vault} ->
        # Get vault statistics
        {:ok, stats} = Vault.get_stats(vault)

        # Verify chain integrity
        verification_result = Vault.verify_chain(vault)

        %{
          status:
            case verification_result do
              {:ok, :valid} -> :verified
              {:error, _} -> :invalid
            end,
          verified_at: DateTime.truncate(DateTime.utc_now(), :second),
          chain_length: stats.chain_length,
          last_snapshot_at: stats.last_snapshot_at,
          entries_count: stats.entries_count,
          last_hash: if(stats.last_hash, do: Base.encode16(stats.last_hash, case: :lower))
        }

      {:error, reason} ->
        Logger.error("Failed to access vault for investigation #{investigation_id}: #{inspect(reason)}")
        %{status: :unknown, verified_at: nil, error: reason}
    end
  rescue
    error ->
      Logger.error("Error getting chain status: #{inspect(error)}")
      %{status: :error, verified_at: nil, error: inspect(error)}
  end

  # PLAT-337: Get evidence entry by ID ✅
  defp get_evidence_entry(entry_id, investigation_id) do
    case get_or_start_vault(investigation_id) do
      {:ok, vault} ->
        case Vault.get_evidence(vault, entry_id) do
          {:ok, entry} ->
            {:ok,
             %{
               id: entry.id,
               type: Map.get(entry.data, :type),
               content: Map.get(entry.data, :content),
               source: Map.get(entry.data, :source),
               timestamp: entry.timestamp,
               hash: Base.encode16(entry.hash, case: :lower),
               previous_hash: if(entry.previous_hash, do: Base.encode16(entry.previous_hash, case: :lower)),
               chain_index: entry.chain_index,
               metadata: entry.metadata
             }}

          {:error, :not_found} = error ->
            Logger.warning("Evidence entry not found: #{entry_id}")
            error
        end

      {:error, reason} = error ->
        Logger.error("Failed to access vault: #{inspect(reason)}")
        error
    end
  rescue
    error ->
      Logger.error("Error getting evidence entry: #{inspect(error)}")
      {:error, :internal_error}
  end

  # PLAT-338: Store evidence in Vault ✅
  defp store_evidence(investigation_id, evidence_data) do
    case get_or_start_vault(investigation_id) do
      {:ok, vault} ->
        # Store evidence with cryptographic chaining
        case Vault.store_evidence(vault, evidence_data) do
          {:ok, entry} ->
            Logger.info("Evidence stored: #{entry.id} in investigation #{investigation_id}")

            # Broadcast event to LiveView subscribers
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "evidence:updates",
              {:evidence_added, entry}
            )

            {:ok, entry}

          {:error, reason} = error ->
            Logger.error("Failed to store evidence: #{inspect(reason)}")
            error
        end

      {:error, reason} = error ->
        Logger.error("Failed to access vault: #{inspect(reason)}")
        error
    end
  rescue
    error ->
      Logger.error("Error storing evidence: #{inspect(error)}")
      {:error, :internal_error}
  end

  # PLAT-339: Create vault snapshot ✅
  defp create_vault_snapshot(investigation_id) do
    case get_or_start_vault(investigation_id) do
      {:ok, vault} ->
        # Create archival snapshot with Merkle tree proof
        case Vault.create_snapshot(vault, include_data: true, compress: true) do
          {:ok, snapshot} ->
            Logger.info("Snapshot created: #{snapshot.id} for investigation #{investigation_id}")

            # Broadcast verification event
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "evidence:verification",
              {:evidence_verified, investigation_id, :snapshot_created}
            )

            {:ok, snapshot}

          {:error, reason} = error ->
            Logger.error("Failed to create snapshot: #{inspect(reason)}")
            error
        end

      {:error, reason} = error ->
        Logger.error("Failed to access vault: #{inspect(reason)}")
        error
    end
  rescue
    error ->
      Logger.error("Error creating vault snapshot: #{inspect(error)}")
      {:error, :internal_error}
  end

  # Helper: Get or start vault for investigation
  defp get_or_start_vault(investigation_id) do
    vault_name = {:via, Registry, {Prismatic.Evidence.VaultRegistry, investigation_id}}

    case Process.whereis(vault_name) do
      pid when is_pid(pid) ->
        {:ok, pid}

      nil ->
        # Start new vault for this investigation
        case Vault.start_link(investigation_id: investigation_id, name: vault_name) do
          {:ok, pid} ->
            Logger.info("Started vault for investigation: #{investigation_id}")
            {:ok, pid}

          {:error, {:already_started, pid}} ->
            {:ok, pid}

          {:error, reason} = error ->
            Logger.error("Failed to start vault: #{inspect(reason)}")
            error
        end
    end
  end

  defp determine_evidence_type(content_type) do
    cond do
      String.contains?(content_type, "pdf") -> :document
      String.contains?(content_type, "image") -> :image
      String.contains?(content_type, "json") -> :data
      String.contains?(content_type, "xml") -> :data
      true -> :other
    end
  end

  defp error_to_string(:too_large), do: "File size too large"
  defp error_to_string(:too_many_files), do: "Too many files selected"
  defp error_to_string(:not_accepted), do: "File type not accepted"
  defp error_to_string(err), do: "Upload error: #{inspect(err)}"
end
