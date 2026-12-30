resource "terraform_data" "upgrade_talos" {
  triggers_replace = [
    "lifecycle-v2",
    var.talos_version,
    {
      for name, node in local.nodes :
      name => split("/", node.ip_address)[0]
    }
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = base64encode(templatefile("${path.module}/templates/talos_os_version_upgrade.sh.tftpl", {
        endpoints          = join(",", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
        talos_version      = var.talos_version
        control_plane_ips  = join(" ", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
        detect_script_path = abspath("${path.module}/scripts/detect_cluster_state.sh")
        upgrade_phase      = "pre"
        worker_ips         = join(" ", [for node in values(local.worker_nodes) : split("/", node.ip_address)[0]])
      }))
      TALOSCONFIG_CONTENT = data.talos_client_configuration.this.talos_config
    }

    quiet = true
  }

  depends_on = [
    vsphere_virtual_machine.this
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = "if [ -f talos-os-upgrade-pre.log ]; then cat talos-os-upgrade-pre.log && rm -f talos-os-upgrade-pre.log; fi"
  }
}

resource "terraform_data" "upgrade_kubernetes" {
  triggers_replace = [
    "lifecycle-v2",
    var.kubernetes_version,
    {
      for name, node in local.nodes :
      name => split("/", node.ip_address)[0]
    }
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = base64encode(templatefile("${path.module}/templates/talos_kubernetes_version_upgrade.sh.tftpl", {
        endpoint           = local.bootstrap_node
        kubernetes_version = trimprefix(var.kubernetes_version, "v")
        control_plane_ips  = join(" ", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
        detect_script_path = abspath("${path.module}/scripts/detect_cluster_state.sh")
        worker_ips         = join(" ", [for node in values(local.worker_nodes) : split("/", node.ip_address)[0]])
      }))
      TALOSCONFIG_CONTENT = data.talos_client_configuration.this.talos_config
    }

    quiet = true
  }

  depends_on = [
    terraform_data.upgrade_talos
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = "if [ -f kubernetes-upgrade.log ]; then cat kubernetes-upgrade.log && rm -f kubernetes-upgrade.log; fi"
  }
}

resource "terraform_data" "kubernetes_node_cleanup" {
  triggers_replace = [
    {
      for name, node in local.nodes :
      name => split("/", node.ip_address)[0]
    }
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = base64encode(templatefile("${path.module}/templates/kubernetes_node_cleanup.sh.tftpl", {
        expected_nodes = join(" ", [for node in values(local.nodes) : split("/", node.ip_address)[0]])
        endpoint       = local.bootstrap_node
      }))
      TALOSCONFIG_CONTENT = data.talos_client_configuration.this.talos_config
      KUBECONFIG_CONTENT  = talos_cluster_kubeconfig.this.kubeconfig_raw
    }

    quiet = true
  }

  depends_on = [
    talos_machine_configuration_apply.this,
    talos_cluster_kubeconfig.this
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = "if [ -f kubernetes-node-cleanup.log ]; then cat kubernetes-node-cleanup.log && rm -f kubernetes-node-cleanup.log; fi"
  }
}


