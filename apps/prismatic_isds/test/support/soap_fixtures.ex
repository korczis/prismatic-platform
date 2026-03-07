defmodule PrismaticIsds.Test.SoapFixtures do
  @moduledoc "XML fixtures for ISDS SOAP response testing."

  def success_envelope(operation, body) do
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"
                   xmlns:isds="http://isds.czechpoint.cz/v20">
      <soap:Body>
        <isds:#{operation}Response>
          #{body}
          <isds:dmStatus>
            <isds:dmStatusCode>0000</isds:dmStatusCode>
            <isds:dmStatusMessage>OK</isds:dmStatusMessage>
          </isds:dmStatus>
        </isds:#{operation}Response>
      </soap:Body>
    </soap:Envelope>
    """
  end

  def error_envelope(operation, code, message) do
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"
                   xmlns:isds="http://isds.czechpoint.cz/v20">
      <soap:Body>
        <isds:#{operation}Response>
          <isds:dmStatus>
            <isds:dmStatusCode>#{code}</isds:dmStatusCode>
            <isds:dmStatusMessage>#{message}</isds:dmStatusMessage>
          </isds:dmStatus>
        </isds:#{operation}Response>
      </soap:Body>
    </soap:Envelope>
    """
  end

  def soap_fault(fault_code, fault_string) do
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/">
      <soap:Body>
        <soap:Fault>
          <faultcode>#{fault_code}</faultcode>
          <faultstring>#{fault_string}</faultstring>
        </soap:Fault>
      </soap:Body>
    </soap:Envelope>
    """
  end

  def received_messages_response do
    success_envelope("GetListOfReceivedMessages", """
    <isds:dmRecords>
      <isds:dmRecord>
        <isds:dmID>1234567</isds:dmID>
        <isds:dbIDSender>abc1234</isds:dbIDSender>
        <isds:dmSender>Test Organization</isds:dmSender>
        <isds:dmSenderAddress>Prague, Czech Republic</isds:dmSenderAddress>
        <isds:dbIDRecipient>xyz7890</isds:dbIDRecipient>
        <isds:dmRecipient>My Organization</isds:dmRecipient>
        <isds:dmAnnotation>Test Subject</isds:dmAnnotation>
        <isds:dmMessageStatus>4</isds:dmMessageStatus>
        <isds:dmAcceptanceTime>2026-03-01T10:00:00Z</isds:dmAcceptanceTime>
        <isds:dmDeliveryTime>2026-03-01T10:01:00Z</isds:dmDeliveryTime>
        <isds:dmAttachmentSize>1024</isds:dmAttachmentSize>
      </isds:dmRecord>
    </isds:dmRecords>
    """)
  end

  def find_data_box_response do
    success_envelope("FindDataBox", """
    <isds:dbResults>
      <isds:dbOwnerInfo>
        <isds:dbID>abc1234</isds:dbID>
        <isds:dbType>OVM</isds:dbType>
        <isds:firmName>Ministerstvo Test</isds:firmName>
        <isds:ic>12345678</isds:ic>
        <isds:adCity>Praha</isds:adCity>
        <isds:adZipCode>11000</isds:adZipCode>
        <isds:adStreet>Testovaci 1</isds:adStreet>
        <isds:dbState>1</isds:dbState>
        <isds:dbOpenAddressing>0</isds:dbOpenAddressing>
      </isds:dbOwnerInfo>
    </isds:dbResults>
    """)
  end

  def owner_info_response do
    success_envelope("GetOwnerInfoFromLogin", """
    <isds:dbOwnerInfo>
      <isds:dbID>xyz7890</isds:dbID>
      <isds:dbType>PO</isds:dbType>
      <isds:ic>87654321</isds:ic>
      <isds:firmName>My Test Company s.r.o.</isds:firmName>
      <isds:adStreet>Hlavni 42</isds:adStreet>
      <isds:adCity>Brno</isds:adCity>
      <isds:adZipCode>60200</isds:adZipCode>
      <isds:adState>Czech Republic</isds:adState>
    </isds:dbOwnerInfo>
    """)
  end

  def create_message_response(message_id) do
    success_envelope("CreateMessage", """
    <isds:dmID>#{message_id}</isds:dmID>
    """)
  end
end
