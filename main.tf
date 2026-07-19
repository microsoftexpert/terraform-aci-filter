# ── Keystone: the filter ─────────────────────────────────────────────────────
# The filter (vzFilter) is a named, reusable collection of classification
# entries; its id is the Distinguished Name uni/tn-{tenant}/flt-{name}. `name`
# is immutable — a change forces a new filter. aci_filter is a classic (SDKv2)
# resource in this provider line and exposes only tenant_dn for its parent (no
# parent_dn attribute), so the parent tenant is wired through tenant_dn.
resource "aci_filter" "this" {
  name      = var.filter.name
  tenant_dn = var.tenant_dn

  annotation  = var.filter.annotation
  name_alias  = var.filter.name_alias
  description = var.filter.description

  # Flat relation (classic shape) to a service-graph terminal node (vnsInTerm),
  # given by DN. Null leaves the relation unmanaged.
  relation_vz_rs_filt_graph_att = var.filter.graph_term_node_dn
}

# ── Children: filter entries (classification rules) ─────────────────────────
# One aci_filter_entry (vzEntry) per entry, iterated with for_each over a
# keyed map so inserts/removals never churn the whole set and addressing is
# stable. Each entry is created under the filter via filter_dn = the filter's
# DN (aci_filter_entry also has no parent_dn attribute in this provider line).
resource "aci_filter_entry" "this" {
  for_each = var.entries

  name      = each.key
  filter_dn = aci_filter.this.id

  ether_t    = each.value.ether_type
  prot       = each.value.ip_protocol
  arp_opc    = each.value.arp_flag
  match_dscp = each.value.match_dscp
  icmpv4_t   = each.value.icmpv4_type
  icmpv6_t   = each.value.icmpv6_type

  s_from_port = each.value.source_from_port
  s_to_port   = each.value.source_to_port
  d_from_port = each.value.destination_from_port
  d_to_port   = each.value.destination_to_port

  tcp_rules     = each.value.tcp_session_rules
  stateful      = each.value.stateful ? "yes" : "no"
  apply_to_frag = each.value.apply_to_frag ? "yes" : "no"

  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description
}
