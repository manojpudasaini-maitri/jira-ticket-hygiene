#!/usr/bin/env bash
# Shared by the hook scripts. extract_keys TEXT prints the Jira keys found in
# TEXT, upper-cased, unique, sorted and comma-separated (nothing if none).
#
# JIRA_PROJECT_KEYS="ABC,OPS" (commas or spaces) makes those keys an allowlist:
# only they match, in any case, so abc-12 in a branch name counts. Without it,
# any upper-case KEY-123 matches, minus common look-alikes such as SHA-256 or
# GPT-4. Setting JIRA_PROJECT_KEYS is recommended.

extract_keys() {
  local text=$1 found alts
  if [ -n "${JIRA_PROJECT_KEYS:-}" ]; then
    alts=$(printf '%s' "$JIRA_PROJECT_KEYS" | tr ', \t' '\n\n\n' | sed 's/[^A-Za-z0-9_]//g' | grep -v '^$' | paste -sd'|' -)
    [ -z "$alts" ] && return 0
    found=$(printf '%s\n' "$text" \
      | grep -oiE "(^|[^A-Za-z0-9])($alts)-[0-9]+" \
      | grep -oiE "($alts)-[0-9]+")
  else
    found=$(printf '%s\n' "$text" \
      | grep -oE '(^|[^A-Za-z0-9])[A-Z][A-Z0-9]{1,9}-[0-9]+' \
      | grep -oE '[A-Z][A-Z0-9]{1,9}-[0-9]+' \
      | grep -vE '^(UTC|GMT|ISO|IEC|IEEE|UTF|SHA|MD|RFC|CVE|CWE|TLS|SSL|AES|RSA|HTTP|HTTPS|HTML|CSS|PR|MR|GPT|X86|ARM|ORA|ECMA|ES|PEP|FIPS|NIST|FY|Q[1-4]|H[1-2]|COVID|SARS|V[0-9]*)-')
  fi
  printf '%s\n' "$found" | tr '[:lower:]' '[:upper:]' | grep -v '^$' | sort -t- -k1,1 -k2,2n -u | paste -sd, -
}
