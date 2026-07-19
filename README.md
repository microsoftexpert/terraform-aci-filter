# 💙 Cisco ACI **Filter** Terraform Module

> Manage a Cisco ACI **filter** and its entries — a named, reusable traffic-classification rule set (class `vzFilter`, DN `uni/tn-{name}/flt-{name}`) that contracts reference to permit specific protocols and ports between EPGs/ESGs — as a typed, secure-by-default building block targeting `CiscoDevNet/aci ~> 2.20`.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.3.0-7B42BC?logo=terraform&logoColor=white)
![Provider](https://img.shields.io/badge/CiscoDevNet%2Faci-~%3E%202.20-00BCEB?logo=cisco&logoColor=white)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Type](https://img.shields.io/badge/type-composite-8957E5)
![Resources](https://img.shields.io/badge/resources-2-2E7D32)

## 🧩 Overview

This module manages an ACI filter together with its classification entries as one coherent, secure-by-default unit:

- 🧱 **The filter** (`aci_filter.this`) — a named, reusable collection of Layer 2–4 classification rules, addressed by the Distinguished Name `uni/tn-{tenant}/flt-{name}`.
- 🔢 **Entries** (`aci_filter_entry.this`) — the individual match rules (ethertype, IP protocol, ports, ICMP type, DSCP, TCP flags) under the filter, managed with `for_each` over a typed map keyed by entry name.
- 🏷️ **The ACI metadata tail** — `annotation` (preserved as `orchestrator:terraform` so Terraform-managed objects are identifiable in APIC), `name_alias`, and `description` on both the filter and each entry.
- 🔗 **A flat service-graph relation** — an optional `graph_term_node_dn` binding the filter to a service-graph terminal node (class `vnsInTerm`) by DN, for the classic (SDKv2) shape this resource still exposes.
- 🔑 **Scope by DN, not credentials** — the filter takes its parent tenant's DN as a required input; authentication and the APIC URL remain the caller's provider concern.

> 💡 **Why it matters:** filters are the reusable classification vocabulary of the ACI security model — every contract subject that permits traffic does so by referencing a filter's entries. A well-typed, validated filter catalog keeps that vocabulary consistent and auditable across every contract that consumes it.

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support
in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules
actively maintained and continually improving. Thank you for being part of the community!

## 🗺️ Where this fits in the family

```mermaid
graph LR
  apic["Cisco APIC fabric (provider auth, out of band)"]:::ext
  tenant["terraform-aci-tenant"]:::sib
  filter["terraform-aci-filter (this module)"]:::this
  vz["aci_filter - class vzFilter - DN uni/tn-{name}/flt-{name}"]:::keystone
  contract["terraform-aci-contract"]:::sib
  sg["service-graph terminal node (vnsInTerm, external)"]:::ext

  apic -->|"provider configured by caller"| filter
  tenant -->|"tenant_dn"| filter
  filter -->|"manages"| vz
  filter -->|"id / entry_dns"| contract
  sg -->|"graph_term_node_dn (consumed by DN)"| filter

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef keystone fill:#0D274D,color:#fff,stroke:#0D274D;
  classDef sib fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef ext fill:#eeeeff,color:#333,stroke:#9999ff;
```

The filter sits under the tenant and is consumed downstream by contract subjects. It takes the tenant's DN as `tenant_dn` and emits an `id` (its own DN) plus a map of entry DNs that contract subjects reference to permit the traffic those entries describe.

## 🧬 What this module builds

```mermaid
graph TD
  tdn["tenant_dn (required)"]:::in
  fname["filter.name (required, immutable)"]:::in
  fmeta["filter.annotation / name_alias / description"]:::in
  frel["filter.graph_term_node_dn (optional relation)"]:::in
  this["aci_filter.this (keystone, vzFilter)"]:::this
  entries["entries (map, for_each)"]:::in
  child["aci_filter_entry.this (vzEntry, for_each)"]:::this
  oid["output: id (DN uni/tn-{name}/flt-{name})"]:::out
  oname["output: name"]:::out
  oentries["output: entry_dns (map)"]:::out

  tdn --> this
  fname --> this
  fmeta --> this
  frel --> this
  this --> oid
  this --> oname
  entries --> child
  this -->|"filter_dn"| child
  child --> oentries

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef in fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef out fill:#eeeeff,color:#333,stroke:#9999ff;
```

**Resource inventory**

| Resource | Name | Cardinality | Role |
|---|---|---|---|
| `aci_filter` | `this` | 1 (keystone) | The filter (`vzFilter`) — the reusable classification rule set. |
| `aci_filter_entry` | `this` | 0..n (`for_each`) | Classification entries (`vzEntry`) under the filter. |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.3.0` (uses `optional()` object defaults) |
| Provider | `CiscoDevNet/aci ~> 2.20` |
| Provider block | **None in this module** — the caller configures and authenticates the provider (username/password, X.509 signature, or login domain) out of band. |
| Scope | `tenant_dn` (required) — the filter is created under a tenant. |

**Schema notes that bite** (verified against the live provider schema):

- 🔒 **`filter.name` is immutable.** Changing it forces replacement — a brand-new filter, and every entry under it goes with it.
- ℹ️ **Both `aci_filter` and `aci_filter_entry` are classic (SDKv2) resources** in this provider line — neither exposes a `parent_dn` attribute. The filter is parented through `tenant_dn`; each entry is parented through `filter_dn`. Both are the current (non-deprecated) attributes for these two resources — there is no `parent_dn` alternative to prefer here.
- ⚠️ **Two of the filter's flat relations are deprecated.** The provider retains `relation_vz_rs_fwd_r_flt_p_att` and `relation_vz_rs_rev_r_flt_p_att` from before a schema change, but documents them as deprecated in favor of the single `relation_vz_rs_filt_graph_att`. This module manages only the current relation (as `filter.graph_term_node_dn`) and leaves the deprecated pair unmanaged.
- ℹ️ **`apply_to_frag` and `stateful` are `yes`/`no` strings** in the provider; the module surfaces both as `bool` and renders them.
- ℹ️ **`ip_protocol` (provider `prot`) accepts a named keyword or a numeric protocol 0–255** — both forms are validated at plan time against the live provider schema's error output.
- ⚠️ **Family-specific fields are not cross-validated by the provider.** `arp_flag` only matters when `ether_type = "arp"`; `icmpv4_type` / `icmpv6_type` only matter when `ip_protocol` is `"icmp"` / `"icmpv6"`; `tcp_session_rules` only matters when `ip_protocol = "tcp"`. Setting one without its matching family plans and applies cleanly but never matches the traffic you intended — verify the combination, not just each field in isolation.
- ℹ️ **Port fields (`s_from_port`/`s_to_port`/`d_from_port`/`d_to_port`) are unconstrained strings** in the live schema — no enum error was returned for an invalid value at plan time; malformed ports surface only at apply against a real APIC.
- ⚠️ **`validate_relation_dn` (provider default `true`)** fails apply if `filter.graph_term_node_dn` points at an object that does not exist.

## 🔑 Required APIC Roles & Privileges

Scope the caller's APIC login to the least privilege this module needs:

- **Create / modify the filter and its entries:** the `tenant-admin` role (or a custom role with **tenant-security** write privilege) scoped to the tenant's own security domain.
- **Referenced service-graph terminal node:** **read** on the object targeted by `filter.graph_term_node_dn`, if set.

The module never sees a credential — authentication is a provider/caller concern supplied out of band (e.g. `ACI_USERNAME` / `ACI_PASSWORD`, or `ACI_PRIVATE_KEY` / `ACI_CERT_NAME` for signature-based auth).

## Cisco ACI Prerequisites

- A reachable Cisco APIC (`ACI_URL`) whose version is compatible with the `~> 2.20` provider, with the provider configured and authenticated by the caller.
- In production, the provider should be configured with `insecure = false` and proper CA trust — the provider's own default (`insecure = true`, skip TLS verification) is not a safe steady state.
- The parent tenant (`tenant_dn`) must already exist.
- If you set `filter.graph_term_node_dn`, the referenced service-graph terminal node must exist so the provider's DN validation passes.

## 📁 Module Structure

```
terraform-aci-filter/
├── providers.tf     # terraform{} + required_providers (aci ~> 2.20); no provider block
├── variables.tf     # tenant_dn, the filter object, and the entries map — typed, secure defaults, validations
├── main.tf          # aci_filter.this (keystone) + aci_filter_entry.this (for_each children)
├── outputs.tf       # id (the DN) first, then name, then entry_dns
├── README.md        # this document
├── SCOPE.md         # cross-module contract (scope, consumes/emits, roles, prerequisites)
├── LICENSE          # MIT
└── .gitignore       # canonical library ignore set
```

## ⚙️ Quick Start

```hcl
# The caller configures the provider (authentication is out of band).
provider "aci" {
  # username / password, or private_key + cert_name for signature auth;
  # url = "https://apic.example.com"; set insecure = false in production.
}

module "web_filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id # e.g. "uni/tn-core-prod"

  filter = {
    name        = "web-traffic"
    description = "HTTP/HTTPS classification rules"
  }

  entries = {
    "https" = { ip_protocol = "tcp", destination_from_port = "443", destination_to_port = "443" }
    "http"  = { ip_protocol = "tcp", destination_from_port = "80", destination_to_port = "80" }
  }
}

output "filter_dn" {
  value = module.web_filter.id # pass into a contract subject's filter relations
}
```

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `tenant_dn` | `string` (DN) | `terraform-aci-tenant` |
| `filter` | `object({...})` | caller (name + metadata + optional service-graph relation) |
| `entries` | `map(object({...}))` | caller |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Filter DN (`uni/tn-{name}/flt-{name}`) — primary reference | contract subjects (filter relations), downstream policy |
| `name` | Filter name | composition / audit |
| `entry_dns` | Map of entry key → entry DN | audits / downstream reference |

## 📚 Example Library

<details><summary><strong>1 · Minimal — a filter with secure defaults</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "empty-filter" }
}
```

> 💡 The minimal call creates only the filter, with no entries. `annotation` is preserved as `orchestrator:terraform`, so the object is identifiable as Terraform-managed in APIC.
</details>

<details><summary><strong>2 · Description and GUI alias</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter = {
    name        = "web-traffic"
    name_alias  = "Web Traffic"
    description = "HTTP/HTTPS classification rules — owned by the platform team"
  }
}
```

> ℹ️ `name_alias` is a display alias shown in the APIC GUI; `name` remains the immutable identity encoded in the DN.
</details>

<details><summary><strong>3 · A custom annotation marker</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter = {
    name       = "web-traffic"
    annotation = "orchestrator:terraform:platform-team"
  }
}
```

