# Swagger API Testing Guide - Sparkline CORE

**Version**: 1.0
**Last Updated**: 2026-01-01
**Purpose**: Step-by-step guide for testing the Sparkline CORE API via Swagger UI

---

## Quick Start - Test in 30 Seconds

### 1. Start the Server

```bash
cd sparkline
mix phx.server
```

Wait until you see:
```
[info] Access SparklineWeb.Endpoint at http://localhost:4000
```

### 2. Open Swagger UI

Open your web browser and go to:
```
http://localhost:4000/api/swaggerui
```

You should see the **Swagger UI** interface with "Sparkline CORE Testing API" at the top.

### 3. Find the Analyze Endpoint

Look for the green **POST** button labeled:
```
POST /api/sparkline/v1/analyze
Analyze content using Sparkline CORE engine
```

Click on it to expand.

### 4. Click "Try it out"

Click the **"Try it out"** button on the right side.

### 5. Copy & Paste This EXACT Request

Delete whatever is in the Request Body box and paste this EXACTLY:

```json
{
  "content": "Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement. Built with cutting-edge machine learning algorithms that analyze millions of viral posts to predict what resonates with your audience.",
  "platform": "x",
  "timing": "evening"
}
```

### 6. Click Execute

Click the blue **"Execute"** button.

### 7. Wait for Response

The API takes about **8-10 seconds** to process. You'll see a loading spinner.

---

## What Success Looks Like

### Good Response (200 OK)

You should see **"200"** in green at the top of the response section.

The response body should look like this:

```json
{
  "meta": {
    "engine_version": "1.1.0",
    "request_id": "sparkline_abc123def456",
    "deterministic": true,
    "timestamp": "2026-01-01T12:34:56Z",
    "processing_time_ms": 8234,
    "deterministic_seed": 12345
  },
  "analysis": {
    "score": 72.5,
    "confidence": 0.75,
    "uncertainty": 0.25,
    "decision": "post",
    "decision_label": "Post with confidence",
    "epistemic_status": "moderate_confidence"
  },
  "platform_intelligence": {
    "platform": "x",
    "optimal_platform": "linkedin",
    "decision_gates_available": true,
    "platform_gates_mode": "real",
    "decision_gates": {
      "relevance": {"passed": true, "score": 0.9},
      "quality": {"passed": true, "score": 0.85}
    },
    "decision_gates_summary": {
      "gates_passed": 3,
      "total_gates": 5,
      "pass_rate": 0.6
    },
    "cross_posting_strategy": {
      "primary": "linkedin",
      "secondary": "x",
      "tertiary": null,
      "timing": {"linkedin": "morning", "x": "evening"},
      "adaptations_needed": true,
      "reasoning": "Professional content performs best on LinkedIn"
    }
  },
  "counterfactuals": [
    {
      "change": "Add specific metrics",
      "delta": 12.5,
      "explanation": "Data-driven posts perform better",
      "confidence": 0.75
    }
  ],
  "explanations": {
    "why": ["Strong hook", "Clear value proposition"],
    "assumptions": ["Target audience is tech professionals"],
    "limits": ["Limited historical data for new trends"]
  },
  "debug_available": true
}
```

### Key Fields to Check

1. **decision**: Should be one of: `"post"`, `"revise_content"`, or `"do_not_post"`
2. **score**: Number between 0-100 (higher is better)
3. **confidence**: Number between 0-1 (higher is more confident)
4. **optimal_platform**: Which platform is best for this content
5. **processing_time_ms**: Should be around 7000-9000 (7-9 seconds)

---

## More Test Examples

### Example 1: Short Tweet

```json
{
  "content": "AI is changing everything",
  "platform": "x"
}
```

Expected: Lower score, might get `"revise_content"` decision

### Example 2: LinkedIn Professional Post

```json
{
  "content": "After 5 years leading digital transformation initiatives at Fortune 500 companies, here are the 3 critical mistakes I see leaders make: 1) Starting with technology instead of people, 2) Ignoring change management, 3) Not measuring ROI properly. The companies that succeed focus on culture first, technology second.",
  "platform": "linkedin",
  "timing": "morning"
}
```

Expected: High score, `"post"` decision, LinkedIn as optimal platform

### Example 3: Instagram Caption

```json
{
  "content": "Morning vibes ☕ Living my best life! #blessed #morningmotivation #coffeelover #goodvibes",
  "platform": "instagram"
}
```

Expected: Platform-specific analysis, Instagram optimization suggestions

### Example 4: Minimal Request (Only Required Field)

```json
{
  "content": "This is a test post"
}
```

Expected: Uses defaults (platform: "x", timing: current hour)

---

## Error Codes Explained

### 400 Bad Request

**What you'll see:**
```json
{
  "error": {
    "code": "invalid_content",
    "message": "Content field is required and must be a non-empty string",
    "details": "Provide content text between 1 and 10,000 characters"
  }
}
```

**Why it happens:**
- Content is missing
- Content is empty (`""`)
- Content is too long (>10,000 characters)
- Content is not a string (like a number or boolean)

**How to fix:**
- Make sure you have `"content": "your text here"`
- Make sure the text isn't empty
- Keep it under 10,000 characters

### 422 Unprocessable Entity

**What you'll see:**
```json
{
  "error": {
    "code": "invalid_platform",
    "message": "Platform must be one of: linkedin, x, instagram, tiktok, facebook, threads",
    "details": "Use a supported social media platform identifier"
  }
}
```

