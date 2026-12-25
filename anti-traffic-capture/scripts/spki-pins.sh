#!/bin/sh
# Print the SPKI SHA-256 pin of every certificate a host serves, or of a PEM file.
# The same value fits Android <pin digest="SHA-256"> and iOS SPKI-SHA256-BASE64.
# usage: spki-pins.sh HOST[:PORT] | spki-pins.sh --pem FILE
set -eu

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

print_pins() { # print_pins CHAIN_FILE LABEL
  rm -f "$work"/*.pem
  awk -v dir="$work" '
    /-----BEGIN CERTIFICATE-----/ { n++; file = dir "/" n ".pem"; on = 1 }
    on { print > file }
    /-----END CERTIFICATE-----/ { on = 0; close(file) }' "$1"
  [ -f "$work/1.pem" ] || { echo 'no certificate found' >&2; exit 1; }
  printf '%s\n' "$2"
  n=1
  while [ -f "$work/$n.pem" ]; do
    cert=$work/$n.pem
    kind=leaf
    if openssl x509 -in "$cert" -noout -text | grep -q 'CA:TRUE'; then kind=CA; fi
    pin=$(openssl x509 -in "$cert" -pubkey -noout | openssl pkey -pubin -outform DER \
      | openssl dgst -sha256 -binary | openssl base64)
    printf '%s  %-4s  until %s\n    %s\n' "$pin" "$kind" \
      "$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2)" \
      "$(openssl x509 -in "$cert" -noout -subject)"
    n=$((n + 1))
  done
}

case "${1:-}" in
  ''|-h|--help) sed -n '2,4p' "$0"; exit 2 ;;
  --pem)
    [ -f "${2:-}" ] || { echo "no such PEM file: ${2:-}" >&2; exit 2; }
    print_pins "$2" "# $2"
    exit 0 ;;
  -*) echo "unknown option: $1" >&2; exit 2 ;;
esac

host=${1%%:*} port=443
case "$1" in *:*) port=${1##*:} ;; esac

connect() { # connect OUTPUT [openssl options]
  out=$1; shift
  openssl s_client -connect "$host:$port" -servername "$host" -showcerts "$@" </dev/null \
    > "$out" 2>"$work/err" || true
}

connect "$work/default"
# Pins taken through a proxy or VPN with its own CA would pin the interceptor.
if ! grep -q 'Verify return code: 0 (ok)' "$work/default"; then
  echo "chain for $host did not verify against the local trust store:" >&2
  grep -m1 'Verify return code' "$work/default" >&2 || tail -n 2 "$work/err" >&2
  echo 'refusing to print pins; check for an interception proxy or a wrong host' >&2
  exit 1
fi

# Servers may hold an ECDSA and an RSA certificate under different CAs and choose by client.
found=0
for type in ECDSA RSA; do
  connect "$work/$type" -tls1_2 -cipher "ECDHE-$type-AES128-GCM-SHA256:ECDHE-$type-AES256-GCM-SHA384"
  if grep -q 'Verify return code: 0 (ok)' "$work/$type" && grep -q 'BEGIN CERTIFICATE' "$work/$type"; then
    print_pins "$work/$type" "# $host, $type chain"
    found=1
  fi
done
[ "$found" = 1 ] || print_pins "$work/default" "# $host, default chain"
