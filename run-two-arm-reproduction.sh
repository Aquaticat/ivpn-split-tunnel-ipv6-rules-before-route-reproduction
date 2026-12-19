#!/usr/bin/env bash
# The record's two-arm reproduction, run from the directory holding splittun.sh.
# Stand-in iptables and ip6tables print the arguments the script passes and change nothing.
set -euo pipefail

mkdir --parents st-bin
printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$*"' > st-bin/iptables
chmod 755 st-bin/iptables
cp st-bin/iptables st-bin/ip6tables
for interface6 in "" "example0"; do
  echo "=== what \`ip -6 route\` reported at startup: '${interface6:-no IPv6 default route}'"
  PATH="$PWD/st-bin:$PATH" interface6="$interface6" bash -c '
    set -- status
    . ./splittun.sh
    _is_inversed=1
    _is_inversed_blocked=1
    _def_interface_name=example0
    _def_interface_nameIPv6="${interface6}"
    init_iptables ip6tables ${_def_interface_nameIPv6} 1
  ' 2>&1 | grep --extended-regexp 'POSTROUTING -t nat .*MASQUERADE|cgroup --cgroup 0x4956504e -j DROP|unary operator'
done
