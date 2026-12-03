# TODO

## Boozang Cloudflare token

Done 2026-10-27: the existing token was moved from a plaintext `export` in
`~/.bash_profile` to Keychain item `cloudflare-api-token-boozang`. Nothing is
exported by default any more; run Cloudflare commands as
`cf boozang <command>` (helper defined in `~/.bash_profile`).

Token scope (checked 2026-10-27): zone boozang.com; DNS and Workers read OK;
Pages, R2, KV, D1, Zone Settings and Registrar return 401/403. Write access not tested.

- [ ] Optionally replace it with a freshly scoped token (at minimum Zone:Read +
      DNS:Edit, Zone Resources: Specific zone → boozang.com) and store it with:
      `security add-generic-password -a "$USER" -s cloudflare-api-token-boozang -U -w`
      Then revoke the old token in the dashboard (it was in plaintext in `~/.bash_profile`).
- [x] Verify: `cf boozang ./scripts/dns-manage.sh list`
      Done 2026-12-02: returns 34 records, exit 0. Keychain lookup and
      token both work. Note `docs/boozang.com_records.csv` is a
      pre-cleanup snapshot (59 records) and no longer matches the zone.
- [x] Update the hint in `scripts/dns-manage.sh` (line 23 suggested a plaintext
      `export` in `~/.bashrc`). Done 2026-12-02: the file header, the
      missing-token error and the usage text all point at
      `cf boozang ./scripts/dns-manage.sh ...` instead.
