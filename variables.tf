variable "tenant_dn" {
  type        = string
  description = <<-EOT
    Distinguished Name (DN) of the parent tenant this filter is created under
    (e.g. module.tenant.id, DN format uni/tn-{name}). Wired to the filter's
    tenant_dn. Required — a filter cannot exist outside a tenant.
  EOT

  validation {
    condition     = can(regex("^uni/tn-", var.tenant_dn))
    error_message = "tenant_dn must be a tenant DN of the form uni/tn-{name}."
  }
}

variable "filter" {
  description = <<-EOT
    The filter to manage (resource aci_filter, class vzFilter,
    DN uni/tn-{name}/flt-{name}).

    A filter is a named, reusable collection of classification rules (its
    entries) that contracts reference to permit specific traffic between
    EPGs/ESGs. The minimal call (only `name`) produces the filter with no
    entries — the safe, empty starting point; entries are added separately
    via the `entries` map.

    object({
      name        = string                                     # REQUIRED. Filter name; immutable — a change forces replacement. 1-64 chars.
      annotation  = optional(string, "orchestrator:terraform") # ACI annotation marker; preserved so Terraform-managed objects are identifiable in APIC.
      name_alias  = optional(string, null)                     # Display alias shown in the APIC GUI.
      description = optional(string, null)                     # Free-form description.

      # Flat relation (classic shape) to a service-graph terminal node (class
      # vnsInTerm), given as the target object's DN. This links the filter into
      # an unmanaged service-graph function-node's filtering; the terminal node
      # itself is owned by the service-graph module family (outside this
      # catalog today) and is consumed here purely by reference.
      graph_term_node_dn = optional(string, null)
    })
  EOT

  type = object({
    name        = string
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)

    graph_term_node_dn = optional(string, null)
  })

  validation {
    condition     = length(var.filter.name) >= 1 && length(var.filter.name) <= 64
    error_message = "filter.name must be 1-64 characters (the ACI managed-object name limit)."
  }

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.:-]+$", var.filter.name))
    error_message = "filter.name may contain only letters, digits, and the characters _ . : - (ACI naming rules; no spaces)."
  }
}

