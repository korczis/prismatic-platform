# 🎨 Lovable → Sparkline Integration Code

**Ready-to-use code pro Lovable frontend**

---

## 🚀 Complete Integration Example

### React Component s Cloudinary + Sparkline

```typescript
import { useState } from 'react';

interface AnalysisResult {
  analysis: {
    epistemic_confidence: number;
    engagement_score: number;
    virality_potential: string;
    platform_fit: number;
  };
  vision?: {
    scene_description: string;
    detected_objects: string[];
    text_extracted: string;
  };
  interpretation: string;
}

export function ContentAnalyzer() {
  const [content, setContent] = useState('');
  const [imageUrl, setImageUrl] = useState('');
  const [isUploading, setIsUploading] = useState(false);
  const [isAnalyzing, setIsAnalyzing] = useState(false);
  const [result, setResult] = useState<AnalysisResult | null>(null);
  const [error, setError] = useState<string | null>(null);

  // Cloudinary config - REPLACE WITH YOUR VALUES
  const CLOUDINARY_CLOUD_NAME = 'your-cloud-name-123';
  const CLOUDINARY_UPLOAD_PRESET = 'sparkline_uploads';
  const SPARKLINE_API_URL = 'https://sparkline.fly.dev/api/sparkline/v1/analyze';

  /**
   * Step 1: Upload image to Cloudinary
   */
  const uploadToCloudinary = async (file: File): Promise<string> => {
    setIsUploading(true);
    setError(null);

    try {
      const formData = new FormData();
      formData.append('file', file);
      formData.append('upload_preset', CLOUDINARY_UPLOAD_PRESET);

      const response = await fetch(
        `https://api.cloudinary.com/v1_1/${CLOUDINARY_CLOUD_NAME}/image/upload`,
        {
          method: 'POST',
          body: formData
        }
      );

      if (!response.ok) {
        throw new Error(`Upload failed: ${response.statusText}`);
      }

      const data = await response.json();
      return data.secure_url;
    } catch (err) {
      throw new Error(`Cloudinary upload failed: ${err.message}`);
    } finally {
      setIsUploading(false);
    }
  };

  /**
   * Step 2: Analyze content with Sparkline
   */
  const analyzeContent = async () => {
    if (!content && !imageUrl) {
      setError('Please provide content or upload an image');
      return;
    }

    setIsAnalyzing(true);
    setError(null);

    try {
      const requestBody = {
        content: content || undefined,
        image_url: imageUrl || undefined,
        platform: 'instagram', // Change as needed
        interpret: true // Get LLM interpretation
      };

      const response = await fetch(SPARKLINE_API_URL, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json'
        },
        body: JSON.stringify(requestBody)
      });

      if (!response.ok) {
        const errorData = await response.json();
        throw new Error(errorData.error || `Analysis failed: ${response.statusText}`);
      }

      const data: AnalysisResult = await response.json();
      setResult(data);
    } catch (err) {
      setError(`Analysis failed: ${err.message}`);
    } finally {
      setIsAnalyzing(false);
    }
  };

  /**
   * Handle file selection
   */
  const handleFileChange = async (event: React.ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    if (!file) return;

    // Validate file type
    if (!file.type.startsWith('image/')) {
      setError('Please select an image file');
      return;
    }

    // Validate file size (10MB max)
    if (file.size > 10 * 1024 * 1024) {
      setError('Image must be smaller than 10MB');
      return;
    }

    try {
      const url = await uploadToCloudinary(file);
      setImageUrl(url);
      setError(null);
    } catch (err) {
      setError(err.message);
    }
  };

  return (
    <div className="max-w-4xl mx-auto p-6 space-y-6">
      {/* Header */}
      <div className="text-center">
        <h1 className="text-3xl font-bold text-gray-900">
          Content Analyzer
        </h1>
        <p className="mt-2 text-gray-600">
          Analyze your content with AI-powered insights
        </p>
      </div>

      {/* Input Section */}
      <div className="bg-white rounded-lg shadow-md p-6 space-y-4">
        {/* Text Input */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Content Text (Optional)
          </label>
          <textarea
            value={content}
            onChange={(e) => setContent(e.target.value)}
            placeholder="Enter your content here..."
            className="w-full px-4 py-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent"
            rows={4}
          />
        </div>

        {/* Image Upload */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Upload Image (Optional)
          </label>
          <input
            type="file"
            accept="image/*"
            onChange={handleFileChange}
            disabled={isUploading}
            className="block w-full text-sm text-gray-500
              file:mr-4 file:py-2 file:px-4
              file:rounded-lg file:border-0
              file:text-sm file:font-semibold
              file:bg-blue-50 file:text-blue-700
              hover:file:bg-blue-100
              disabled:opacity-50"
          />
          {isUploading && (
            <p className="mt-2 text-sm text-blue-600">
              Uploading to Cloudinary...
            </p>
          )}
          {imageUrl && !isUploading && (
            <div className="mt-4">
              <p className="text-sm text-green-600 mb-2">✓ Image uploaded</p>
              <img
                src={imageUrl}
                alt="Uploaded"
                className="max-w-md rounded-lg shadow-sm"
              />
            </div>
          )}
        </div>

        {/* Error Display */}
        {error && (
          <div className="p-4 bg-red-50 border border-red-200 rounded-lg">
            <p className="text-sm text-red-800">{error}</p>
          </div>
        )}

        {/* Analyze Button */}
        <button
          onClick={analyzeContent}
          disabled={isUploading || isAnalyzing || (!content && !imageUrl)}
          className="w-full py-3 px-6 bg-blue-600 text-white font-semibold rounded-lg
            hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500
            disabled:opacity-50 disabled:cursor-not-allowed
            transition-colors"
        >
          {isAnalyzing ? 'Analyzing...' : 'Analyze Content'}
        </button>
      </div>

      {/* Results Section */}
      {result && (
        <div className="bg-white rounded-lg shadow-md p-6 space-y-6">
          <h2 className="text-2xl font-bold text-gray-900">Analysis Results</h2>

          {/* Key Metrics */}
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <MetricCard
              label="Confidence"
              value={`${result.analysis.epistemic_confidence.toFixed(1)}%`}
              color="blue"
            />
            <MetricCard
              label="Engagement"
              value={`${result.analysis.engagement_score.toFixed(1)}%`}
              color="green"
            />
            <MetricCard
              label="Virality"
              value={result.analysis.virality_potential}
              color="purple"
            />
            <MetricCard
              label="Platform Fit"
              value={`${result.analysis.platform_fit.toFixed(1)}%`}
              color="orange"
            />
          </div>

          {/* Interpretation */}
          <div className="bg-gray-50 rounded-lg p-4">
            <h3 className="font-semibold text-gray-900 mb-2">
              AI Interpretation
            </h3>
            <p className="text-gray-700">{result.interpretation}</p>
          </div>

          {/* Vision Results (if image was analyzed) */}
          {result.vision && (
            <div className="border-t pt-6 space-y-4">
              <h3 className="text-xl font-semibold text-gray-900">
                Visual Analysis
              </h3>

              <div className="space-y-3">
                <div>
                  <h4 className="font-medium text-gray-700 mb-1">Scene</h4>
                  <p className="text-gray-600">{result.vision.scene_description}</p>
                </div>

                <div>
                  <h4 className="font-medium text-gray-700 mb-1">Detected Objects</h4>
                  <div className="flex flex-wrap gap-2">
                    {result.vision.detected_objects.map((obj, idx) => (
                      <span
                        key={idx}
                        className="px-3 py-1 bg-blue-100 text-blue-800 rounded-full text-sm"
                      >
                        {obj}
                      </span>
                    ))}
                  </div>
                </div>

                {result.vision.text_extracted && (
                  <div>
                    <h4 className="font-medium text-gray-700 mb-1">Extracted Text</h4>
                    <p className="text-gray-600 font-mono text-sm bg-gray-100 p-3 rounded">
                      {result.vision.text_extracted}
                    </p>
                  </div>
                )}
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

/**
 * Metric Card Component
 */
function MetricCard({
  label,
  value,
  color
}: {
  label: string;
  value: string;
  color: 'blue' | 'green' | 'purple' | 'orange';
}) {
  const colorClasses = {
    blue: 'bg-blue-50 text-blue-700',
    green: 'bg-green-50 text-green-700',
    purple: 'bg-purple-50 text-purple-700',
    orange: 'bg-orange-50 text-orange-700'
  };

  return (
    <div className={`rounded-lg p-4 ${colorClasses[color]}`}>
      <p className="text-sm font-medium opacity-80">{label}</p>
      <p className="text-2xl font-bold mt-1">{value}</p>
    </div>
  );
}
```

---

## 🎯 Simplified Version (Minimal)

Pro rychlé testování:

```typescript
export function SimpleAnalyzer() {
  const [content, setContent] = useState('');
  const [result, setResult] = useState(null);

  const analyze = async () => {
    const res = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        content,
        platform: 'instagram',
        interpret: true
      })
    });
    setResult(await res.json());
  };

  return (
    <div>
      <textarea
        value={content}
        onChange={(e) => setContent(e.target.value)}
        placeholder="Enter content..."
      />
      <button onClick={analyze}>Analyze</button>
      {result && <pre>{JSON.stringify(result, null, 2)}</pre>}
    </div>
  );
}
```

---

## 🔧 Configuration

### Environment Variables (.env.local)

```bash
# Cloudinary
NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME=your-cloud-name-123
NEXT_PUBLIC_CLOUDINARY_UPLOAD_PRESET=sparkline_uploads

# Sparkline API
NEXT_PUBLIC_SPARKLINE_API_URL=https://sparkline.fly.dev/api/sparkline/v1/analyze
```

### Using Environment Variables

```typescript
const CLOUDINARY_CLOUD_NAME = process.env.NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME;
const CLOUDINARY_UPLOAD_PRESET = process.env.NEXT_PUBLIC_CLOUDINARY_UPLOAD_PRESET;
const SPARKLINE_API_URL = process.env.NEXT_PUBLIC_SPARKLINE_API_URL;
```

---

## 📱 Complete User Flow

```
1. User opens analyzer page
   ↓
2. User enters text (optional)
   ↓
3. User selects image file (optional)
   ↓
4. Image uploads to Cloudinary
   ├─ Show progress indicator
   ├─ Validate file type/size
   └─ Display uploaded image preview
   ↓
5. User clicks "Analyze"
   ↓
6. Send request to Sparkline with:
   ├─ Content text
   └─ Cloudinary image URL
   ↓
7. Sparkline processes (~8-10 seconds)
   ├─ Fetches image from Cloudinary
   ├─ Analyzes with Claude Vision
   ├─ Runs CORE analysis
   └─ Generates LLM interpretation
   ↓
8. Display results:
   ├─ Key metrics (confidence, engagement, etc.)
   ├─ AI interpretation
   └─ Visual analysis (if image)
```

---

## ✅ Testing Checklist

- [ ] Text-only analysis works
- [ ] Image upload to Cloudinary succeeds
- [ ] Image URL displays correctly
- [ ] Combined text+image analysis works
- [ ] Error handling displays properly
- [ ] Loading states show correctly
- [ ] Results display formatted nicely
- [ ] Mobile responsive layout

---

## 🚨 Error Handling

```typescript
try {
  const response = await fetch(SPARKLINE_API_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(requestBody)
  });

  if (!response.ok) {
    const error = await response.json();
    throw new Error(error.error || 'Analysis failed');
  }

  const result = await response.json();
  return result;
} catch (error) {
  if (error.message.includes('fetch')) {
    console.error('Network error:', error);
    throw new Error('Unable to connect to Sparkline API');
  } else if (error.message.includes('timeout')) {
    console.error('Timeout error:', error);
    throw new Error('Analysis took too long. Please try again.');
  } else {
    console.error('Analysis error:', error);
    throw error;
  }
}
```

---

## 💡 Pro Tips

### 1. Show Progress

```typescript
const [progress, setProgress] = useState('');

// During analysis
setProgress('Uploading image...');
await uploadToCloudinary(file);

setProgress('Analyzing content...');
await analyzeContent();

setProgress('Generating insights...');
// Display results
```

### 2. Debounce Text Input

```typescript
import { useDebouncedCallback } from 'use-debounce';

const debouncedAnalyze = useDebouncedCallback(
  () => analyzeContent(),
  1000 // Wait 1s after user stops typing
);
```

### 3. Cache Results

```typescript
const resultCache = new Map();

const analyzeWithCache = async (content, imageUrl) => {
  const key = `${content}-${imageUrl}`;

  if (resultCache.has(key)) {
    return resultCache.get(key);
  }

  const result = await analyzeContent(content, imageUrl);
  resultCache.set(key, result);
  return result;
};
```

---

## 🎨 UI/UX Recommendations

1. **Show upload progress** - User confidence
2. **Preview uploaded image** - Visual confirmation
3. **Disable analyze during upload** - Prevent errors
4. **Display loading spinner** - Analysis takes 8-10s
5. **Format metrics nicely** - Use cards/badges
6. **Highlight key insights** - Bold important findings
7. **Mobile responsive** - Stack metrics on small screens

---

**Ready to integrate!** 🚀

Copy the code, replace Cloudinary credentials, and you're good to go.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
