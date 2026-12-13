#!/bin/sh
# Replaces the live election files the app reads with the ones in this folder.
# Needs the Supabase project's service_role key; it is asked for, not stored.
cd "$(dirname "$0")" || exit 1
if [ -z "$SUPABASE_SERVICE_KEY" ]; then
  printf 'Supabase service_role key: '
  stty -echo
  read -r SUPABASE_SERVICE_KEY
  stty echo
  echo
fi
# The pictures the files point to: party marks, pollster logos, state photos.
# Upload these first on a new setup, or the files' marks show as initials.
for file in ../election-assets/*.png; do
  name=$(basename "$file")
  curl -sS --fail-with-body -X POST \
    "https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/images/ElectionAssets/$name" \
    -H "apikey: $SUPABASE_SERVICE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" \
    -H 'x-upsert: true' \
    -H 'Content-Type: image/png' \
    -H 'cache-control: max-age=86400' \
    --data-binary "@$file" || { echo " <- $name failed"; exit 1; }
  echo " <- $name"
done

for file in *.json; do
  curl -sS --fail-with-body -X POST \
    "https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/images/ElectionResults/$file" \
    -H "apikey: $SUPABASE_SERVICE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" \
    -H 'x-upsert: true' \
    -H 'Content-Type: application/json' \
    -H 'cache-control: max-age=60' \
    --data-binary "@$file" || { echo " <- $file failed"; exit 1; }
  echo " <- $file"
done
