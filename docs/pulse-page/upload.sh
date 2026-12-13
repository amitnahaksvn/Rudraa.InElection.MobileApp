#!/bin/sh
# Uploads the Pulse page's pictures, which the PulsePage record names
# (see seed.sh).
# Needs the Supabase project's service_role key; it is asked for, not stored.
cd "$(dirname "$0")" || exit 1
if [ -z "$SUPABASE_SERVICE_KEY" ]; then
  printf 'Supabase service_role key: '
  stty -echo
  read -r SUPABASE_SERVICE_KEY
  stty echo
  echo
fi
put() {
  curl -sS --fail-with-body -X POST \
    "https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/images/$3/$(basename "$1")" \
    -H "apikey: $SUPABASE_SERVICE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" \
    -H 'x-upsert: true' \
    -H "Content-Type: $2" \
    -H 'cache-control: max-age=60' \
    --data-binary "@$1" || { echo " <- $1 failed"; exit 1; }
  echo " <- $1"
}
for f in major-events.jpg election.jpg rbi.jpg budget.jpg; do put "$f" image/jpeg PulsePage; done
for f in incidents/*.jpg; do put "$f" image/jpeg IncidentImage; done
put globe-night.jpg image/jpeg PulsePage
