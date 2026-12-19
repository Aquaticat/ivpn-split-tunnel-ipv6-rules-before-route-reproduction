# IVPN split-tunnel IPv6 rules built before an IPv6 route

This repository reproduces one fault in IVPN Desktop 3.15.15 on Linux:
when the client starts with inverse split tunnel enabled and no IPv6 default route yet,
`daemon/References/Linux/etc/splittun.sh` builds its IPv6 rules from an empty interface word.
The unquoted expansion shifts the arguments to `init_iptables`, so the masquerade rule names
a number (`-o 1` or `-o 0`) where an interface belongs, the two split-tunnel drop rules are
skipped, and the script prints `[: -eq: unary operator expected`.
When the IPv6 default route arrives later, `update-routes` rewrites routes and never the
firewall rules, so IPv6 stays broken for every program outside the split-tunnel group.

The record this repository supports is
[`doc/troubleshooting/ivpn-3-15-split-tunnel-rules-built-before-an-ipv6-route-send-ipv6-out-with-the-tunnels-source.md`](https://github.com/Aquaticats/Monochromatic/blob/main/doc/troubleshooting/ivpn-3-15-split-tunnel-rules-built-before-an-ipv6-route-send-ipv6-out-with-the-tunnels-source.md).

## Version under test

- Upstream: `ivpn/desktop-app`
- Release: `v3.15.15`
- Commit: `f8b82c6ae8b8a2adc7e6f674b0212bc824d15f54`
- File: `daemon/References/Linux/etc/splittun.sh`
- SHA-256: `3992704cf9a2accd0a3bf4a9f7e5a15717863cdfa5bcec7abdefa7b0009d0c01`

The workflow downloads that file at the pinned commit and checks its SHA-256 before it runs
anything. The same file has the same SHA-256 at the `v3.15.15` and `v3.16.1` tags.

## What a run does

One workflow, one job:

1. **Fetch the tested IVPN script and check its SHA-256** downloads `splittun.sh` from the
   pinned commit and fails the step unless its SHA-256 matches the value above.
2. **Run the two-arm reproduction in a container** runs the record's two-arm reproduction in
   an `ubuntu:24.04` container with no network. Stand-in `iptables` and `ip6tables` programs
   print the arguments the script passes and change nothing. The two arms call
   `init_iptables` once with an empty IPv6 interface and once with the placeholder interface
   `example0`. This step records the output of both arms.
3. **Assert the expected IPv6 rules** checks both arms and exits nonzero on a mismatch.

The expected rules are:

- No IPv6 default route at startup: no IPv6 masquerade rule is written, the split-tunnel
  group is dropped in both `IVPN_ST_OUTPUT` and `IVPN_ST_INPUT`, and the block test prints
  no unary-operator error.
- IPv6 default route present at startup: the masquerade rule names `example0`, the
  split-tunnel group is dropped in both chains, and the block test prints no unary-operator
  error.

On the tested script the second arm passes, while the first arm writes
`-o 1 -m cgroup ! --cgroup 0x4956504e -j MASQUERADE`, writes neither drop rule, and prints
`line 241: [: -eq: unary operator expected`. So a run whose setup steps pass fails on
**Assert the expected IPv6 rules**, and that red run is the reproduction of the fault.

## Files

- `.github/workflows/reproduce.yml`: the workflow and its setup and asserting steps.
- `run-two-arm-reproduction.sh`: the record's two-arm reproduction snippet.
- `assert-expected-ipv6-rules.sh`: the assertions the workflow step runs on its output.
- `README.md`: this text.

## Status

Unapproved and non-final.
Public since 2026-12-19, after two runs failed on the asserting step and every file, commit and author line was read.
Whether the report it supports is filed with IVPN is a separate decision of the record's owner.
