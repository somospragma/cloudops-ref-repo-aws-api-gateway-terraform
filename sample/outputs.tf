############################################################################
# Outputs del Ejemplo (PC-IAC-007)
############################################################################
output "invoke_url" {
  description = "URL base de la API"
  value       = module.api_gateway.invoke_urls["main"]
}

output "rest_api_id" {
  description = "ID de la REST API"
  value       = module.api_gateway.rest_api_ids["main"]
}

output "vpc_link_v2_id" {
  description = "ID del VPC link V2"
  value       = module.api_gateway.vpc_link_v2_ids["main"]
}

output "vpc_link_v2_security_group_ids" {
  description = "Security groups del VPC link V2. El security group del ALB debe admitir entrada desde ellos."
  value       = module.api_gateway.vpc_link_v2_security_group_ids["main"]
}

output "api_key_id" {
  description = "ID de la API key. Valor: aws apigateway get-api-key --api-key <id> --include-value"
  value       = module.api_gateway.api_key_ids["main:consumidor"]
}
