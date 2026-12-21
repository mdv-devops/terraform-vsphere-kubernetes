resource "tls_private_key" "etcd_client" {
  count = var.prometheus_enabled ? 1 : 0

  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_cert_request" "etcd_client" {
  count = var.prometheus_enabled ? 1 : 0

  private_key_pem = tls_private_key.etcd_client[0].private_key_pem

  subject {
    common_name  = "prometheus-etcd-client"
    organization = "monitoring"
  }
}

resource "tls_locally_signed_cert" "etcd_client" {
  count = var.prometheus_enabled ? 1 : 0

  cert_request_pem = tls_cert_request.etcd_client[0].cert_request_pem

  ca_cert_pem        = var.etcd_ca_cert
  ca_private_key_pem = var.etcd_ca_key

  validity_period_hours = 43800
  early_renewal_hours   = 2160

  is_ca_certificate = false

  allowed_uses = [
    "digital_signature",
    "client_auth"
  ]
}
