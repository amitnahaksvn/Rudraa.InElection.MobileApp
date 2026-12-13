#!/bin/sh
# Updates the war timelines and BRICS moments, and hides stray stories.
# Needs the NewsCosmos connection string; it is asked for, not stored.
cd "$(dirname "$0")" || exit 1
if [ -z "$NEWS_CONNECTION_STRING" ]; then
  printf 'NewsCosmos connection string: '
  stty -echo
  read -r NEWS_CONNECTION_STRING
  stty echo
  echo
fi
mongosh "$NEWS_CONNECTION_STRING" --quiet --file proper.js