> 🔒 Keep the `orchestrator:terraform` prefix so Terraform-managed objects stay identifiable in APIC. This suite defaults `annotation` to `orchestrator:terraform`; override it only to extend, not to erase, that marker.
</details>

<details><summary><strong>4 · A single TCP entry — web tier (HTTP/HTTPS)</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "web-traffic" }

  entries = {
    "https" = {
      ip_protocol            = "tcp"
      destination_from_port  = "443"
      destination_to_port    = "443"
    }
    "http" = {
      ip_protocol            = "tcp"
      destination_from_port  = "80"
      destination_to_port    = "80"
    }
  }
}
```

> ℹ️ The `entries` map is keyed by entry name — the stable natural key the provider addresses each `vzEntry` by.
</details>

<details><summary><strong>5 · Named vs numeric ports</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "mixed-ports" }

  entries = {
    "dns-udp" = {
      ip_protocol            = "udp"
      destination_from_port  = "dns"
      destination_to_port    = "dns"
    }
    "custom-tcp" = {
      ip_protocol            = "tcp"
      destination_from_port  = "8443"
      destination_to_port    = "8443"
    }
  }
}
```

> ℹ️ Port fields accept either a named service alias (e.g. `"dns"`, `"https"`) or a numeric string — the live schema does not constrain these to a closed enum, so malformed values surface only at apply.
</details>

