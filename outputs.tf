output "id" {
  description = <<-EOT
    Distinguished Name (DN) of the filter — uni/tn-{tenant}/flt-{name}. This is
    the primary cross-module reference: pass it (or individual entry DNs) as a
    filter reference into a contract subject's filter relations.
  EOT
  value       = aci_filter.this.id
}

output "name" {
  description = "The filter name (vzFilter.name)."
  value       = aci_filter.this.name
}

output "entry_dns" {
  description = "Map of entry key => entry DN (vzEntry) for every managed filter entry."
  value       = { for k, e in aci_filter_entry.this : k => e.id }
}
