defmodule PrismaticWeb.ContactNotifier do
  @moduledoc """
  Email notifications for contact form submissions.
  """

  import Swoosh.Email

  alias Prismatic.Contact.Inquiry

  @admin_email "admin@prismatic-platform.com"

  @doc """
  Delivers notification email when a new contact inquiry is received.
  """
  @spec new_inquiry_notification(term()) :: term()
  def new_inquiry_notification(%Inquiry{} = inquiry) do
    new()
    |> to(@admin_email)
    |> from({"Prismatic Catch", "noreply@prismatic-platform.com"})
    |> subject("New Contact Inquiry: #{inquiry.inquiry_type}")
    |> html_body(inquiry_html_body(inquiry))
    |> text_body(inquiry_text_body(inquiry))
  end

  @doc """
  Delivers confirmation email to the person who submitted the inquiry.
  """
  @spec inquiry_confirmation(term()) :: term()
  def inquiry_confirmation(%Inquiry{} = inquiry) do
    new()
    |> to({inquiry.name, inquiry.email})
    |> from({"Prismatic Catch", "noreply@prismatic-platform.com"})
    |> subject("Potvrzení přijetí vaší zprávy - Prismatic Catch")
    |> html_body(confirmation_html_body(inquiry))
    |> text_body(confirmation_text_body(inquiry))
  end

  defp inquiry_html_body(inquiry) do
    """
    <html>
      <body style="font-family: Arial, sans-serif; line-height: 1.6; color: #333;">
        <div style="max-width: 600px; margin: 0 auto; padding: 20px; background-color: #f9fafb;">
          <h2 style="color: #1e40af; border-bottom: 2px solid #1e40af; padding-bottom: 10px;">
            New Contact Inquiry
          </h2>

          <div style="background-color: white; padding: 20px; border-radius: 8px; margin-top: 20px;">
            <h3 style="color: #1f2937;">Contact Information</h3>
            <table style="width: 100%; border-collapse: collapse;">
              <tr>
                <td style="padding: 8px; font-weight: bold;">Name:</td>
                <td style="padding: 8px;">#{inquiry.name}</td>
              </tr>
              <tr>
                <td style="padding: 8px; font-weight: bold;">Email:</td>
                <td style="padding: 8px;">#{inquiry.email}</td>
              </tr>
              #{if inquiry.company, do: "<tr><td style='padding: 8px; font-weight: bold;'>Company:</td><td style='padding: 8px;'>#{inquiry.company}</td></tr>", else: ""}
              #{if inquiry.phone, do: "<tr><td style='padding: 8px; font-weight: bold;'>Phone:</td><td style='padding: 8px;'>#{inquiry.phone}</td></tr>", else: ""}
              <tr>
                <td style="padding: 8px; font-weight: bold;">Inquiry Type:</td>
                <td style="padding: 8px;"><span style="background-color: #dbeafe; color: #1e40af; padding: 4px 12px; border-radius: 4px;">#{inquiry.inquiry_type}</span></td>
              </tr>
            </table>

            <h3 style="color: #1f2937; margin-top: 30px;">Subject</h3>
            <p style="font-size: 16px; font-weight: 600;">#{inquiry.subject}</p>

            <h3 style="color: #1f2937; margin-top: 30px;">Message</h3>
            <div style="background-color: #f9fafb; padding: 15px; border-left: 4px solid #1e40af; border-radius: 4px;">
              #{String.replace(inquiry.message, "\n", "<br>")}
            </div>
          </div>

          <div style="margin-top: 20px; padding: 15px; background-color: #fef3c7; border-radius: 8px; border-left: 4px solid #f59e0b;">
            <p style="margin: 0; font-size: 14px;"><strong>Action Required:</strong> Please respond to this inquiry within 24 hours.</p>
          </div>
        </div>
      </body>
    </html>
    """
  end

  defp inquiry_text_body(inquiry) do
    """
    New Contact Inquiry

    Contact Information:
    --------------------
    Name: #{inquiry.name}
    Email: #{inquiry.email}
    #{if inquiry.company, do: "Company: #{inquiry.company}\n", else: ""}#{if inquiry.phone, do: "Phone: #{inquiry.phone}\n", else: ""}
    Inquiry Type: #{inquiry.inquiry_type}

    Subject:
    --------
    #{inquiry.subject}

    Message:
    --------
    #{inquiry.message}

    Please respond to this inquiry within 24 hours.
    """
  end

  defp confirmation_html_body(inquiry) do
    """
    <html>
      <body style="font-family: Arial, sans-serif; line-height: 1.6; color: #333;">
        <div style="max-width: 600px; margin: 0 auto; padding: 20px; background-color: #f9fafb;">
          <h2 style="color: #1e40af; border-bottom: 2px solid #1e40af; padding-bottom: 10px;">
            Děkujeme za vaši zprávu!
          </h2>

          <div style="background-color: white; padding: 20px; border-radius: 8px; margin-top: 20px;">
            <p>Dobrý den #{inquiry.name},</p>

            <p>Děkujeme za váš zájem o Prismatic Catch. Vaše zpráva byla úspěšně doručena našemu týmu.</p>

            <div style="background-color: #dbeafe; padding: 15px; border-radius: 8px; margin: 20px 0;">
              <p style="margin: 0; font-weight: 600;">Vaše zpráva:</p>
              <p style="margin: 10px 0 0 0;"><strong>Předmět:</strong> #{inquiry.subject}</p>
              <p style="margin: 10px 0 0 0;"><strong>Typ dotazu:</strong> #{format_inquiry_type(inquiry.inquiry_type)}</p>
            </div>

            <p>Ozveme se vám co nejdříve, obvykle do 24 hodin.</p>

            <p style="margin-top: 30px;">
              S pozdravem,<br>
              <strong>Tým Prismatic Catch</strong>
            </p>
          </div>

          <div style="margin-top: 20px; padding: 15px; background-color: #f3f4f6; border-radius: 8px; text-align: center;">
            <p style="margin: 0; font-size: 14px; color: #6b7280;">
              <a href="https://prismatic-platform.com" style="color: #1e40af; text-decoration: none;">Prismatic Catch</a> |
              <a href="https://prismatic-platform.com/contact" style="color: #1e40af; text-decoration: none;">Kontakt</a> |
              <a href="https://prismatic-platform.com/docs" style="color: #1e40af; text-decoration: none;">Dokumentace</a>
            </p>
          </div>
        </div>
      </body>
    </html>
    """
  end

  defp confirmation_text_body(inquiry) do
    """
    Děkujeme za vaši zprávu!

    Dobrý den #{inquiry.name},

    Děkujeme za váš zájem o Prismatic Catch. Vaše zpráva byla úspěšně doručena našemu týmu.

    Vaše zpráva:
    Předmět: #{inquiry.subject}
    Typ dotazu: #{format_inquiry_type(inquiry.inquiry_type)}

    Ozveme se vám co nejdříve, obvykle do 24 hodin.

    S pozdravem,
    Tým Prismatic Catch

    ---
    Prismatic Catch | https://prismatic-platform.com
    """
  end

  defp format_inquiry_type(type) do
    case type do
      "general" -> "Obecný dotaz"
      "enterprise" -> "Enterprise řešení"
      "demo" -> "Požadavek na demo"
      "support" -> "Technická podpora"
      "partnership" -> "Partnerství"
      "technical" -> "Technický dotaz"
      "sales" -> "Prodej"
      _ -> type
    end
  end
end