<details><summary><strong>6 · ICMP (ping) entry</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "icmp-echo" }

  entries = {
    "ping" = {
      ip_protocol = "icmp"
      icmpv4_type = "echo"
    }
  }
}
```

> ⚠️ `icmpv4_type` only takes effect when `ip_protocol = "icmp"` — the provider accepts (but ignores) the field otherwise.
</details>

<details><summary><strong>7 · IPv6 ICMP entry</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "icmpv6-echo" }

  entries = {
    "ping6" = {
      ip_protocol = "icmpv6"
      icmpv6_type = "echo-req"
    }
  }
}
```

</details>

<details><summary><strong>8 · ARP entry</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "arp-traffic" }

  entries = {
    "arp-reply" = {
      ether_type = "arp"
      arp_flag   = "reply"
    }
  }
}
```

> ℹ️ `arp_flag` only takes effect when `ether_type = "arp"`.
</details>

<details><summary><strong>9 · Stateful TCP entries — limit to established sessions</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "return-traffic" }

  entries = {
    "tcp-established" = {
      ip_protocol       = "tcp"
      tcp_session_rules = ["est"]
      stateful          = true
    }
  }
}
```

> 🔒 `stateful` defaults to `false`; set it explicitly to restrict an entry to a session's return traffic rather than opening the port bidirectionally.
</details>