variable "entries" {
  description = <<-EOT
    Classification entries under this filter (resource aci_filter_entry, class
    vzEntry, DN uni/tn-{name}/flt-{name}/e-{entry_name}), as a map keyed by the
    entry name — the stable natural key for a filter entry. Empty (the
    default) creates a filter with no match rules.

    map(object({
      ether_type    = optional(string, "unspecified")  # unspecified | ipv4 | trill | arp | ipv6 | mpls_ucast | mac_security | fcoe | ip. Maps to the provider's ether_t.
      ip_protocol   = optional(string, "unspecified")  # unspecified | icmp | igmp | tcp | egp | igp | udp | icmpv6 | eigrp | ospfigp | pim | l2tp, or a numeric IP protocol 0-255. Maps to the provider's prot.
      arp_flag      = optional(string, "unspecified")  # unspecified | req | reply. Only meaningful when ether_type = "arp". Maps to the provider's arp_opc.
      match_dscp    = optional(string, "unspecified")  # unspecified | CS0-CS7 | AF11-AF43 | VA | EF.
      icmpv4_type   = optional(string, "unspecified")  # unspecified | echo-rep | dst-unreach | src-quench | echo | time-exceeded. Only meaningful when ip_protocol = "icmp". Maps to the provider's icmpv4_t.
      icmpv6_type   = optional(string, "unspecified")  # unspecified | dst-unreach | time-exceeded | echo-req | echo-rep | nbr-solicit | nbr-advert | redirect. Only meaningful when ip_protocol = "icmpv6". Maps to the provider's icmpv6_t.

      source_from_port      = optional(string, "unspecified") # Source L4 port range start (numeric or named service port). Maps to s_from_port.
      source_to_port         = optional(string, "unspecified") # Source L4 port range end. Maps to s_to_port.
      destination_from_port  = optional(string, "unspecified") # Destination L4 port range start. Maps to d_from_port.
      destination_to_port    = optional(string, "unspecified") # Destination L4 port range end. Maps to d_to_port.

      tcp_session_rules = optional(list(string), ["unspecified"]) # Subset of: ack | est | fin | rst | syn | unspecified. Only meaningful when ip_protocol = "tcp". Maps to tcp_rules.
      stateful          = optional(bool, false)                    # Only match established TCP sessions (existing sessions' return traffic). Off by default.
      apply_to_frag     = optional(bool, false)                    # Apply this entry to IP fragments. Off by default (fragments are unmatched unless explicitly opted in).

      annotation  = optional(string, "orchestrator:terraform")
      name_alias  = optional(string, null)
      description = optional(string, null)
    }))
  EOT

  type = map(object({
    ether_type  = optional(string, "unspecified")
    ip_protocol = optional(string, "unspecified")
    arp_flag    = optional(string, "unspecified")
    match_dscp  = optional(string, "unspecified")
    icmpv4_type = optional(string, "unspecified")
    icmpv6_type = optional(string, "unspecified")

    source_from_port      = optional(string, "unspecified")
    source_to_port        = optional(string, "unspecified")
    destination_from_port = optional(string, "unspecified")
    destination_to_port   = optional(string, "unspecified")

    tcp_session_rules = optional(list(string), ["unspecified"])
    stateful          = optional(bool, false)
    apply_to_frag     = optional(bool, false)

    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, e in var.entries : length(k) >= 1 && length(k) <= 64 && can(regex("^[a-zA-Z0-9_.:-]+$", k))
    ])
    error_message = "Every entries map key (the entry name) must be 1-64 characters, matching ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : contains(
        ["unspecified", "ipv4", "trill", "arp", "ipv6", "mpls_ucast", "mac_security", "fcoe", "ip"],
        e.ether_type
      )
    ])
    error_message = "Every entries[*].ether_type must be one of: unspecified, ipv4, trill, arp, ipv6, mpls_ucast, mac_security, fcoe, ip."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : contains(
        ["unspecified", "icmp", "igmp", "tcp", "egp", "igp", "udp", "icmpv6", "eigrp", "ospfigp", "pim", "l2tp"],
        e.ip_protocol
        ) || (
        can(tonumber(e.ip_protocol)) && tonumber(e.ip_protocol) >= 0 && tonumber(e.ip_protocol) <= 255
      )
    ])
    error_message = "Every entries[*].ip_protocol must be one of: unspecified, icmp, igmp, tcp, egp, igp, udp, icmpv6, eigrp, ospfigp, pim, l2tp, or a number 0-255."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : contains(["unspecified", "req", "reply"], e.arp_flag)
    ])
    error_message = "Every entries[*].arp_flag must be one of: unspecified, req, reply."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : contains([
        "unspecified", "CS0", "CS1", "AF11", "AF12", "AF13", "CS2", "AF21", "AF22", "AF23",
        "CS3", "CS4", "CS5", "CS6", "CS7", "AF31", "AF32", "AF33", "AF41", "AF42", "AF43", "VA", "EF"
      ], e.match_dscp)
    ])
    error_message = "Every entries[*].match_dscp must be one of: unspecified, CS0-CS7, AF11-AF43, VA, EF."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : contains(
        ["unspecified", "echo-rep", "dst-unreach", "src-quench", "echo", "time-exceeded"],
        e.icmpv4_type
      )
    ])
    error_message = "Every entries[*].icmpv4_type must be one of: unspecified, echo-rep, dst-unreach, src-quench, echo, time-exceeded."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : contains(
        ["unspecified", "dst-unreach", "time-exceeded", "echo-req", "echo-rep", "nbr-solicit", "nbr-advert", "redirect"],
        e.icmpv6_type
      )
    ])
    error_message = "Every entries[*].icmpv6_type must be one of: unspecified, dst-unreach, time-exceeded, echo-req, echo-rep, nbr-solicit, nbr-advert, redirect."
  }

  validation {
    condition = alltrue([
      for k, e in var.entries : alltrue([
        for r in e.tcp_session_rules : contains(["ack", "est", "fin", "rst", "syn", "unspecified"], r)
      ])
    ])
    error_message = "Every entries[*].tcp_session_rules entry must be a subset of: ack, est, fin, rst, syn, unspecified."
  }
}
