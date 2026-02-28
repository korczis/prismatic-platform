# 🦅 Hawkeye Tracking System - Complete Testing Guide for Beginners

**This guide is written for someone with ZERO programming experience. Just follow each step exactly as shown.**

---

## 📌 What This Guide Helps You Do

You'll learn how to:
- Add visitor tracking to your Lovable website
- Test that tracking is working correctly
- Fix common problems

**What is visitor tracking?** It's like a visitor counter that tells you who visits your website, when they visit, and what pages they look at - similar to Google Analytics but simpler.

---

## 🚀 Part 1: The Tracking Code (Just Copy This!)

### Step 1: Copy This ENTIRE Code Block

**IMPORTANT:** Copy everything between the START and END comments below. Don't change anything!

```html
<!-- START HAWKEYE TRACKING CODE - COPY EVERYTHING FROM HERE -->
<script>
(function() {
    // Hawkeye Visitor Tracking v1.0
    var HAWKEYE_ENDPOINT = 'http://localhost:4001/api/v1/visitor-intelligence/beacon';
    var HAWKEYE_KEY = '***REMOVED***';

    function generateVisitorId() {
        var stored = localStorage.getItem('hawkeye_visitor_id');
        if (stored) return stored;
        var newId = 'visitor_' + Math.random().toString(36).substr(2, 9) + '_' + Date.now();
        localStorage.setItem('hawkeye_visitor_id', newId);
        return newId;
    }

    function generateSessionId() {
        var stored = sessionStorage.getItem('hawkeye_session_id');
        if (stored) return stored;
        var newId = 'session_' + Math.random().toString(36).substr(2, 9) + '_' + Date.now();
        sessionStorage.setItem('hawkeye_session_id', newId);
        return newId;
    }

    function trackPageView() {
        try {
            var data = {
                visitor_id: generateVisitorId(),
                session_id: generateSessionId(),
                page_url: window.location.href,
                page_title: document.title || 'Untitled Page',
                referrer: document.referrer || 'direct',
                timestamp: new Date().toISOString(),
                user_agent: navigator.userAgent,
                screen_width: window.screen.width,
                screen_height: window.screen.height,
                viewport_width: window.innerWidth,
                viewport_height: window.innerHeight,
                language: navigator.language || 'en',
                platform: navigator.platform || 'unknown'
            };

            console.log('🦅 Hawkeye: Tracking page view...', data.page_url);

            fetch(HAWKEYE_ENDPOINT, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                    'X-Hawkeye-Key': HAWKEYE_KEY
                },
                body: JSON.stringify(data)
            })
            .then(function(response) {
                if (response.ok) {
                    console.log('✅ Hawkeye: Page view tracked successfully!');
                } else {
                    console.error('❌ Hawkeye: Tracking failed with status:', response.status);
                }
            })
            .catch(function(error) {
                console.error('❌ Hawkeye: Network error:', error.message);
            });
        } catch (error) {
            console.error('❌ Hawkeye: Tracking error:', error.message);
        }
    }

    // Track when page loads
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', trackPageView);
    } else {
        trackPageView();
    }

    // Track when user navigates (for single-page apps)
    var lastUrl = window.location.href;
    setInterval(function() {
        if (window.location.href !== lastUrl) {
            lastUrl = window.location.href;
            trackPageView();
        }
    }, 1000);

    // Make tracking function available globally for testing
    window.hawkeyeTest = function() {
        console.log('🧪 Hawkeye: Running manual test...');
        trackPageView();
    };

    console.log('🦅 Hawkeye: Tracking initialized! Use hawkeyeTest() to test manually.');
})();
</script>
<!-- END HAWKEYE TRACKING CODE - COPY EVERYTHING UNTIL HERE -->
```

---

## 📝 Part 2: Adding Code to Your Lovable Website

### For Lovable.dev Users:

1. **Open your Lovable project**
   - Go to lovable.dev
   - Open your website project

2. **Find the HTML/Head section**
   - Look for "Settings" or "Project Settings" in the menu
   - Find "Custom Code" or "Head Tags" or "HTML Head"
   - If you can't find it, look for an "Advanced" section

3. **Paste the tracking code**
   - Click in the code box
   - Press Ctrl+V (Windows) or Cmd+V (Mac) to paste
   - The code you copied should appear

4. **Save your changes**
   - Look for a "Save" or "Apply" button
   - Click it
   - You might see a "Publish" button - click that too

### Alternative Method (If Above Doesn't Work):

1. **Find your main HTML file**
   - Look for files named: `index.html`, `app.html`, or `main.html`
   - Open the file

2. **Find the `</head>` tag**
   - Press Ctrl+F (Windows) or Cmd+F (Mac)
   - Type: `</head>`
   - Press Enter

3. **Paste the code BEFORE `</head>`**
   - Click right before `</head>`
   - Press Enter to make a new line
   - Paste the tracking code
   - Save the file

---

## 🧪 Part 3: Three Ways to Test (Choose ANY One)

### Method 1: Browser Console Test (EASIEST) 🌟

1. **Open your website** in Chrome or Firefox

