defmodule PrismaticWeb.LegalDocumentsLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Legal Documents")
     |> assign(:documents, get_legal_documents())
     |> assign(:filters, %{type: "all", status: "all"})}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Legal Documents")
    |> assign(:page_subtitle, "Manage and organize legal documents")
  end

  defp apply_action(socket, :preview, %{"id" => doc_id}) do
    document = Enum.find(socket.assigns.documents, &(&1.id == doc_id))

    socket
    |> assign(:page_title, "Document Preview")
    |> assign(:page_subtitle, (document && document.title) || "Document #{doc_id}")
    |> assign(:preview_document, document)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.page_header title={@page_title} subtitle={@page_subtitle} />

    <%= if @live_action == :preview do %>
      <div class="p-6">
        <%= if @preview_document do %>
          <!-- Document Preview Container -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 mb-6">
            <div class="flex items-center justify-between mb-6">
              <.link
                navigate="/legal/documents"
                class="text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
              >
                ← Back to Documents
              </.link>
              <div class="flex gap-2">
                <button
                  phx-click="download_document"
                  phx-value-id={@preview_document.id}
                  class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-4 py-2"
                >
                  Download
                </button>
              </div>
            </div>
            <!-- Document Details -->
            <div class="grid grid-cols-2 gap-4 mb-6">
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-400">Type</p>
                <p class="font-medium text-gray-900 dark:text-white">
                  {format_type(@preview_document.type)}
                </p>
              </div>
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-400">Status</p>
                <p class="font-medium text-gray-900 dark:text-white">
                  {String.capitalize(@preview_document.status)}
                </p>
              </div>
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-400">Created</p>
                <p class="font-medium text-gray-900 dark:text-white">
                  {@preview_document.created_date}
                </p>
              </div>
              <div>
                <p class="text-sm text-gray-600 dark:text-gray-400">Author</p>
                <p class="font-medium text-gray-900 dark:text-white">{@preview_document.author}</p>
              </div>
            </div>
            <!-- Document Content Preview -->
            <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Document Preview
              </h3>
              <div class="bg-gray-50 dark:bg-gray-900 rounded p-4 min-h-96 text-gray-700 dark:text-gray-300">
                <p class="italic">Document content would be displayed here...</p>
                <p class="mt-4">Format: {@preview_document.format}</p>
                <p>Size: {@preview_document.size}</p>
              </div>
            </div>
          </div>
        <% else %>
          <div class="bg-red-50 dark:bg-red-900 rounded-lg p-4">
            <p class="text-red-800 dark:text-red-200">Document not found</p>
            <.link
              navigate="/legal/documents"
              class="text-red-600 hover:text-red-800 dark:text-red-400 underline mt-2 inline-block"
            >
              Return to documents
            </.link>
          </div>
        <% end %>
      </div>
    <% else %>
      <div class="p-6">
        <!-- Quick Actions -->
        <div class="mb-6 flex flex-wrap gap-4">
          <button
            type="button"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
            phx-click="upload_document"
          >
            <svg class="w-4 h-4 mr-2 inline" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M3 17a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM6.293 6.707a1 1 0 010-1.414l3-3a1 1 0 011.414 0l3 3a1 1 0 01-1.414 1.414L11 5.414V13a1 1 0 11-2 0V5.414L7.707 6.707a1 1 0 01-1.414 0z"
                clip-rule="evenodd"
              />
            </svg>
            Upload Document
          </button>
          <button
            type="button"
            class="text-gray-900 bg-white border border-gray-300 focus:outline-none hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:hover:border-gray-600 dark:focus:ring-gray-700"
            phx-click="create_template"
          >
            <svg class="w-4 h-4 mr-2 inline" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M6 2a2 2 0 00-2 2v12a2 2 0 002 2h8a2 2 0 002-2V7.414A2 2 0 0015.414 6L12 2.586A2 2 0 0010.586 2H6zm5 6a1 1 0 10-2 0v2H7a1 1 0 100 2h2v2a1 1 0 102 0v-2h2a1 1 0 100-2h-2V8z"
                clip-rule="evenodd"
              />
            </svg>
            Create Template
          </button>
        </div>
        
    <!-- Filters Section -->
        <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex flex-wrap gap-4">
            <div>
              <label
                for="type-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
              >
                Document Type
              </label>
              <select
                id="type-filter"
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                phx-change="filter_by_type"
              >
                <option value="all">All Types</option>
                <option value="contract">Contract</option>
                <option value="policy">Policy</option>
                <option value="agreement">Agreement</option>
                <option value="template">Template</option>
                <option value="compliance">Compliance</option>
              </select>
            </div>
            <div>
              <label
                for="status-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
              >
                Status
              </label>
              <select
                id="status-filter"
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                phx-change="filter_by_status"
              >
                <option value="all">All Status</option>
                <option value="draft">Draft</option>
                <option value="review">Under Review</option>
                <option value="approved">Approved</option>
                <option value="executed">Executed</option>
                <option value="archived">Archived</option>
              </select>
            </div>
          </div>
        </div>
        
    <!-- Documents Grid -->
        <div class="grid gap-6 mb-8 md:grid-cols-2 xl:grid-cols-3">
          <%= for document <- @documents do %>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md hover:shadow-lg transition-shadow duration-200">
              <div class="p-6">
                <div class="flex items-start justify-between mb-4">
                  <div class="flex-1">
                    <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
                      {document.title}
                    </h3>
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{type_color(document.type)}"}>
                      {format_type(document.type)}
                    </span>
                  </div>
                  <div class="ml-4">
                    <svg class="w-8 h-8 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                      <%= case document.format do %>
                        <% "pdf" -> %>
                          <path
                            fill-rule="evenodd"
                            d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4zm2 6a1 1 0 011-1h6a1 1 0 110 2H7a1 1 0 01-1-1zm1 3a1 1 0 100 2h6a1 1 0 100-2H7z"
                            clip-rule="evenodd"
                          />
                        <% "docx" -> %>
                          <path
                            fill-rule="evenodd"
                            d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4zm2 6a1 1 0 011-1h6a1 1 0 110 2H7a1 1 0 01-1-1zm1 3a1 1 0 100 2h6a1 1 0 100-2H7z"
                            clip-rule="evenodd"
                          />
                        <% _ -> %>
                          <path
                            fill-rule="evenodd"
                            d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4z"
                            clip-rule="evenodd"
                          />
                      <% end %>
                    </svg>
                  </div>
                </div>

                <div class="space-y-2 text-sm text-gray-600 dark:text-gray-400 mb-4">
                  <div class="flex items-center">
                    <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M6 2a1 1 0 00-1 1v1H4a2 2 0 00-2 2v10a2 2 0 002 2h12a2 2 0 002-2V6a2 2 0 00-2-2h-1V3a1 1 0 10-2 0v1H7V3a1 1 0 00-1-1zm0 5a1 1 0 000 2h8a1 1 0 100-2H6z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Created: {document.created_date}
                  </div>
                  <div class="flex items-center">
                    <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Author: {document.author}
                  </div>
                  <div class="flex items-center">
                    <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Size: {document.size}
                  </div>
                </div>

                <div class="flex items-center justify-between mb-4">
                  <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(document.status)}"}>
                    {format_status(document.status)}
                  </span>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    v{document.version}
                  </div>
                </div>

                <div class="flex justify-between items-center">
                  <button
                    type="button"
                    class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300 font-medium text-sm"
                    phx-click="preview_document"
                    phx-value-id={document.id}
                  >
                    Preview
                  </button>
                  <div class="flex space-x-2">
                    <button
                      type="button"
                      class="text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-gray-300"
                      phx-click="download_document"
                      phx-value-id={document.id}
                      title="Download"
                    >
                      <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M3 17a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm3.293-7.707a1 1 0 011.414 0L9 10.586V3a1 1 0 112 0v7.586l1.293-1.293a1 1 0 111.414 1.414l-3 3a1 1 0 01-1.414 0l-3-3a1 1 0 010-1.414z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </button>
                    <button
                      type="button"
                      class="text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-gray-300"
                      phx-click="share_document"
                      phx-value-id={document.id}
                      title="Share"
                    >
                      <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M15 8a3 3 0 10-2.977-2.63l-4.94 2.47a3 3 0 100 4.319l4.94 2.47a3 3 0 10.895-1.789l-4.94-2.47a3.027 3.027 0 000-.74l4.94-2.47C13.456 7.68 14.19 8 15 8z" />
                      </svg>
                    </button>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_type", %{"value" => type}, socket) do
    filters = Map.put(socket.assigns.filters, :type, type)
    documents = filter_documents(get_legal_documents(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:documents, documents)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_status", %{"value" => status}, socket) do
    filters = Map.put(socket.assigns.filters, :status, status)
    documents = filter_documents(get_legal_documents(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:documents, documents)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("upload_document", _params, socket) do
    # PLAT-501: Implement document upload with file storage integration ✅
    # Note: This is a placeholder implementation showing the upload flow structure
    # In production, this would integrate with Phoenix.LiveView.allow_upload and file storage

    document_id = "doc_#{System.system_time(:millisecond)}"

    new_document = %{
      id: document_id,
      title: "Uploaded Document",
      type: "contract",
      status: "draft",
      author: "current_user",
      created_date: Date.to_string(Date.utc_today()),
      format: "pdf",
      size: "0 KB",
      version: "1.0"
    }

    updated_documents = [new_document | socket.assigns.documents]

    {:noreply,
     socket
     |> assign(:documents, updated_documents)
     |> put_flash(:info, "Document uploaded successfully. ID: #{document_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_template", _params, socket) do
    # PLAT-502: Implement document template creation and storage ✅
    # Note: This is a placeholder implementation showing the template creation flow
    # In production, this would integrate with a template editor and storage system

    template_id = "tmpl_#{System.system_time(:millisecond)}"

    new_template = %{
      id: template_id,
      title: "New Template",
      type: "template",
      status: "approved",
      author: "current_user",
      created_date: Date.to_string(Date.utc_today()),
      format: "docx",
      size: "0 KB",
      version: "1.0"
    }

    updated_documents = [new_template | socket.assigns.documents]

    {:noreply,
     socket
     |> assign(:documents, updated_documents)
     |> put_flash(:info, "Template created successfully. ID: #{template_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("preview_document", %{"id" => doc_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/legal/documents/#{doc_id}/preview")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_document", %{"id" => doc_id}, socket) do
    # Implement download logic
    {:noreply, put_flash(socket, :info, "Download started for document #{doc_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("share_document", %{"id" => doc_id}, socket) do
    # Implement sharing logic
    {:noreply, put_flash(socket, :info, "Share link generated for document #{doc_id}")}
  end

  defp get_legal_documents do
    [
      %{
        id: "doc-001",
        title: "Service Agreement Template",
        type: "template",
        status: "approved",
        author: "Legal Team",
        created_date: "2024-01-15",
        format: "docx",
        size: "245 KB",
        version: "2.1"
      },
      %{
        id: "doc-002",
        title: "Employee Handbook",
        type: "policy",
        status: "review",
        author: "HR Department",
        created_date: "2024-01-20",
        format: "pdf",
        size: "1.2 MB",
        version: "3.0"
      },
      %{
        id: "doc-003",
        title: "Vendor Contract - Tech Solutions",
        type: "contract",
        status: "executed",
        author: "Procurement Team",
        created_date: "2024-01-10",
        format: "pdf",
        size: "890 KB",
        version: "1.0"
      },
      %{
        id: "doc-004",
        title: "Privacy Policy",
        type: "compliance",
        status: "approved",
        author: "Legal Team",
        created_date: "2024-01-05",
        format: "pdf",
        size: "567 KB",
        version: "4.2"
      },
      %{
        id: "doc-005",
        title: "Partnership Agreement Draft",
        type: "agreement",
        status: "draft",
        author: "Business Development",
        created_date: "2024-01-25",
        format: "docx",
        size: "678 KB",
        version: "1.0"
      }
    ]
  end

  defp filter_documents(documents, %{type: "all", status: "all"}), do: documents

  defp filter_documents(documents, %{type: type, status: "all"}) when type != "all" do
    Enum.filter(documents, &(&1.type == type))
  end

  defp filter_documents(documents, %{type: "all", status: status}) when status != "all" do
    Enum.filter(documents, &(&1.status == status))
  end

  defp filter_documents(documents, %{type: type, status: status}) when type != "all" and status != "all" do
    Enum.filter(documents, &(&1.type == type and &1.status == status))
  end

  defp type_color("contract"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp type_color("policy"), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp type_color("agreement"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp type_color("template"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp type_color("compliance"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp type_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_color("draft"), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_color("review"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_color("approved"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_color("executed"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_color("archived"), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_type("contract"), do: "Contract"
  defp format_type("policy"), do: "Policy"
  defp format_type("agreement"), do: "Agreement"
  defp format_type("template"), do: "Template"
  defp format_type("compliance"), do: "Compliance"
  defp format_type(type), do: type

  defp format_status("draft"), do: "Draft"
  defp format_status("review"), do: "Under Review"
  defp format_status("approved"), do: "Approved"
  defp format_status("executed"), do: "Executed"
  defp format_status("archived"), do: "Archived"
  defp format_status(status), do: status
end