<details><summary><strong>10 · Apply-to-fragment control</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "frag-aware" }

  entries = {
    "https-frags" = {
      ip_protocol            = "tcp"
      destination_from_port  = "443"
      destination_to_port    = "443"
      apply_to_frag          = true
    }
  }
}
```

> 🔒 `apply_to_frag` defaults to `false` — IP fragments are unmatched by this entry unless explicitly opted in.
</details>

<details><summary><strong>11 · DSCP-marked traffic match</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter    = { name = "voice-traffic" }

  entries = {
    "voice-ef" = {
      ip_protocol = "udp"
      match_dscp  = "EF"
    }
  }
}
```

</details>

<details><summary><strong>12 · A service-graph terminal-node relation (documentation variant)</strong></summary>

```hcl
module "filter" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"

  tenant_dn = module.tenant.id
  filter = {
    name                = "graph-attached"
    graph_term_node_dn  = "uni/tn-core-prod/AbsGraph-web-to-app/AbsTermNodeCon"
  }
}
```

> ⚠️ The referenced terminal node must exist (or be created in the same apply). With the provider's `validate_relation_dn` default of `true`, a dangling relation fails at apply — fix the missing object rather than disabling validation.
</details>

<details><summary><strong>13 · Least-privilege operating model (documentation variant)</strong></summary>

```hcl
# Configure the provider with a login scoped to tenant-security management —
# not a fabric-wide admin — for day-2 changes to filters.
provider "aci" {
  # username    = "svc-tenant-admin"   # a tenant-admin role, write-scoped to
  #                                     # this tenant's security domain
  # private_key = var.apic_private_key  # signature auth avoids login-rate limits
  # cert_name   = "terraform-cert"
  # url         = "https://apic.example.com"
  # insecure    = false
}

module "filter" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  filter    = { name = "web-traffic" }
}
```

> 🔒 Filters are tenant-scoped policy objects; a `tenant-admin` role write-scoped to the tenant's security domain is sufficient — no fabric-wide admin is needed. Prefer signature-based (X.509) auth for automation to avoid APIC login-rate thresholds.
</details>

<details><summary><strong>14 · Many filters from one definition (caller-side for_each)</strong></summary>

```hcl
locals {
  filters = {
    "web-traffic" = {
      filter  = { name = "web-traffic" }
      entries = { "https" = { ip_protocol = "tcp", destination_from_port = "443", destination_to_port = "443" } }
    }
    "icmp-echo" = {
      filter  = { name = "icmp-echo" }
      entries = { "ping" = { ip_protocol = "icmp", icmpv4_type = "echo" } }
    }
  }
}

module "filters" {
  source   = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"
  for_each = local.filters

  tenant_dn = module.tenant.id
  filter    = each.value.filter
  entries   = each.value.entries
}

output "filter_dns" {
  value = { for k, m in module.filters : k => m.id }
}
```

> 💡 Instantiate the module with `for_each` to manage a fleet of filters from a single, auditable map.
</details>

<details><summary><strong>15 · 🏗️ End-to-end composition — tenant → VRF → bridge domain → application profile → filter → contract</strong></summary>

```hcl
provider "aci" {
  # configured + authenticated by the caller; insecure = false in production
}

# 1) The keystone tenant — the root everything nests under.
module "tenant" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-tenant.git?ref=v1.0.0"
  tenant = { name = "core-prod", description = "Core production tenant" }
}

# 2) A VRF in the tenant.
module "vrf" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-vrf.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  vrf       = { name = "core-vrf" }
}

# 3) A bridge domain bound to the VRF.
module "bd" {
  source        = "git::https://github.com/microsoftexpert/terraform-aci-bridge-domain.git?ref=v1.0.0"
  tenant_dn     = module.tenant.id
  bridge_domain = { name = "app-bd", relation_to_vrf = { vrf_name = "core-vrf" } }
  subnets       = { "10.0.1.1/24" = { ip = "10.0.1.1/24" } }
}

# 4) An application profile.
module "ap" {
  source              = "git::https://github.com/microsoftexpert/terraform-aci-application-profile.git?ref=v1.0.0"
  tenant_dn            = module.tenant.id
  application_profile  = { name = "payments" }
}

# 5) A filter with its classification entries — this module.
module "web_filter" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-filter.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  filter    = { name = "web-to-app" }
  entries = {
    "https" = { ip_protocol = "tcp", destination_from_port = "443", destination_to_port = "443" }
  }
}

# 6) A contract in the same tenant, referencing this filter's entries.
module "contract" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-contract.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  contract  = { name = "web-to-app" }
  # a contract subject wires module.web_filter.id / entry_dns into its filter relations
}

output "filter_dn" { value = module.web_filter.id }
```

