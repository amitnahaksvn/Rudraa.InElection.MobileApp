#!/bin/sh
# Writes the Pulse page's record to the news database. Run upload.sh first.
# Needs the NewsCosmos connection string; it is asked for, not stored.
cd "$(dirname "$0")" || exit 1
if [ -z "$NEWS_CONNECTION_STRING" ]; then
  printf 'NewsCosmos connection string: '
  stty -echo
  read -r NEWS_CONNECTION_STRING
  stty echo
  echo
fi
mongosh "$NEWS_CONNECTION_STRING" --quiet --file seed.js