**Why it happens:**
- Platform name is wrong (like "twitter" instead of "x")
- Typo in platform name

**How to fix:**
- Use exactly one of: `"linkedin"`, `"x"`, `"instagram"`, `"tiktok"`, `"facebook"`, `"threads"`
- Or leave it out to use default ("x")
- Note: `"threads"` is accepted for backward compatibility but maps to `"facebook"`

### 500 Internal Server Error

**What you'll see:**
```json
{
  "error": {
    "code": "analysis_failed",
    "message": "Analysis engine encountered an error",
    "details": "Check request format and try again"
  }
}
```

**Why it happens:**
- Server problem (not your fault!)
- API keys might be missing (if vision features enabled)

**What to do:**
1. Try the exact same request again
2. If it fails 3 times, report the bug
3. Include screenshot of your request and response

---

## Taking Screenshots for Bug Reports

### What to Screenshot

1. **The Request Section:**
   - Shows what you sent
   - Include the entire Request Body

2. **The Response Section:**
   - Shows what came back
   - Include the response code (200, 400, etc.)
   - Include the entire response body

3. **The Server URL:**
   - Show the URL bar (http://localhost:4000/api/swaggerui)

### How to Take Good Screenshots

**On Mac:**
- Press `Cmd + Shift + 4`
- Drag to select the area
- Screenshots save to Desktop

**On Windows:**
- Press `Windows + Shift + S`
- Drag to select the area
- Paste into your report

**On Chrome/Firefox:**
- Right-click → "Take Screenshot"
- Select "Save visible" or select area

### What to Copy as Text

Always copy these as TEXT (not screenshot):

1. **Request ID** from response (e.g., `"sparkline_abc123def456"`)
2. **Exact error message** if there is one
3. **The exact JSON request** you sent

---

## Common Problems & Solutions

### Problem: "Connection Refused" or Can't Load Page

**Solution:**
1. Make sure server is running (`mix phx.server`)
2. Check you're using port 4000, not 4002
3. Try: http://localhost:4000/api/swaggerui (not https)

### Problem: Response Takes Forever (>30 seconds)

**Solution:**
1. Check server console for errors
2. Try a shorter content string
3. Restart the server (`Ctrl+C` twice, then `mix phx.server`)

### Problem: Always Getting Same Response

**Solution:**
- This is normal! The API uses deterministic seeding for testing
- Each unique content gets consistent results
- Change the content to get different results

### Problem: "Try it out" Button Disabled

**Solution:**
1. Refresh the page
2. Clear browser cache (`Cmd+Shift+R` on Mac, `Ctrl+Shift+R` on Windows)
3. Try different browser

---

## Testing Checklist

Use this checklist to verify the API is working:

- [ ] Server starts without errors
- [ ] Swagger UI loads at http://localhost:4000/api/swaggerui
- [ ] "Try it out" button works
- [ ] Basic request returns 200 OK
- [ ] Response has all required fields (meta, analysis, platform_intelligence, etc.)
- [ ] Processing time is 7-9 seconds
- [ ] Decision field has valid value ("post", "revise_content", or "do_not_post")
- [ ] Score is between 0-100
- [ ] Request ID is unique for each request

---

## Advanced Testing

### Testing Different Platforms

Test each platform with appropriate content:

**LinkedIn:**
```json
{
  "content": "Three lessons from building a $10M ARR SaaS company",
  "platform": "linkedin"
}
```

**X (Twitter):**
```json
{
  "content": "Hot take: Most AI companies are just ChatGPT wrappers",
  "platform": "x"
}
```

**Instagram:**
```json
{
  "content": "New product launch! Swipe up for 30% off",
  "platform": "instagram"
}
```

**TikTok:**
```json
{
  "content": "POV: You're a developer debugging production at 3am",
  "platform": "tiktok"
}
```

### Testing Edge Cases

**Empty Platform (Uses Default):**
```json
{
  "content": "Test content here"
}
```

**Maximum Length Content:**
```json
{
  "content": "[paste a 9,999 character string here]"
}
```

**Special Characters:**
```json
{
  "content": "Testing émojis 🚀 and special chars: @#$%^&*()"
}
```

---

## Getting Help

### If Something Doesn't Work

1. **First:** Try the exact example from "Quick Start" section
2. **Second:** Check "Common Problems & Solutions"
3. **Third:** Take screenshots as described above
4. **Fourth:** Note the exact time the error happened

### Information to Include in Bug Reports

```
Date/Time: [When it happened]
Request ID: [From the response]
What I Did: [Step by step]
What I Expected: [What should have happened]
What Actually Happened: [What went wrong]
Screenshots: [Attached]
Request JSON: [Exact JSON you used]
Response: [Copy the full response]
```

---

## Summary - Quick Reference

**URL:** `http://localhost:4000/api/swaggerui`

**Endpoint:** `POST /api/sparkline/v1/analyze`

**Minimal Working Request:**
```json
{
  "content": "Your content here"
}
```

**Full Request:**
```json
{
  "content": "Your content here",
  "platform": "x",
  "timing": "evening"
}
```

**Valid Platforms:** `"linkedin"`, `"x"`, `"instagram"`, `"tiktok"`

**Valid Timings:** `"now"`, `"morning"`, `"evening"`

**Expected Response Time:** 7-9 seconds

**Success Code:** 200

**Common Error Codes:** 400 (bad input), 500 (server error)

---

*This guide was created to make API testing accessible to everyone, regardless of technical background. If you can copy and paste, you can test this API!*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
