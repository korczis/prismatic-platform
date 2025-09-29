Mix.install([
  {:req, "~> 0.3"},
  {:floki, "~> 0.34"}
])

IO.puts("=== Testing OSINT Email Functionality via Phoenix ===")

# Test 1: Load the page and get the form
base_url = "http://localhost:4000"
email_url = "#{base_url}/osint/email"

IO.puts("Testing URL: #{email_url}")

# Get the page to extract CSRF token and form details
{:ok, response} = Req.get(email_url)
IO.puts("Page loaded successfully: #{response.status}")

# Parse HTML to find form details
{:ok, document} = Floki.parse_document(response.body)

# Find CSRF token
csrf_token = document
|> Floki.find("meta[name='csrf-token']")
|> Floki.attribute("content")
|> List.first()

IO.puts("CSRF Token: #{csrf_token}")

# Find the form
form = Floki.find(document, "form[phx-submit='start_email_analysis']")
IO.puts("Form found: #{!Enum.empty?(form)}")

# Test the form submission simulation
test_email = "korczis@gmail.com"
form_data = %{
  "email_investigation" => %{
    "target_email" => test_email,
    "operation_profile" => "comprehensive",
    "modules" => ["social_media", "reputation", "breach_databases"]
  },
  "_csrf_token" => csrf_token
}

IO.puts("Test form data: #{inspect(form_data)}")

# Try to post the form (this might not work directly due to LiveView)
IO.puts("\n=== This demonstrates the form structure ===")
IO.puts("When a user enters '#{test_email}' and submits the form:")
IO.puts("1. Form should trigger 'start_email_analysis' event")
IO.puts("2. Server should create OSINT report")
IO.puts("3. Background investigation should start")
IO.puts("4. Progress should update on the page")

IO.puts("\n=== Test Complete ===")