module "gateway_api" {
  source = "./addons/gateway-api"

  gateway_api_version = var.gateway_api_version
}
