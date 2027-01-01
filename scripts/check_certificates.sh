#!/usr/bin/env bash
# Fails when a site's certificate on GitHub Pages is wrong or close to expiry.
# It connects to GitHub's own address, not the public one, so a proxy in front
# of the domain (Cloudflare) cannot hide an expired certificate.
#
#   bash scripts/check_certificates.sh                 check both sites
#   ORIGIN=127.0.0.1:4433 CAFILE=ca.pem ... name       used by the test
set -u
ORIGIN=${ORIGIN:-185.199.108.153:443}
WARN_DAYS=${WARN_DAYS:-14}
[ "$#" -gt 0 ] || set -- ubonudonkang.com www.ubonudonkang.com practevahq.com

failed=0
for name in "$@"; do
  # "-servername" asks for this site's certificate; the verify flags check the chain and the name
  out=$(echo | timeout 30 openssl s_client -connect "$ORIGIN" -servername "$name" -verify_hostname "$name" \
        ${CAFILE:+-CAfile "$CAFILE"} 2>&1)
  cert=$(printf '%s\n' "$out" | sed -n '/BEGIN CERTIFICATE/,/END CERTIFICATE/p;/END CERTIFICATE/q')
  if [ -z "$cert" ]; then
    echo "FAIL $name: no certificate received"; failed=1; continue
  fi
  ends=$(printf '%s\n' "$cert" | openssl x509 -noout -enddate | cut -d= -f2)
  if ! printf '%s\n' "$out" | grep -q 'Verify return code: 0 (ok)'; then
    why=$(printf '%s\n' "$out" | grep -m1 'Verify return code' | sed 's/^ *//')
    echo "FAIL $name: certificate is not valid ($why; ends $ends)"; failed=1
  elif ! printf '%s\n' "$cert" | openssl x509 -noout -checkend $((WARN_DAYS * 86400)) >/dev/null; then
    echo "FAIL $name: certificate ends $ends, less than $WARN_DAYS days away"; failed=1
  else
    echo "ok   $name: certificate ends $ends"
  fi
done

if [ "$failed" -ne 0 ]; then
  echo "See 'Certificate check' in README.md for the fix."
fi
exit "$failed"
