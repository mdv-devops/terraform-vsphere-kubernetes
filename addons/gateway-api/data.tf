data "http" "this" {
  url = "https://github.com/kubernetes-sigs/gateway-api/releases/download/${var.gateway_api_version}/standard-install.yaml"

  retry {
    attempts     = 3
    min_delay_ms = 1000
    max_delay_ms = 5000
  }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "Failed to download Gateway API manifests."
    }

    postcondition {
      condition     = strcontains(self.response_body, "kind: CustomResourceDefinition")
      error_message = "Downloaded Gateway API manifest does not contain CRDs."
    }
  }
}