resource "terraform_data" "upgrade_talos_post" {
  triggers_replace = [
    "lifecycle-v2",
    var.talos_version,
    {
      for name, node in local.nodes :
      name => split("/", node.ip_address)[0]
    }
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = base64encode(templatefile("${path.module}/templates/talos_os_version_upgrade.sh.tftpl", {
        endpoints          = join(",", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
        talos_version      = var.talos_version
        control_plane_ips  = join(" ", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
        detect_script_path = abspath("${path.module}/scripts/detect_cluster_state.sh")
        upgrade_phase      = "post"
        worker_ips         = join(" ", [for node in values(local.worker_nodes) : split("/", node.ip_address)[0]])
      }))
      TALOSCONFIG_CONTENT = data.talos_client_configuration.this.talos_config
    }

    quiet = true
  }

  depends_on = [
    terraform_data.kubernetes_node_cleanup
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = "if [ -f talos-os-upgrade-post.log ]; then cat talos-os-upgrade-post.log && rm -f talos-os-upgrade-post.log; fi"
  }
}

resource "terraform_data" "sync_manifests" {
  triggers_replace = [
    var.kubernetes_version,
    var.talos_version,

    nonsensitive(sha256(jsonencode({
      gateway_api              = module.gateway_api.config_patches
      ccm                      = module.talos_ccm.config_patches
      kubelet                  = module.talos_ccm.kubelet_config_patches
      metrics                  = module.metrics_server.config_patches
      cert_manager             = module.cert_manager.config_patches
      metallb                  = module.metallb.config_patches
      cilium                   = module.cilium.config_patches
      prometheus_operator_crds = local.prometheus_operator_crds_config_patches
      prometheus               = module.prometheus.config_patches
      etcd_backup              = module.etcd_backup.config_patches
      cni                      = var.cni
      flannel                  = var.flannel_backend_port
    })))
  ]

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = base64encode(templatefile("${path.module}/templates/talos_sync_manifests.sh.tftpl", {
        endpoint           = local.bootstrap_node
        kubernetes_version = trimprefix(var.kubernetes_version, "v")
        expected_nodes     = join(" ", keys(local.nodes))
        control_plane_ips  = join(",", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
        worker_ips         = join(",", [for node in values(local.worker_nodes) : split("/", node.ip_address)[0]])
      }))
      TALOSCONFIG_CONTENT = data.talos_client_configuration.this.talos_config
      KUBECONFIG_CONTENT  = talos_cluster_kubeconfig.this.kubeconfig_raw
    }
    quiet = true
  }

  depends_on = [terraform_data.upgrade_talos_post, talos_machine_configuration_apply.this]
  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]

    command = "if [ -f talos-sync-manifests.log ]; then cat talos-sync-manifests.log && rm -f talos-sync-manifests.log; fi"
  }
}

resource "terraform_data" "rebalance_addons" {
  count = var.rebalance_addons_enabled ? 1 : 0

  triggers_replace = [talos_machine_bootstrap.this.id]

  lifecycle {
    replace_triggered_by = [talos_machine_bootstrap.this]
  }

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = base64encode(replace(file("${path.module}/scripts/kubernetes_rebalance_addons.sh"), "\r\n", "\n"))
      EXPECTED_NODES       = join(" ", keys(local.nodes))
      ROLLOUT_TIMEOUT      = var.rebalance_addons_timeout
      TALOSCONFIG_CONTENT  = data.talos_client_configuration.this.talos_config
      KUBECONFIG_CONTENT   = talos_cluster_kubeconfig.this.kubeconfig_raw
      CONTROL_PLANE_IPS    = join(",", [for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]])
      WORKER_IPS           = join(",", [for node in values(local.worker_nodes) : split("/", node.ip_address)[0]])
      ENDPOINT             = local.bootstrap_node
    }
    quiet = true
  }

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]
    command     = "if [ -f kubernetes-rebalance-addons.log ]; then cat kubernetes-rebalance-addons.log && rm -f kubernetes-rebalance-addons.log; fi"
  }

  depends_on = [
    terraform_data.sync_manifests,
    helm_release.prometheus
  ]
}

resource "terraform_data" "control_plane_decommission" {
  for_each = local.control_plane_nodes

  input = {
    name             = each.key
    vm_id            = vsphere_virtual_machine.this[each.key].id
    cluster_name     = var.cluster_name
    bash_interpreter = var.bash_interpreter

    script = base64encode(replace(templatefile(
      "${path.module}/templates/node_decommission.sh.tftpl",
      {
        cluster_destroy_guard                 = var.cluster_destroy_guard
        node_drain_delete_emptydir_data_guard = var.node_drain_delete_emptydir_data_guard
        vm_id                                 = vsphere_virtual_machine.this[each.key].id
        node_name                             = each.key
        node_ip                               = split("/", each.value.ip_address)[0]
        journal_id                            = terraform_data.decommission_journal[each.key].id
        node_role                             = "controlplane"
        cluster_name                          = var.cluster_name

        control_plane_ips = join(" ", [
          for node in values(local.control_plane_nodes) :
          split("/", node.ip_address)[0]
        ])
      }
    ), "\r\n", "\n"))
  }

  store {
    input = {
      talosconfig = data.talos_client_configuration.this.talos_config
      kubeconfig  = talos_cluster_kubeconfig.this.kubeconfig_raw
    }

    sensitive = true
    replace   = false
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = [self.input.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = self.input.script
      TALOSCONFIG_CONTENT  = self.store.sensitive_output.talosconfig
      KUBECONFIG_CONTENT   = self.store.sensitive_output.kubeconfig
    }

    quiet = true
  }
  provisioner "local-exec" {
    when        = destroy
    interpreter = [self.input.bash_interpreter, "-c"]

    command = "if [ -f 'decommission-${self.input.name}.log' ]; then cat 'decommission-${self.input.name}.log' && rm -f 'decommission-${self.input.name}.log'; fi"
  }
}

