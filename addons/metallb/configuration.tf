locals {
  pool_manifests = [for name, pool in var.metallb_ip_address_pools : yamlencode({
    apiVersion = "metallb.io/v1beta1"
    kind       = "IPAddressPool"
    metadata   = { name = name, namespace = var.namespace }
    spec = {
      addresses     = pool.addresses
      autoAssign    = pool.auto_assign
      avoidBuggyIPs = pool.avoid_buggy_ips
    }
  })]
  advertisement_manifests = [for name, advertisement in var.metallb_l2_advertisements : yamlencode({
    apiVersion = "metallb.io/v1beta1"
    kind       = "L2Advertisement"
    metadata   = { name = name, namespace = var.namespace }
    spec = merge(
      { ipAddressPools = advertisement.ip_address_pools },
      length(advertisement.interfaces) > 0 ? { interfaces = advertisement.interfaces } : {},
      length(advertisement.node_selectors) > 0 ? { nodeSelectors = advertisement.node_selectors } : {}
    )
  })]
}
