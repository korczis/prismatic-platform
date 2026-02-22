# Image Upload Test Guide

## Setup

1. Start the Phoenix server in dev mode:
```bash
DEV_CONSOLE_ENABLED=true iex -S mix phx.server
```

2. Navigate to: http://localhost:4000/dev/sparkline_console

## Test Scenarios

### Scenario 1: Text-Only Analysis (Baseline)
1. Register a new user or login
2. Grant 100 credits
3. Select platform: LinkedIn
4. Enter text: "The quick brown fox jumps over the lazy dog."
5. Leave image field empty
6. Click "Analyze"
7. **Expected**: Normal text analysis results

### Scenario 2: Image + Text Analysis
1. Ensure you have credits
2. Select platform: LinkedIn
3. Upload a PNG/JPG image (< 10MB)
4. Enter caption text describing the image
5. Click "Analyze"
6. **Expected**:
   - Analysis results with "(Vision Enhanced)" label
   - Vision Analysis section with:
     - Scene description
     - Truth laundering risk assessment
     - Confidence scores
     - Any warnings

### Scenario 3: Invalid File Type
1. Try uploading a .pdf or .txt file
2. **Expected**: File input should not accept the file (browser validation)

### Scenario 4: Large File (>10MB)
1. Try uploading an image larger than 10MB
2. **Expected**: Upload should be rejected or fallback to text-only analysis

### Scenario 5: Vision Analysis Failure
1. Upload a corrupted image file
2. **Expected**: Graceful fallback to text-only analysis with no crashes

## Manual Testing Commands

### Create test image (if needed):
```bash
# Create a simple test image using ImageMagick
convert -size 800x600 xc:white -pointsize 72 -draw "text 100,300 'Test Image'" test_image.png

# Create a large test image (>10MB)
convert -size 5000x5000 xc:white large_test.png
```

### Check logs for errors:
```bash
tail -f log/dev.log | grep -E "error|warning|vision|image"
```

## Validation Points

✅ Form shows file input field
✅ Form has enctype="multipart/form-data"
✅ File input accepts only image formats
✅ Upload shows file size hint (max 10MB)
✅ Text-only analysis still works (backward compatible)
✅ Image upload triggers Vision.Analyzer
✅ Vision results display in purple section
✅ Truth laundering risk shown with appropriate styling
✅ Confidence scores displayed
✅ Warnings shown if present
✅ No JavaScript errors in console
✅ Graceful error handling for invalid files
✅ Credit usage tracked correctly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
