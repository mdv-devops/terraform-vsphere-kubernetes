terraform {
  required_version = ">= 1.16.0"
}
locals {
  templates_dir = "${path.module}/../../../templates"

  control_plane_ips = [
    "192.0.2.10",
    "192.0.2.11",
    "192.0.2.12"
  ]

  worker_ips = [
    "192.0.2.13",
    "192.0.2.14"
  ]

  node_names = [
    "test-control-plane-1",
    "test-control-plane-2",
    "test-control-plane-3",
    "test-worker-1",
    "test-worker-2"
  ]

  endpoint           = local.control_plane_ips[0]
  talos_version      = "v1.14.6"
  kubernetes_version = "1.37.0"
  detect_script_path = abspath("${path.module}/../../../scripts/detect_cluster_state.sh")

  talos_upgrade_params = {
    endpoints          = join(",", local.control_plane_ips)
    talos_version      = local.talos_version
    control_plane_ips  = join(" ", local.control_plane_ips)
    worker_ips         = join(" ", local.worker_ips)
    detect_script_path = local.detect_script_path
  }

  decommission_params = {
    cluster_destroy_guard                 = true
    node_drain_delete_emptydir_data_guard = false
    cluster_name                          = "test-cluster"
    control_plane_ips                     = join(" ", local.control_plane_ips)
  }

  rendered_scripts = {
    "kubernetes_node_cleanup.sh" = templatefile(
      "${local.templates_dir}/kubernetes_node_cleanup.sh.tftpl",
      {
        expected_nodes = join(" ", concat(local.control_plane_ips, local.worker_ips))
        endpoint       = local.endpoint
      }
    )

    "talos_os_version_upgrade_pre.sh" = templatefile(
      "${local.templates_dir}/talos_os_version_upgrade.sh.tftpl",
      merge(local.talos_upgrade_params, {
        upgrade_phase = "pre"
      })
    )

    "talos_os_version_upgrade_post.sh" = templatefile(
      "${local.templates_dir}/talos_os_version_upgrade.sh.tftpl",
      merge(local.talos_upgrade_params, {
        upgrade_phase = "post"
      })
    )

    "talos_kubernetes_version_upgrade.sh" = templatefile(
      "${local.templates_dir}/talos_kubernetes_version_upgrade.sh.tftpl",
      {
        endpoint           = local.endpoint
        kubernetes_version = local.kubernetes_version
        control_plane_ips  = join(" ", local.control_plane_ips)
        worker_ips         = join(" ", local.worker_ips)
        detect_script_path = local.detect_script_path
      }
    )

    "talos_sync_manifests.sh" = templatefile(
      "${local.templates_dir}/talos_sync_manifests.sh.tftpl",
      {
        endpoint           = local.endpoint
        kubernetes_version = local.kubernetes_version
        expected_nodes     = join(" ", local.node_names)
        control_plane_ips  = join(",", local.control_plane_ips)
        worker_ips         = join(",", local.worker_ips)
      }
    )

    "control_plane_decommission.sh" = templatefile(
      "${local.templates_dir}/node_decommission.sh.tftpl",
      merge(local.decommission_params, {
        vm_id      = "00000000-0000-0000-0000-000000000001"
        node_name  = "test-control-plane-1"
        node_ip    = local.control_plane_ips[0]
        node_role  = "controlplane"
        journal_id = "00000000-0000-0000-0000-000000000002"
      })
    )

    "worker_decommission.sh" = templatefile(
      "${local.templates_dir}/node_decommission.sh.tftpl",
      merge(local.decommission_params, {
        vm_id      = "00000000-0000-0000-0000-000000000003"
        node_name  = "test-worker-1"
        node_ip    = local.worker_ips[0]
        node_role  = "worker"
        journal_id = ""
      })
    )
  }

  # Consumed by validate.sh through terraform console.
  # tflint-ignore: terraform_unused_declarations
  encoded_scripts = {
    for name, content in local.rendered_scripts :
    name => base64encode(replace(content, "\r\n", "\n"))
  }
}
