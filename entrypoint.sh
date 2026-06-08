#!/bin/sh

set -e

if [ "$1" = "haproxy" ]; then
  shift
  set -- haproxy -W -db "$@"
fi

exec "$@"

