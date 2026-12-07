#!/usr/bin/env bash
# 在 Codespaces 里预览网页版：bash tools/dev_web.sh
# 需要先在 Codespaces 的 Secrets 里设置 SUPABASE_URL 和 SUPABASE_ANON_KEY（或在终端里 export）
set -e
if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "请先设置 SUPABASE_URL 和 SUPABASE_ANON_KEY"; exit 1
fi
flutter run -d web-server --web-port 8080 --web-hostname 0.0.0.0 \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY"
