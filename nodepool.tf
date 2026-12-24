locals {
  control_plane_nodes = merge({}, [for pool in var.control_plane_nodepools : {
    for node_name, spec in pool.nodes : "${var.cluster_name}-${node_name}" => merge(spec, {
      role                   = "controlplane"
      cpu_hot_add_enabled    = pool.cpu_hot_add_enabled
      memory_hot_add_enabled = pool.memory_hot_add_enabled
    })
  }]...)

  worker_nodes = merge({}, [for pool in var.worker_nodepools : {
    for node_name, spec in pool.nodes : "${var.cluster_name}-${node_name}" => merge(spec, {
      role                   = "worker"
      cpu_hot_add_enabled    = pool.cpu_hot_add_enabled
      memory_hot_add_enabled = pool.memory_hot_add_enabled
    })
  }]...)

  nodes          = merge(local.control_plane_nodes, local.worker_nodes)
  bootstrap_node = split("/", local.control_plane_nodes[keys(local.control_plane_nodes)[0]].ip_address)[0]
}