2. **Open the Console**
   - Right-click anywhere on your website
   - Click "Inspect" or "Inspect Element"
   - Click the "Console" tab at the top

3. **Type this test command**
   ```
   hawkeyeTest()
   ```
   - Type it exactly as shown
   - Press Enter

4. **Check the results**

   **✅ SUCCESS looks like:**
   ```
   🦅 Hawkeye: Tracking page view... https://yoursite.com
   ✅ Hawkeye: Page view tracked successfully!
   ```

   **❌ FAILURE looks like:**
   ```
   ❌ Hawkeye: Network error: Failed to fetch
   ```
   OR
   ```
   ❌ Hawkeye: Tracking failed with status: 404
   ```

### Method 2: Network Tab Test (VISUAL) 👁️

1. **Open your website** in Chrome or Firefox

2. **Open Developer Tools**
   - Right-click → "Inspect"
   - Click "Network" tab

3. **Filter for Hawkeye**
   - In the filter box, type: `beacon`
   - Refresh your page (Press F5)

4. **Look for the tracking request**
   - You should see a line that says `beacon`
   - Status should be `200` (green) = SUCCESS
   - Status `404` or red = FAILURE

### Method 3: Terminal Test (ADVANCED) 💻

**Only if you know how to use Terminal/Command Prompt:**

1. **Open Terminal** (Mac) or **Command Prompt** (Windows)

2. **Copy and paste this entire command:**
   ```bash
   curl -X POST http://localhost:4001/api/v1/visitor-intelligence/beacon \
     -H "Content-Type: application/json" \
     -H "X-Hawkeye-Key: ***REMOVED***" \
     -d '{"visitor_id":"test123","session_id":"sess456","page_url":"http://test.com","page_title":"Test Page","timestamp":"2025-12-29T10:00:00Z"}'
   ```

3. **Press Enter**

4. **Check result:**
   - See `{"status":"success"}` = WORKING ✅
   - See `error` or no response = NOT WORKING ❌

---

## 🔧 Part 4: Fixing Common Problems

### Problem 1: "Network error: Failed to fetch"

**This means:** Your computer can't connect to the Hawkeye server.

**Fix:**
1. Make sure the Hawkeye server is running
2. Check the URL in the code is correct: `http://localhost:4001`
3. If using a different server, change `localhost:4001` to your server address

### Problem 2: "Tracking failed with status: 404"

**This means:** The server is running but can't find the tracking endpoint.

**Fix:**
1. Check the endpoint URL is exactly: `/api/v1/visitor-intelligence/beacon`
2. Make sure you're using the right server address

### Problem 3: "Tracking failed with status: 401"

**This means:** Wrong API key.

**Fix:**
1. Check the `HAWKEYE_KEY` in the code
2. Make sure it matches what your server expects
3. Default test key is: `***REMOVED***`

### Problem 4: Nothing happens at all

**This means:** The tracking code isn't loading.

**Fix:**
1. Make sure you pasted the ENTIRE code (including `<script>` tags)
2. Check it's placed before `</head>` or before `</body>`
3. Clear your browser cache: Press Ctrl+Shift+Delete → Clear Cache → Refresh

### Problem 5: "hawkeyeTest is not defined"

**This means:** The tracking script hasn't loaded yet.

**Fix:**
1. Wait 5 seconds after page loads
2. Refresh the page (F5)
3. Try the test command again

---

## ✅ Part 5: Final Testing Checklist

Copy this checklist and check off each item:

```
SETUP CHECKLIST:
□ Copied the ENTIRE tracking code (including <script> tags)
□ Pasted code into Lovable or HTML file
□ Saved/Published changes
□ Opened website in browser

TESTING CHECKLIST:
□ Opened browser console (F12 → Console)
□ Typed hawkeyeTest() and pressed Enter
□ Saw "✅ Page view tracked successfully" message
   OR
□ Saw an error message (check Part 4 for fixes)

VERIFICATION:
□ Refreshed page
□ Checked console for "Tracking initialized" message
□ Saw automatic tracking happen on page load

SUCCESS INDICATORS:
□ Green "200" status in Network tab
□ "✅" success messages in console
□ No red error messages
```

---

## 📞 Getting Help

If nothing works after trying everything above:

1. **Take a screenshot** of:
   - Your browser console (showing any errors)
   - Your Network tab
   - The code you pasted

2. **Write down:**
   - Which step you got stuck on
   - Exact error message you see
   - What you expected vs what happened

3. **Share this information** when asking for help

---

## 🎉 Success! What's Next?

Once tracking is working, you'll see:
- ✅ Green success messages in console
- ✅ Page views being recorded
- ✅ Visitor IDs being generated

Your website is now tracking visitors! Each visit will be recorded with:
- When they visited
- What pages they viewed
- How long they stayed
- Where they came from

---

## 💡 Quick Tips

1. **Test in Incognito/Private mode** to simulate new visitors
2. **Clear cookies** to reset your visitor ID
3. **Use different browsers** to test multiple visitors
4. **Check console regularly** for any errors

---

**Remember:** You don't need to understand how the code works. Just follow the steps exactly as shown, and tracking will work!

**Good luck! You've got this! 🚀**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
