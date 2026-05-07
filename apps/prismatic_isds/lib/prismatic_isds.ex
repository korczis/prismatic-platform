defmodule PrismaticIsds do
  @moduledoc """
  Authenticated Czech ISDS (Informacni system datovych schranek) SOAP client.

  Provides access to the authenticated ISDS web services for:
  - Sending and receiving data messages
  - Searching and checking data boxes
  - Account and owner information
  - Delivery confirmations

  ## Configuration

  Set the following environment variables (typically in .envrc.local):

      export ISDS_USERNAME="your_username"
      export ISDS_PASSWORD="your_password"
      export ISDS_ENVIRONMENT="test"  # or "production"

  ## Quick Start

      # Test connectivity
      PrismaticIsds.ping()

      # Get owner info
      {:ok, owner} = PrismaticIsds.get_owner_info()

      # List received messages (last 30 days)
      {:ok, messages} = PrismaticIsds.list_received()

      # Download a message
      {:ok, message} = PrismaticIsds.download_message("12345678")

      # Send a message
      attachment = PrismaticIsds.Types.Attachment.from_binary("doc.pdf", "application/pdf", content)
      {:ok, msg_id} = PrismaticIsds.send_message("abc1234", "Subject", [attachment])

      # Search for a data box
      {:ok, boxes} = PrismaticIsds.find_data_box(name: "Ministerstvo", type: "OVM")
  """

  alias PrismaticIsds.Config
  alias PrismaticIsds.Operations.{Info, Messages, Search, System}

  # --- System ---

  @doc "Tests connectivity and authentication against the ISDS service."
  defdelegate ping(), to: System, as: :dummy_operation

  @doc "Returns true if ISDS credentials are configured."
  defdelegate configured?(), to: Config

  # --- Messages ---

  @doc "Sends a new data message with attachments."
  defdelegate send_message(recipient_id, subject, attachments, opts \\ []),
    to: Messages,
    as: :create_message

  @doc "Lists received messages (default: last 30 days)."
  defdelegate list_received(opts \\ []),
    to: Messages,
    as: :get_list_of_received

  @doc "Lists sent messages (default: last 30 days)."
  defdelegate list_sent(opts \\ []),
    to: Messages,
    as: :get_list_of_sent

  @doc "Downloads a complete message with attachments."
  defdelegate download_message(message_id), to: Messages

  @doc "Downloads a signed message (PKCS#7 with ISDS signature)."
  defdelegate download_signed_message(message_id), to: Messages

  @doc "Marks a message as downloaded/read."
  defdelegate mark_as_downloaded(message_id), to: Messages

  @doc "Gets delivery confirmation info for a sent message."
  defdelegate get_delivery_info(message_id), to: Messages

  @doc "Gets message envelope (metadata only, no attachments)."
  defdelegate get_message_envelope(message_id), to: Messages

  @doc "Gets author info for a message."
  defdelegate get_message_author(message_id), to: Messages

  # --- Search ---

  @doc "Searches for data boxes by criteria (name, ICO, type, etc.)."
  defdelegate find_data_box(criteria), to: Search

  @doc "Checks if a data box exists and its status."
  defdelegate check_data_box(box_id), to: Search

  @doc "Full-text search for data boxes."
  defdelegate isds_search(query, opts \\ []), to: Search

  # --- Account Info ---

  @doc "Gets data box owner info from current login credentials."
  defdelegate get_owner_info(), to: Info, as: :get_owner_info_from_login

  @doc "Gets password expiration info."
  defdelegate get_password_info(), to: Info

  @doc "Gets current user info."
  defdelegate get_user_info(), to: Info, as: :get_user_info_from_login
end
