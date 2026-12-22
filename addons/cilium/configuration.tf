locals {
  gateway_lb_enabled = (
    var.cilium_enabled &&
    var.cilium_gateway_api_enabled &&
    length(var.cilium_load_balancer_ip_pools) > 0
  )

  gateway_namespace  = "cilium-gateway"
  gateway_name       = "main-gateway"
  gateway_class_name = "cilium-l2"
  gateway_config     = "cilium-l2-config"

  gateway_labels = {
    "gateway-lb" = "cilium"
  }

  pool_manifests = [
    for name, pool in var.cilium_load_balancer_ip_pools : yamlencode({
      apiVersion = "cilium.io/v2"
      kind       = "CiliumLoadBalancerIPPool"

      metadata = {
        name = name
      }

      spec = merge(
        {
          blocks   = pool.blocks
          disabled = pool.disabled
        },
        pool.service_selector != null ? {
          serviceSelector = pool.service_selector
        } : {}
      )
    })
  ]

  gateway_manifests = [
    yamlencode({
      apiVersion = "v1"
      kind       = "Namespace"

      metadata = {
        name = local.gateway_namespace
      }
    }),

    yamlencode({
      apiVersion = "cilium.io/v2alpha1"
      kind       = "CiliumL2AnnouncementPolicy"

      metadata = {
        name = "gateway-l2"
      }

      spec = {
        externalIPs     = false
        loadBalancerIPs = true

        serviceSelector = {
          matchLabels = local.gateway_labels
        }

        nodeSelector = {
          matchExpressions = [
            {
              key      = "node-role.kubernetes.io/control-plane"
              operator = "DoesNotExist"
            }
          ]
        }
      }
    }),

    yamlencode({
      apiVersion = "cilium.io/v2alpha1"
      kind       = "CiliumGatewayClassConfig"

      metadata = {
        name      = local.gateway_config
        namespace = "kube-system"
      }

      spec = merge(
        {
          service = {
            type                          = "LoadBalancer"
            loadBalancerClass             = "io.cilium/l2-announcer"
            externalTrafficPolicy         = "Cluster"
            allocateLoadBalancerNodePorts = false
          }
        },
        var.cilium_gateway_access_logs_enabled ? {
          telemetry = {
            accessLogs = [
              {
                format = "JSON"
                json = {
                  timestamp      = "%START_TIME%"
                  method         = "%REQ(:METHOD)%"
                  host           = "%REQ(:AUTHORITY)%"
                  path           = "%REQ(:PATH)%"
                  protocol       = "%PROTOCOL%"
                  status         = "%RESPONSE_CODE%"
                  duration       = "%DURATION%"
                  client_ip      = "%DOWNSTREAM_REMOTE_ADDRESS_WITHOUT_PORT%"
                  upstream       = "%UPSTREAM_HOST%"
                  response_flags = "%RESPONSE_FLAGS%"
                }
              }
            ]
          }
        } : {}
      )
    }),

    yamlencode({
      apiVersion = "gateway.networking.k8s.io/v1"
      kind       = "GatewayClass"

      metadata = {
        name = local.gateway_class_name
      }

      spec = {
        controllerName = "io.cilium/gateway-controller"
        description    = "Cilium Gateway with L2 announcements"

        parametersRef = {
          group     = "cilium.io"
          kind      = "CiliumGatewayClassConfig"
          name      = local.gateway_config
          namespace = "kube-system"
        }
      }
    }),

    yamlencode({
      apiVersion = "gateway.networking.k8s.io/v1"
      kind       = "Gateway"

      metadata = {
        name      = local.gateway_name
        namespace = local.gateway_namespace
      }

      spec = {
        gatewayClassName = local.gateway_class_name

        infrastructure = {
          labels = local.gateway_labels
        }

        allowedListeners = {
          namespaces = {
            from = "Same"
          }
        }

        listeners = [
          {
            name     = "http"
            protocol = "HTTP"
            port     = 80

            allowedRoutes = {
              namespaces = {
                from = "All"
              }
            }
          }
        ]
      }
    })
  ]

  configuration_manifests = local.gateway_lb_enabled ? concat(
    local.pool_manifests,
    local.gateway_manifests
  ) : []
}
