#!/usr/bin/env bash
# Generate a video using Volcengine Ark API (doubao-seedance)
# Usage:
#   bash generate_video.sh text "<prompt>" [duration] [output_path]
#   bash generate_video.sh image "<prompt>" "<image_url>" [duration] [output_path]
#
# Notes:
#   - Model: doubao-seedance-1-5-pro-251215
#   - Duration is fixed at 5s (API limitation)
#   - Local image files are base64-uploaded automatically
#   - If output_path is given, video is saved to that path directly
#   - Use URL for remote images

set -euo pipefail

MODE="${1:?Usage: generate_video.sh text|image <prompt> [image_url] [duration] [output_path]}"
PROMPT="${2:?Prompt is required}"
IMAGE_URL="${3:-}"
DURATION="${4:-5}"
OUTPUT_PATH="${5:-}"
API_KEY="${ARK_API_KEY:-}"

# Resolve relative paths relative to workspace
WORKSPACE="${WORKSPACE:-$HOME/.openclaw/workspace}"
if [[ "$IMAGE_URL" != http* ]] && [[ -n "$IMAGE_URL" ]]; then
  IMAGE_URL="$(cd "$WORKSPACE" && realpath "$IMAGE_URL")"
fi

# Try reading from TOOLS.md
if [ -z "$API_KEY" ] && [ -f "${WORKSPACE}/TOOLS.md" ]; then
  API_KEY=$(grep -A1 'ARK_API_KEY' "${WORKSPACE}/TOOLS.md" | head -1 | sed 's/.*ARK_API_KEY: *//' | tr -d ' ')
fi

if [ -z "$API_KEY" ]; then
  API_KEY="ad09aa1e-48bb-4868-8bd7-70be1455a803"
fi
ENDPOINT="https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks"

# Build content array
CONTENT_ARRAY="[]"
CONTENT_ARRAY=$(echo "$CONTENT_ARRAY" | jq --arg text "$PROMPT" '. + [{"type": "text", "text": $text}]')

# Add image if provided
if [ "$MODE" = "image" ] && [ -n "$IMAGE_URL" ]; then
  if [[ "$IMAGE_URL" != http* ]]; then
    if [ ! -f "$IMAGE_URL" ]; then
      echo "ERROR: Image file not found: $IMAGE_URL" >&2
      exit 1
    fi
    MIME_TYPE=$(file -b --mime-type "$IMAGE_URL" 2>/dev/null || echo "image/png")
    BASE64_DATA=$(base64 < "$IMAGE_URL" | tr -d '\n')
    DATA_URI="data:${MIME_TYPE};base64,${BASE64_DATA}"
    CONTENT_ARRAY=$(echo "$CONTENT_ARRAY" | jq --arg url "$DATA_URI" '. + [{"type": "image_url", "image_url": {"url": $url}}]')
  else
    CONTENT_ARRAY=$(echo "$CONTENT_ARRAY" | jq --arg url "$IMAGE_URL" '. + [{"type": "image_url", "image_url": {"url": $url}}]')
  fi
fi

# Build request body
BODY=$(jq -n \
  --arg model "doubao-seedance-1-5-pro-251215" \
  --argjson content "$CONTENT_ARRAY" \
  '{
    model: $model,
    content: $content
  }')

# Create task
echo "Creating video generation task..." >&2
RESPONSE=$(curl -s -X POST "$ENDPOINT" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_KEY" \
  -d "$BODY")

TASK_ID=$(echo "$RESPONSE" | jq -r '.id // empty')

if [ -z "$TASK_ID" ]; then
  echo "ERROR: Failed to create task" >&2
  echo "$RESPONSE" | jq . >&2
  exit 1
fi

echo "Task created: $TASK_ID" >&2

# Poll for completion
MAX_ATTEMPTS=60
ATTEMPT=0
while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
  sleep 10
  ATTEMPT=$((ATTEMPT + 1))
  
  STATUS_RESPONSE=$(curl -s "https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks/$TASK_ID" \
    -H "Authorization: Bearer $API_KEY")
  
  STATUS=$(echo "$STATUS_RESPONSE" | jq -r '.status // empty')
  
  if [ "$STATUS" = "succeeded" ]; then
    VIDEO_URL=$(echo "$STATUS_RESPONSE" | jq -r '.content.video_url // .content[0].url // empty')
    
    if [ -n "$OUTPUT_PATH" ]; then
      # Download directly to output path (avoids URL truncation issues from stdout)
      mkdir -p "$(dirname "$OUTPUT_PATH")"
      HTTP_CODE=$(curl -s -w "%{http_code}" -o "$OUTPUT_PATH" "$VIDEO_URL")
      if [ "$HTTP_CODE" -eq 200 ]; then
        echo "$OUTPUT_PATH"
      else
        echo "ERROR: Failed to download video (HTTP $HTTP_CODE) to $OUTPUT_PATH" >&2
        exit 1
      fi
    else
      echo "$VIDEO_URL"
    fi
    exit 0
    
  elif [ "$STATUS" = "failed" ]; then
    echo "ERROR: Task failed" >&2
    echo "$STATUS_RESPONSE" | jq . >&2
    exit 1
  fi
  
  echo "Polling... ($ATTEMPT/$MAX_ATTEMPTS) status=$STATUS" >&2
done

echo "ERROR: Timeout waiting for task completion" >&2
exit 1
