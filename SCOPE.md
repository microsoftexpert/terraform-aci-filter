# SCOPE.md — terraform-aci-filter

## Design intent

Manage a Cisco ACI **filter** together with its **entries** as one coherent unit, so a tenant's traffic
classification rules — the building blocks contracts reference to permit specific protocols and ports
between EPGs/ESGs — are authored, versioned, and reviewed atomically. The filter (`aci_filter`, class
`vzFilter`, DN `uni/tn-{name}/flt-{name}`) is the keystone; entries (`aci_filter_entry`, class `vzEntry`)
are meaningless on their own and belong to the filter, so they live here. The parent tenant, any
service-graph terminal node referenced by the filter, and the contracts that consume this filter are owned
elsewhere and referenced by DN.

## In scope

- `aci_filter.this` — the filter (single keystone), including the metadata tail (`annotation`,
  `name_alias`, `description`) and a flat relation to a service-graph terminal node
  (`relation_vz_rs_filt_graph_att`).
- `aci_filter_entry.this` — classification entries under the filter, created with `for_each` over a typed
  `entries` map keyed by entry name (the stable natural key for a filter entry).

## Out of scope / consumed by DN

- The parent tenant (`tenant_dn`) — owned by `terraform-aci-tenant`, consumed as both the filter's and each
  entry's parent reference.
- The service-graph terminal node (class `vnsInTerm`) referenced by `filter.graph_term_node_dn` — owned by
  the service-graph module family (not yet part of this catalog) and consumed here purely by DN.
- The contract subjects that bind this filter to permit traffic — owned by `terraform-aci-contract` and
  consume this module's `id` / `entry_dns` by reference; this module does not manage that binding.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `tenant_dn` | string (DN) | terraform-aci-tenant |
| `filter` | object({...}) | caller (name + metadata + optional service-graph terminal-node DN) |
| `entries` | map(object({...})) | caller |

## 🔑 Required APIC Roles & Privileges

- Role `tenant-admin` (or a custom role with **tenant-security** write privilege) scoped to the tenant's
  security domain, to create/modify the filter and its entries.
- **Read** on any service-graph terminal node referenced by `filter.graph_term_node_dn`.

## Cisco ACI Prerequisites

- A reachable APIC (`ACI_URL`) with the provider configured and authenticated by the caller (never in this
  module); in production, `insecure = false` with proper CA trust.
- The parent tenant exists. If `filter.graph_term_node_dn` is set, the referenced service-graph terminal
  node must already exist so the provider's DN validation passes.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Filter DN (`uni/tn-{name}/flt-{name}`) | contract subjects (filter relations), downstream policy |
| `name` | Filter name | composition / audit |
| `entry_dns` | Map of entry key → entry DN | audits / downstream reference |

## Provider gotchas

- `filter.name` is immutable (force-new) — a rename replaces the filter (and its entries).
- `aci_filter` and `aci_filter_entry` are both **classic (SDKv2)** resources in this provider line: neither
  exposes a `parent_dn` attribute. The filter is parented through `tenant_dn`; each entry is parented
  through `filter_dn` — both are the current (non-deprecated) attributes for these resources.
- The provider retains two additional flat relations on `aci_filter` —
  `relation_vz_rs_fwd_r_flt_p_att` and `relation_vz_rs_rev_r_flt_p_att` — that are **deprecated** in the
  live provider schema in favor of the single `relation_vz_rs_filt_graph_att`; this module manages only
  the current relation and leaves the deprecated pair to the provider.
- `apply_to_frag` and `stateful` are `yes`/`no` strings in the provider; the module surfaces both as `bool`
  and renders them.
- `ip_protocol` (provider `prot`) accepts either a named protocol keyword or a numeric IP protocol number
  0-255 — both forms are validated at plan time.
- `arp_flag` and `icmpv4_type` / `icmpv6_type` are only meaningful when `ether_type` / `ip_protocol` select
  the matching family (`arp`, `icmp`, `icmpv6` respectively); the provider does not cross-validate this,
  so a mismatched combination plans and applies without error but never matches traffic as intended.
- `validate_relation_dn` (provider default `true`) fails apply if `filter.graph_term_node_dn` points at an
  object that does not exist.

## Design decisions

- Per this module suite's composite convention, the keystone is `aci_filter.this` and entries are a
  `for_each` map keyed by the entry name (never `count`), so inserting an entry never churns the set.
- Per this suite's secure-by-default convention, `stateful` and `apply_to_frag` default to `false`: no
  entry silently limits itself to established sessions, and no entry silently matches IP fragments unless
  the caller opts in.
- Per this suite's type-is-the-contract convention, every classification field is validated against the
  live provider schema's allowed values at plan time, and the two currently-deprecated flat relations on
  `aci_filter` are intentionally left unmanaged.
- Per this suite's identity convention, the filter `id` (its DN) is emitted first, followed by a map of
  entry DNs, for downstream wiring into contract subjects.