resource "terraform_data" "worker_decommission" {
  for_each = local.worker_nodes

  input = {
    name             = each.key
    vm_id            = vsphere_virtual_machine.this[each.key].id
    cluster_name     = var.cluster_name
    bash_interpreter = var.bash_interpreter

    script = base64encode(replace(templatefile(
      "${path.module}/templates/node_decommission.sh.tftpl",
      {
        cluster_destroy_guard                 = var.cluster_destroy_guard
        node_drain_delete_emptydir_data_guard = var.node_drain_delete_emptydir_data_guard
        vm_id                                 = vsphere_virtual_machine.this[each.key].id
        node_name                             = each.key
        journal_id                            = ""
        node_ip                               = split("/", each.value.ip_address)[0]
        node_role                             = "worker"
        cluster_name                          = var.cluster_name

        control_plane_ips = join(" ", [
          for node in values(local.control_plane_nodes) :
          split("/", node.ip_address)[0]
        ])
      }
    ), "\r\n", "\n"))
  }

  store {
    input = {
      talosconfig = data.talos_client_configuration.this.talos_config
      kubeconfig  = talos_cluster_kubeconfig.this.kubeconfig_raw
    }

    sensitive = true
    replace   = false
  }

  depends_on = [
    terraform_data.control_plane_decommission
  ]

  provisioner "local-exec" {
    when        = destroy
    interpreter = [self.input.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077
      script_file=$(mktemp)
      trap 'rm -f "$script_file"' EXIT
      printf '%s' "$LIFECYCLE_SCRIPT_B64" | base64 -d > "$script_file"
      unset LIFECYCLE_SCRIPT_B64
      bash -n "$script_file"
      bash "$script_file"
    EOT

    environment = {
      LIFECYCLE_SCRIPT_B64 = self.input.script
      TALOSCONFIG_CONTENT  = self.store.sensitive_output.talosconfig
      KUBECONFIG_CONTENT   = self.store.sensitive_output.kubeconfig
    }

    quiet = true
  }
  provisioner "local-exec" {
    when        = destroy
    interpreter = [self.input.bash_interpreter, "-c"]

    command = "if [ -f 'decommission-${self.input.name}.log' ]; then cat 'decommission-${self.input.name}.log' && rm -f 'decommission-${self.input.name}.log'; fi"
  }
}

resource "terraform_data" "decommission_journal" {
  for_each = local.control_plane_nodes

  input = {
    bash_interpreter = var.bash_interpreter
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = [self.input.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail

      for journal in ".terraform/decommission-$JOURNAL_ID-"*.members ".terraform/decommission-$JOURNAL_ID-"*.members.tmp; do
        [[ -e "$journal" ]] || continue
        printf 'Removing decommission journal: %s\n' "$journal"
        rm -f -- "$journal"
      done
    EOT

    environment = {
      JOURNAL_ID = self.id
    }
  }
}

resource "terraform_data" "cni_guard" {
  input = var.cni

  lifecycle {
    ignore_changes = [input]

    postcondition {
      condition = self.input == var.cni

      error_message = <<-EOT
        Changing the CNI of an existing cluster is not supported.

        Current cluster CNI: ${self.input}
        Requested CNI: ${var.cni}

        Destroy and recreate the cluster to change the CNI.
      EOT
    }
  }
}
