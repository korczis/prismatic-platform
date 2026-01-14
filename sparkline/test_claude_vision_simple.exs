#!/usr/bin/env elixir

# Simple test of Claude vision API

Mix.install([
  {:jason, "~> 1.4"}
])

api_key = System.get_env("ANTHROPIC_API_KEY")

if !api_key do
  IO.puts("❌ ANTHROPIC_API_KEY not set!")
  System.halt(1)
end

IO.puts("🔍 Testing Claude Vision API...")
IO.puts("✅ API Key: #{String.slice(api_key, 0..20)}...")

# Simple HTTP request to Claude API
url = "https://api.anthropic.com/v1/messages"

# Use a small public test image
image_url =
  "https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/PNG_transparency_demonstration_1.png/240px-PNG_transparency_demonstration_1.png"

# Fetch image data
{image_data, 0} = System.cmd("curl", ["-s", image_url])
image_base64 = Base.encode64(image_data)

body =
  Jason.encode!(%{
    "model" => "claude-3-haiku-20240307",
    "max_tokens" => 200,
    "messages" => [
      %{
        "role" => "user",
        "content" => [
          %{
            "type" => "image",
            "source" => %{
              "type" => "base64",
              "media_type" => "image/png",
              "data" => image_base64
            }
          },
          %{
            "type" => "text",
            "text" => "What do you see in this image? Describe it briefly."
          }
        ]
      }
    ]
  })

# Make API request
result =
  System.cmd("curl", [
    "-s",
    "-X",
    "POST",
    "-H",
    "Content-Type: application/json",
    "-H",
    "x-api-key: #{api_key}",
    "-H",
    "anthropic-version: 2023-06-01",
    "-d",
    body,
    url
  ])

case result do
  {response, 0} ->
    case Jason.decode(response) do
      {:ok, json} ->
        if error = json["error"] do
          IO.puts("\n❌ API Error:")
          IO.puts("Type: #{error["type"]}")
          IO.puts("Message: #{error["message"]}")
        else
          IO.puts("\n✅ SUCCESS! Claude Vision API Response:")
          content = get_in(json, ["content", Access.at(0), "text"])
          IO.puts(content || "No text content")
          IO.puts("\nModel: #{json["model"]}")
          IO.puts("Usage: #{inspect(json["usage"])}")
        end

      {:error, _} ->
        IO.puts("\n❌ Invalid JSON response:")
        IO.puts(response)
    end

  {error, _} ->
    IO.puts("\n❌ API Request failed:")
    IO.puts(error)
end

IO.puts("\n🏁 Test complete")
