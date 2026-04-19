---
name: volc-video-gen
description: Generate videos using Volcengine (火山引擎) Ark API with doubao-seedance model. Use when the user asks to generate or create videos via AI. Supports text-to-video and image-to-video generation. Triggers on phrases like "生成视频", "生成一段视频", "generate video", "create video", "图生视频". This is an async API - tasks are created then polled for completion.
---

# Volc Video Generation

Generate videos via Volcengine Ark API (doubao-seedance-1-5-pro).

## API Details

- **Create task**: `POST https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks`
- **Poll task**: `GET https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks/{task_id}`
- **Auth**: `Authorization: Bearer $ARK_API_KEY`
- **Model**: `doubao-seedance-1-5-pro-251215`

## Usage

### Text-to-Video

```bash
bash scripts/generate_video.sh text "<prompt>" [duration]
```

### Image-to-Video

```bash
bash scripts/generate_video.sh image "<prompt>" "<image_url>" [duration]
```

### Parameters

| Param | Default | Description |
|-------|---------|-------------|
| mode | (required) | `text` or `image` |
| prompt | (required) | Video description |
| image_url | (none) | Source image URL (required for image mode) |
| duration | `5` | Video duration in seconds (5 or 10) |

### Examples

```bash
# Text to video
bash scripts/generate_video.sh text "无人机穿越峡谷" 5

# Image to video
bash scripts/generate_video.sh image "让画面动起来" "https://example.com/image.png" 5
```

## Workflow

1. Determine mode (text-only or image-to-video)
2. Run `scripts/generate_video.sh` - it handles async polling automatically
3. Returns the video URL when complete
4. Present to user via `MEDIA:` directive

## Notes

- Video generation is **async** and takes 30s-5min depending on duration and load
- The script polls every 10s until completion
- Supports `--camerafixed`, `--watermark` flags in prompt text
