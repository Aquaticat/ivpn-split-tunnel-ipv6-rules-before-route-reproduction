#!/usr/bin/env bash
# Check the two arms printed by run-two-arm-reproduction.sh.
# Exits 0 when both arms have the expected rules and 1 otherwise.
set -u

output=${1:-repro-output.txt}
if [ ! -r "$output" ]; then
  echo "cannot read the reproduction output: $output" >&2
  exit 2
fi

section=""
no_route=()
route_present=()
while IFS= read -r line || [ -n "$line" ]; do
  if [[ "$line" == "=== what "*"no IPv6 default route"* ]]; then
    section=no-route
    continue
  fi
  if [[ "$line" == "=== what "*"'example0'"* ]]; then
    section=route-present
    continue
  fi
  if [ -z "$line" ]; then
    continue
  fi
  if [ "$section" = "no-route" ]; then
    no_route+=("$line")
  elif [ "$section" = "route-present" ]; then
    route_present+=("$line")
  fi
done < "$output"

failures=0
check() {
  local ok=$1
  local wording=$2
  if [ "$ok" = "1" ]; then
    echo "PASS $wording"
  else
    echo "FAIL $wording"
    failures=$((failures + 1))
  fi
}

no_route_masquerade=0
no_route_output_drop=0
no_route_input_drop=0
no_route_unary=0
for line in "${no_route[@]}"; do
  [[ "$line" == *"POSTROUTING -t nat"*"MASQUERADE"* ]] && no_route_masquerade=$((no_route_masquerade + 1))
  [[ "$line" == *"IVPN_ST_OUTPUT -m cgroup --cgroup 0x4956504e -j DROP"* ]] && no_route_output_drop=$((no_route_output_drop + 1))
  [[ "$line" == *"IVPN_ST_INPUT -m cgroup --cgroup 0x4956504e -j DROP"* ]] && no_route_input_drop=$((no_route_input_drop + 1))
  [[ "$line" == *"unary operator"* ]] && no_route_unary=$((no_route_unary + 1))
done

route_masquerade=0
route_masquerade_example0=0
route_output_drop=0
route_input_drop=0
route_unary=0
for line in "${route_present[@]}"; do
  if [[ "$line" == *"POSTROUTING -t nat"*"MASQUERADE"* ]]; then
    route_masquerade=$((route_masquerade + 1))
    if [[ "$line" == *"-o example0 "* ]]; then
      route_masquerade_example0=$((route_masquerade_example0 + 1))
    fi
  fi
  [[ "$line" == *"IVPN_ST_OUTPUT -m cgroup --cgroup 0x4956504e -j DROP"* ]] && route_output_drop=$((route_output_drop + 1))
  [[ "$line" == *"IVPN_ST_INPUT -m cgroup --cgroup 0x4956504e -j DROP"* ]] && route_input_drop=$((route_input_drop + 1))
  [[ "$line" == *"unary operator"* ]] && route_unary=$((route_unary + 1))
done

check "$([ "$no_route_masquerade" -eq 0 ] && echo 1 || echo 0)" \
  'no IPv6 default route at startup: no IPv6 masquerade rule is written'
check "$([ "$no_route_output_drop" -eq 1 ] && echo 1 || echo 0)" \
  'no IPv6 default route at startup: IVPN_ST_OUTPUT drops the split tunnel group'
check "$([ "$no_route_input_drop" -eq 1 ] && echo 1 || echo 0)" \
  'no IPv6 default route at startup: IVPN_ST_INPUT drops the split tunnel group'
check "$([ "$no_route_unary" -eq 0 ] && echo 1 || echo 0)" \
  'no IPv6 default route at startup: the block test prints no unary-operator error'
check "$([ "$route_masquerade" -eq 1 ] && [ "$route_masquerade_example0" -eq 1 ] && echo 1 || echo 0)" \
  'IPv6 default route present at startup: the masquerade rule names example0'
check "$([ "$route_output_drop" -eq 1 ] && echo 1 || echo 0)" \
  'IPv6 default route present at startup: IVPN_ST_OUTPUT drops the split tunnel group'
check "$([ "$route_input_drop" -eq 1 ] && echo 1 || echo 0)" \
  'IPv6 default route present at startup: IVPN_ST_INPUT drops the split tunnel group'
check "$([ "$route_unary" -eq 0 ] && echo 1 || echo 0)" \
  'IPv6 default route present at startup: the block test prints no unary-operator error'

echo "failures: $failures"
if [ "$failures" -ne 0 ]; then
  echo 'the fault is here: with no IPv6 default route, the script writes a masquerade rule naming a missing interface and omits the drop rules'
  exit 1
fi
exit 0
