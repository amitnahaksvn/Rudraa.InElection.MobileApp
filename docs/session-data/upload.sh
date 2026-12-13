#!/bin/sh
# Uploads the session files (and their images) to Supabase storage.
# Needs the project's service_role key; it is asked for, not stored.
cd "$(dirname "$0")" || exit 1
if [ -z "$SUPABASE_SERVICE_KEY" ]; then
  printf 'Supabase service_role key: '
  stty -echo
  read -r SUPABASE_SERVICE_KEY
  stty echo
  echo
fi
base="https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/images/SessionData"
put() { # file, path, content-type
  curl -sS --fail-with-body -X POST "$base/$2" \
    -H "apikey: $SUPABASE_SERVICE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" \
    -H 'x-upsert: true' -H "Content-Type: $3" -H 'cache-control: max-age=60' \
    --data-binary "@$1" || { echo " <- $1 failed"; exit 1; }
  echo " <- $2"
}
for f in images/*.jpg; do [ -e "$f" ] && put "$f" "$f" image/jpeg; done
for f in *.json; do put "$f" "$f" application/json; done
