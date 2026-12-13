#!/bin/sh
# Uploads the Major Events records the page reads from storage.
# Needs the Supabase project's service_role key; it is asked for, not stored.
cd "$(dirname "$0")" || exit 1
if [ -z "$SUPABASE_SERVICE_KEY" ]; then
  printf 'Supabase service_role key: '
  stty -echo
  read -r SUPABASE_SERVICE_KEY
  stty echo
  echo
fi
curl -sS --fail-with-body -X POST \
  "https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/images/MajorEvents/events.json" \
  -H "apikey: $SUPABASE_SERVICE_KEY" \
  -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" \
  -H 'x-upsert: true' \
  -H 'Content-Type: application/json' \
  -H 'cache-control: max-age=60' \
  --data-binary "@events.json" || { echo " <- events.json failed"; exit 1; }
echo " <- events.json"
