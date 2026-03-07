defmodule PrismaticIsds.Operations.Messages do
  @moduledoc """
  ISDS message operations (/DS/dz for send/download, /DS/dx for listing/info).
  """

  import SweetXml

  alias PrismaticIsds.Config
  alias PrismaticIsds.Soap.{Client, Envelope, Parser}
  alias PrismaticIsds.Types.{Attachment, DeliveryInfo, Message}

  # --- Sending messages (endpoint: /DS/dz) ---

  @spec create_message(String.t(), String.t(), [Attachment.t()], keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def create_message(recipient_id, subject, attachments, opts \\ []) do
    body_xml = build_create_message_body(recipient_id, subject, attachments, opts)

    case Client.call(Config.operations_url(), "CreateMessage", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, Parser.extract_local(doc, "dmID")}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # --- Listing messages (endpoint: /DS/dx) ---

  @spec get_list_of_received(keyword()) :: {:ok, [Message.t()]} | {:error, term()}
  def get_list_of_received(opts \\ []) do
    list_messages("GetListOfReceivedMessages", opts)
  end

  @spec get_list_of_sent(keyword()) :: {:ok, [Message.t()]} | {:error, term()}
  def get_list_of_sent(opts \\ []) do
    list_messages("GetListOfSentMessages", opts)
  end

  # --- Downloading messages (endpoint: /DS/dz) ---

  @spec download_message(String.t()) :: {:ok, Message.t()} | {:error, term()}
  def download_message(message_id) do
    body_xml = Envelope.element("dmID", message_id)

    case Client.call(Config.operations_url(), "MessageDownload", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, parse_full_message(doc)}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec download_signed_message(String.t()) :: {:ok, String.t()} | {:error, term()}
  def download_signed_message(message_id) do
    body_xml = Envelope.element("dmID", message_id)

    case Client.call(Config.operations_url(), "SignedMessageDownload", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, Parser.extract_local(doc, "dmSignature")}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # --- Message management (endpoint: /DS/dx) ---

  @spec mark_as_downloaded(String.t()) :: :ok | {:error, term()}
  def mark_as_downloaded(message_id) do
    body_xml = Envelope.element("dmID", message_id)

    case Client.call(Config.info_url(), "MarkMessageAsDownloaded", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)
        if Parser.success?(code), do: :ok, else: {:error, {:isds_error, code, message}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_delivery_info(String.t()) :: {:ok, DeliveryInfo.t()} | {:error, term()}
  def get_delivery_info(message_id) do
    body_xml = Envelope.element("dmID", message_id)

    case Client.call(Config.info_url(), "GetDeliveryInfo", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, parse_delivery_info(doc)}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_message_envelope(String.t()) :: {:ok, Message.t()} | {:error, term()}
  def get_message_envelope(message_id) do
    body_xml = Envelope.element("dmID", message_id)

    case Client.call(Config.info_url(), "MessageEnvelopeDownload", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, parse_message_envelope(doc)}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_message_author(String.t()) :: {:ok, map()} | {:error, term()}
  def get_message_author(message_id) do
    body_xml = Envelope.element("dmID", message_id)

    case Client.call(Config.info_url(), "GetMessageAuthor2", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, %{type: Parser.extract_local(doc, "userType"), name: Parser.extract_local(doc, "authorName")}}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private - shared

  defp list_messages(operation, opts) do
    body_xml = build_list_body(opts)

    case Client.call(Config.info_url(), operation, body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, parse_message_list(doc)}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private - Body building

  defp build_create_message_body(recipient_id, subject, attachments, opts) do
    envelope_xml =
      [
        Envelope.element("dbIDRecipient", recipient_id),
        Envelope.element("dmAnnotation", subject),
        Envelope.element("dmToHands", Keyword.get(opts, :to_hands)),
        build_bool_element("dmPersonalDelivery", Keyword.get(opts, :personal_delivery)),
        Envelope.element("dmSenderOrgUnitNum", Keyword.get(opts, :org_unit_num)),
        Envelope.element("dmSenderOrgUnit", Keyword.get(opts, :org_unit)),
        Envelope.element("dmSenderRefNumber", Keyword.get(opts, :sender_ident)),
        Envelope.element("dmRecipientRefNumber", Keyword.get(opts, :recipient_ident))
      ]
      |> Enum.reject(&(&1 == ""))
      |> Enum.join()

    files_xml =
      attachments
      |> Enum.map(&build_attachment_xml/1)
      |> Enum.join()

    "<isds:dmEnvelope>#{envelope_xml}</isds:dmEnvelope><isds:dmFiles>#{files_xml}</isds:dmFiles>"
  end

  defp build_attachment_xml(%Attachment{} = att) do
    encoded = att.encoded_content || Base.encode64(att.content || "")

    "<isds:dmFile dmMimeType=\"#{Envelope.xml_escape(att.mime_type)}\" " <>
      "dmFileDescr=\"#{Envelope.xml_escape(att.filename)}\" " <>
      "dmFileMetaType=\"#{Envelope.xml_escape(att.meta_type)}\" " <>
      "dmEncodedContent=\"#{encoded}\"/>"
  end

  defp build_bool_element(_name, nil), do: ""
  defp build_bool_element(name, true), do: Envelope.element(name, "1")
  defp build_bool_element(name, false), do: Envelope.element(name, "0")

  defp build_list_body(opts) do
    from_dt = Keyword.get(opts, :from) || DateTime.utc_now() |> DateTime.add(-30, :day)
    to_dt = Keyword.get(opts, :to) || DateTime.utc_now()

    [
      Envelope.element("dmFromTime", DateTime.to_iso8601(from_dt)),
      Envelope.element("dmToTime", DateTime.to_iso8601(to_dt)),
      Envelope.element("dmRecipientOrgUnitNum", Keyword.get(opts, :org_unit_num)),
      Envelope.element("dmStatusFilter", Keyword.get(opts, :status_filter, -1)),
      Envelope.element("dmOffset", Keyword.get(opts, :offset, 1)),
      Envelope.element("dmLimit", Keyword.get(opts, :limit, 100))
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join()
  end

  # Private - Response parsing (namespace-agnostic using local-name())

  defp parse_message_list(doc) do
    doc
    |> xpath(~x"//*[local-name()='dmRecord']"le)
    |> Enum.map(&parse_message_record/1)
  end

  defp parse_message_record(node) do
    %Message{
      id: local_text(node, "dmID"),
      sender_id: local_text(node, "dbIDSender"),
      sender_name: local_text(node, "dmSender"),
      sender_address: local_text(node, "dmSenderAddress"),
      sender_type: local_text(node, "dmSenderType"),
      recipient_id: local_text(node, "dbIDRecipient"),
      recipient_name: local_text(node, "dmRecipient"),
      recipient_address: local_text(node, "dmRecipientAddress"),
      subject: local_text(node, "dmAnnotation"),
      to_hands: local_text(node, "dmToHands") |> nilify(),
      personal_delivery: local_text(node, "dmPersonalDelivery") == "1",
      status: parse_int(local_text(node, "dmMessageStatus")),
      sent_at: parse_dt(local_text(node, "dmAcceptanceTime")),
      delivered_at: parse_dt(local_text(node, "dmDeliveryTime")),
      size: parse_int(local_text(node, "dmAttachmentSize"))
    }
  end

  defp parse_full_message(doc) do
    envelope = parse_message_envelope(doc)

    attachments =
      doc
      |> xpath(~x"//*[local-name()='dmFile']"le)
      |> Enum.map(fn node ->
        # Production ISDS returns dmEncodedContent as child element, not attribute
        encoded =
          case xpath(node, ~x"./@dmEncodedContent"os) do
            "" -> local_text(node, "dmEncodedContent")
            attr -> attr
          end

        %Attachment{
          filename: xpath(node, ~x"./@dmFileDescr"os),
          mime_type: xpath(node, ~x"./@dmMimeType"os),
          meta_type: xpath(node, ~x"./@dmFileMetaType"os),
          encoded_content: encoded
        }
      end)

    %{envelope | attachments: attachments}
  end

  defp parse_message_envelope(doc) do
    %Message{
      id: Parser.extract_local(doc, "dmID"),
      sender_id: Parser.extract_local(doc, "dbIDSender"),
      sender_name: Parser.extract_local(doc, "dmSender"),
      sender_address: Parser.extract_local(doc, "dmSenderAddress"),
      recipient_id: Parser.extract_local(doc, "dbIDRecipient"),
      recipient_name: Parser.extract_local(doc, "dmRecipient"),
      subject: Parser.extract_local(doc, "dmAnnotation"),
      to_hands: Parser.extract_local(doc, "dmToHands") |> nilify(),
      personal_delivery: Parser.extract_local(doc, "dmPersonalDelivery") == "1",
      status: parse_int(Parser.extract_local(doc, "dmMessageStatus")),
      sent_at: parse_dt(Parser.extract_local(doc, "dmAcceptanceTime")),
      delivered_at: parse_dt(Parser.extract_local(doc, "dmDeliveryTime"))
    }
  end

  defp parse_delivery_info(doc) do
    events =
      doc
      |> xpath(~x"//*[local-name()='dmEvent']"le)
      |> Enum.map(fn node ->
        %{
          time: parse_dt(local_text(node, "dmEventTime")),
          description: local_text(node, "dmEventDescr")
        }
      end)

    %DeliveryInfo{
      message_id: Parser.extract_local(doc, "dmID"),
      recipient_id: Parser.extract_local(doc, "dbIDRecipient"),
      status: parse_int(Parser.extract_local(doc, "dmMessageStatus")),
      hash: Parser.extract_local(doc, "dmHash"),
      events: events
    }
  end

  # Helpers

  defp local_text(node, name) do
    node |> xpath(sigil_x("./*[local-name()='#{name}']/text()", ~c"s"))
  end

  defp nilify(""), do: nil
  defp nilify(val), do: val

  defp parse_int(""), do: nil
  defp parse_int(nil), do: nil
  defp parse_int(str) when is_binary(str) do
    case Integer.parse(str) do
      {int, _} -> int
      :error -> nil
    end
  end

  defp parse_dt(""), do: nil
  defp parse_dt(nil), do: nil
  defp parse_dt(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      {:error, _} -> nil
    end
  end
end
