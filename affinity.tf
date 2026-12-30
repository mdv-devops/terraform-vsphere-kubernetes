locals {
  control_plane_anti_affinity_enabled = (
    var.control_plane_anti_affinity != "disabled" &&
    length(local.control_plane_nodes) > 1
  )

  worker_anti_affinity_enabled = (
    var.worker_anti_affinity != "disabled" &&
    length(local.worker_nodes) > 1
  )

  node_anti_affinity_enabled = (
    local.control_plane_anti_affinity_enabled ||
    local.worker_anti_affinity_enabled
  )
}

data "vsphere_compute_cluster" "this" {
  count = local.node_anti_affinity_enabled ? 1 : 0

  name          = var.vsphere_compute_cluster
  datacenter_id = data.vsphere_datacenter.this.id

  lifecycle {
    precondition {
      condition     = try(trimspace(var.vsphere_compute_cluster) != "", false)
      error_message = "vsphere_compute_cluster must be specified when node anti-affinity is enabled."
    }
  }
}

resource "vsphere_compute_cluster_vm_anti_affinity_rule" "control_plane" {
  count = local.control_plane_anti_affinity_enabled ? 1 : 0

  name               = "${var.cluster_name}-control-plane-anti-affinity"
  compute_cluster_id = data.vsphere_compute_cluster.this[0].id
  enabled            = true
  mandatory          = var.control_plane_anti_affinity == "required"

  virtual_machine_ids = [
    for name in keys(local.control_plane_nodes) :
    vsphere_virtual_machine.this[name].id
  ]
}

resource "vsphere_compute_cluster_vm_anti_affinity_rule" "worker" {
  count = local.worker_anti_affinity_enabled ? 1 : 0

  name               = "${var.cluster_name}-worker-anti-affinity"
  compute_cluster_id = data.vsphere_compute_cluster.this[0].id
  enabled            = true
  mandatory          = var.worker_anti_affinity == "required"

  virtual_machine_ids = [
    for name in keys(local.worker_nodes) :
    vsphere_virtual_machine.this[name].id
  ]
}