> 🏗️ One tenant in; a fully-scoped tenant policy tree out. The filter's `id` and `entry_dns` are the reusable classification vocabulary that the contract's subjects reference to permit exactly the traffic those entries describe.
</details>

## 📥 Inputs

| Name | Type | Required | Default | Description |
|---|---|:--:|---|---|
| `tenant_dn` | `string` (DN) | ✅ | — | Parent tenant DN (`uni/tn-{name}`). |
| `filter` | `object({...})` | ✅ | — | The filter: `name` (required, immutable) plus the metadata tail and an optional service-graph relation. |
| `entries` | `map(object({...}))` | ➖ | `{}` | Classification entries under the filter, keyed by entry name. |

<details><summary><strong>Full input schema (from <code>variables.tf</code>)</strong></summary>

```hcl
variable "tenant_dn" {
  type = string
  # validation: must match ^uni/tn-
}

variable "filter" {
  type = object({
    name                = string                                     # REQUIRED, immutable (force-new), 1-64 chars
    annotation          = optional(string, "orchestrator:terraform") # ACI annotation marker (kept identifiable)
    name_alias          = optional(string, null)                     # GUI display alias
    description         = optional(string, null)                     # free-form description
    graph_term_node_dn  = optional(string, null)                     # flat relation (vzRsFiltGraphAtt) to a service-graph terminal node, by DN
  })
  # validation: name is 1-64 chars and matches ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)
}

variable "entries" {
  type = map(object({
    ether_type  = optional(string, "unspecified") # unspecified | ipv4 | trill | arp | ipv6 | mpls_ucast | mac_security | fcoe | ip
    ip_protocol = optional(string, "unspecified") # unspecified | icmp | igmp | tcp | egp | igp | udp | icmpv6 | eigrp | ospfigp | pim | l2tp | 0-255
    arp_flag    = optional(string, "unspecified") # unspecified | req | reply
    match_dscp  = optional(string, "unspecified") # unspecified | CS0-CS7 | AF11-AF43 | VA | EF
    icmpv4_type = optional(string, "unspecified") # unspecified | echo-rep | dst-unreach | src-quench | echo | time-exceeded
    icmpv6_type = optional(string, "unspecified") # unspecified | dst-unreach | time-exceeded | echo-req | echo-rep | nbr-solicit | nbr-advert | redirect

    source_from_port      = optional(string, "unspecified") # numeric or named service port
    source_to_port         = optional(string, "unspecified")
    destination_from_port  = optional(string, "unspecified")
    destination_to_port    = optional(string, "unspecified")

    tcp_session_rules = optional(list(string), ["unspecified"]) # subset of: ack | est | fin | rst | syn | unspecified
    stateful          = optional(bool, false)
    apply_to_frag     = optional(bool, false)

    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
  }))
  default = {}
  # validation: map keys (entry names) are 1-64 chars matching ^[a-zA-Z0-9_.:-]+$;
  # every enum-ish field is validated against the live provider schema's allowed values.
}
```

</details>

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Filter Distinguished Name (`uni/tn-{name}/flt-{name}`) | Primary cross-module reference — pass into contract subject filter relations. |
| `name` | Filter name | For composition / audit. |
| `entry_dns` | Map of entry key → entry DN | For downstream reference to individual entries. |

## 🧠 Architecture Notes

- **One keystone, one child collection.** `aci_filter.this` is the single resource; `aci_filter_entry.this` is `for_each` over the `entries` map keyed by entry name — never `count` — so inserting or removing an entry never churns the whole set.
- **Classic (SDKv2) shape throughout.** Neither `aci_filter` nor `aci_filter_entry` exposes `parent_dn` in this provider line; both parent through their resource-specific attribute (`tenant_dn`, `filter_dn`). There is no migrated typed-relation shape to prefer here.
- **Booleans rendered to provider strings.** `stateful` and `apply_to_frag` are accepted as `bool` and rendered to the provider's `"yes"`/`"no"` at the resource boundary, keeping the caller-facing type ergonomic.
- **Family-scoped fields, unvalidated combinations.** `arp_flag`, `icmpv4_type`, `icmpv6_type`, and `tcp_session_rules` are each meaningful only alongside a matching `ether_type` / `ip_protocol`; the module validates each field's own allowed values but does not cross-validate combinations, matching the live provider's own behavior.
- **Deliberately incomplete relation coverage.** The filter's two deprecated flat relations (`relation_vz_rs_fwd_r_flt_p_att`, `relation_vz_rs_rev_r_flt_p_att`) are intentionally left unmanaged — modeling a deprecated attribute would encourage its continued use.
- **Secure by omission.** The minimal call creates a filter with no entries and no relations — nothing is matched or bound until the caller explicitly adds an entry.

