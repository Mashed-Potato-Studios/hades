#!/bin/sh
# Fails when code outside tests uses Blood's own cryptography or TLS. `SipKey` may stay: it only guards tables
# against flooding. Lines that are comments do not count. Code inside a string does, because `"${…}"` runs.
set -eu
cd "$(dirname "$0")/.."
found="$(grep -rnE 'std\.crypto|(^|[^A-Za-z0-9_.])tls\.[a-z]' charon pkg --include='*.blood' --exclude='*_tests.blood' \
    --exclude=package.blood --exclude=workspace.blood --exclude-dir=.blood |
    grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' | sed 's/std\.crypto\.SipKey//g' | grep -E 'std\.crypto|tls\.' || true)"
if [ -n "$found" ]; then echo "These lines use Blood's own cryptography. Use charon.crypto:"; echo "$found"; exit 1; fi
