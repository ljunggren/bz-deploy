# boozang.com DNS - Stale Records Audit

Date: 2026-03-26

## Summary

60 DNS records total. Many A records point to servers that are terminated or unreachable.

## Servers by IP

| IP | Status | Hosts using it |
|---|---|---|
| 54.39.184.105 | ACTIVE - mgmt1bh | @, api, docs, docs-old, mgmt1bh, portfolio, thelab, www |
| 54.39.176.59 | ACTIVE - prd1bh (ai) | ai, prd1bh |
| 54.37.78.127 | ACTIVE - prd1fr (eu) | eu, prd1fr |
| 54.39.182.226 | ACTIVE - staging-bh | staging-bh, stg1bh, testmail |
| 54.39.180.134 | ACTIVE - db1bh | db1bh |
| 141.95.74.125 | ACTIVE - db1fr | db1fr |
| 51.79.26.192 | ACTIVE - claude | claude |
| 66.70.186.2 | ACTIVE - build server | bld1be, cdn, center, jenkins |
| 54.39.178.1 | DEAD - unreachable | db-be, db1be2 |
| 51.89.119.1 | DEAD - unreachable | db-de, db1de |
| 54.39.59.60 | DEAD - unreachable | gitlab |
| 54.39.59.6 | DEAD - unreachable | stg1be |
| 185.189.48.15 | UNKNOWN - responds 415 | math |
| 192.34.79.143 | DEAD - unreachable | beta |
| 47.93.0.182 | DEAD - unreachable | be, cn |

## Records to Delete (servers terminated/unreachable)

| Record | IP | Reason |
|---|---|---|
| A db-be | 54.39.178.1 | Old DB server, terminated |
| A db1be2 | 54.39.178.1 | Old DB server, terminated |
| A db-de | 51.89.119.1 | Old DB server, terminated |
| A db1de | 51.89.119.1 | Old DB server, terminated |
| A gitlab | 54.39.59.60 | Server unreachable |
| A stg1be | 54.39.59.6 | Old staging server, unreachable |
| A beta | 192.34.79.143 | Server unreachable |
| A be | 47.93.0.182 | China server, unreachable |
| A cn | 47.93.0.182 | China server, unreachable |

## Stale Records Not Migrated (66.70.186.2)

The following subdomains were NOT migrated to Cloudflare (confirmed not needed):

| Record | Subdomain |
|---|---|
| A ci | ci.boozang.com |
| A dashboard | dashboard.boozang.com |
| A manager | manager.boozang.com |
| A mgmtdemo | mgmtdemo.boozang.com |
| A shopnx | shopnx.boozang.com |
| A smoothies | smoothies.boozang.com |
| A test | test.boozang.com |
| A theinternet | theinternet.boozang.com |
| A themanager | themanager.boozang.com |
| A theshop | theshop.boozang.com |
| A tutorials | tutorials.boozang.com |

## Record to Investigate

| Record | IP | Note |
|---|---|---|
| A math | 185.189.48.15 | Responds HTTP 415, not a known Boozang server |

## Known Issues

| Domain | Issue | Notes |
|---|---|---|
| mgmt1bh.boozang.com | Serves api.boozang.com cert (CN mismatch) | No dedicated nginx server block; falls back to api.boozang.com vhost. Not currently user-facing — low priority. |

## Cleanup Impact

- **9 records** safe to delete immediately (dead servers)
- **15 records** likely safe to delete (66.70.186.2, all return 403)
- **1 record** needs investigation (math)
- Would reduce A records from 30 to ~5-7 active ones