## 🧱 Design Principles

| Concern | Secure default | How to opt out (deliberately) |
|---|---|---|
| `filter.annotation` | `orchestrator:terraform` — Terraform-managed objects stay identifiable in APIC | Extend the marker (e.g. add a team suffix); do not blank it. |
| `entries[*].stateful` | `false` — no entry silently limits itself to established-session return traffic | Set `true` where you specifically want session-aware matching. |
| `entries[*].apply_to_frag` | `false` — IP fragments are unmatched unless explicitly opted in | Set `true` where fragment matching is required for the traffic pattern. |
| `filter.graph_term_node_dn` | `null` — no service-graph relation forced | Set it to bind the filter into a service-graph terminal node by DN. |
| Transport (provider) | This suite instructs callers to set `insecure = false` with CA trust | The provider default is `insecure = true`; do not keep it as a steady state. |
| Secrets | None accepted or emitted | n/a — the filter carries no secret material; credentials are provider config. |

## 🚀 Runbook

```bash
# From the module directory (offline, no credentials, no backend):
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module by immutable tag: `?ref=v1.0.0` — never a branch.
- This module is plan-only from the library's perspective. A human runs `terraform plan` / `apply` against a sub-production APIC from their own pipeline, with a login scoped to the permissions above. No cloud apply happens here.

## 🧪 Testing

The offline proof gate for this module:

- ✅ `terraform validate` — parses the module, resolves the `filter` and `entries` object types, runs every `validation` block, and confirms every argument exists in the provider schema.
- ✅ `terraform fmt -check` — canonical formatting.
- ⛔ **Not exercised offline** (only a real `plan` / `apply` against an APIC covers these): DN validation of `graph_term_node_dn` (server-side `validate_relation_dn`), APIC-side port-string parsing, and the computed DNs returned as `id` / `entry_dns`.

## 💬 Example Output

```text
$ terraform output
id   = "uni/tn-core-prod/flt-web-to-app"
name = "web-to-app"
entry_dns = {
  "https" = "uni/tn-core-prod/flt-web-to-app/e-https"
}
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `filter.name must be 1-64 characters` | Name is empty or too long | Use a 1-64 character name. |
| `filter.name may contain only letters, digits, and the characters _ . : -` | Name has spaces or unsupported characters | Remove spaces/special characters (ACI naming rules). |
| `Every entries[*].ip_protocol must be one of: ...` | `ip_protocol` is not a recognized keyword or 0-255 number | Use a listed keyword or a numeric IP protocol 0-255. |
| Changing `filter.name` wants to destroy/recreate the filter | `filter.name` is immutable (force-new) | Treat a rename as a migration; expect the filter and its entries to be replaced. |
| An entry matches no traffic even though it plans and applies cleanly | A family-scoped field (`arp_flag`, `icmpv4_type`, `icmpv6_type`, `tcp_session_rules`) was set without its matching `ether_type` / `ip_protocol` | Set the matching family field together with the scoped option, e.g. `ip_protocol = "icmp"` with `icmpv4_type`. |
| Apply fails validating the service-graph relation | `graph_term_node_dn` targets an object that does not exist | Create the terminal node first (or in the same apply); do not disable `validate_relation_dn`. |
| `Post ... 401` / authentication error | Provider not configured or wrong credentials | Configure the `aci` provider with valid credentials and `url`; prefer signature auth for automation. |

## 🔗 Related Docs

- Cisco ACI provider — [`aci_filter`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/filter)
- Cisco ACI provider — [`aci_filter_entry`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/filter_entry)
- Cisco ACI provider — [provider configuration & authentication](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs)
- Cisco APIC object model — classes `vzFilter` (filter) and `vzEntry` (filter entry).
- Sibling modules: `terraform-aci-tenant`, `terraform-aci-contract`, `terraform-aci-vrf`, `terraform-aci-bridge-domain`, `terraform-aci-application-profile`, `terraform-aci-application-epg`.
- This module's `SCOPE.md` — the cross-module contract.

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
