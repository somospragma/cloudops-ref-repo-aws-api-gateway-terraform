############################################################################
# Outputs Granulares (PC-IAC-007)
############################################################################

# ========================================================================
# REST API
# ========================================================================
output "rest_api_ids" {
  description = "Mapa de IDs de las REST APIs creadas"
  value = {
    for key, api in aws_api_gateway_rest_api.this : key => api.id
  }
}

output "rest_api_arns" {
  description = "Mapa de ARNs de las REST APIs creadas"
  value = {
    for key, api in aws_api_gateway_rest_api.this : key => api.arn
  }
}

output "execution_arns" {
  description = "Mapa de Execution ARNs de las REST APIs"
  value = {
    for key, api in aws_api_gateway_rest_api.this : key => api.execution_arn
  }
}

output "root_resource_ids" {
  description = "Mapa de Root Resource IDs de las REST APIs"
  value = {
    for key, api in aws_api_gateway_rest_api.this : key => api.root_resource_id
  }
}

# ========================================================================
# STAGE
# ========================================================================
output "invoke_urls" {
  description = "Mapa de URLs de invocación de las APIs"
  value = {
    for key, stage in aws_api_gateway_stage.this : key => stage.invoke_url
  }
}

output "stage_arns" {
  description = "Mapa de ARNs de los stages"
  value = {
    for key, stage in aws_api_gateway_stage.this : key => stage.arn
  }
}

output "stage_names" {
  description = "Mapa de nombres de los stages"
  value = {
    for key, stage in aws_api_gateway_stage.this : key => stage.stage_name
  }
}

# ========================================================================
# DEPLOYMENT
# ========================================================================
output "deployment_ids" {
  description = "Mapa de IDs de los deployments"
  value = {
    for key, deployment in aws_api_gateway_deployment.this : key => deployment.id
  }
}

# ========================================================================
# AUTHORIZERS
# ========================================================================
output "authorizer_ids" {
  description = "Mapa de IDs de los authorizers creados"
  value = {
    for key, auth in aws_api_gateway_authorizer.this : key => auth.id
  }
}

# ========================================================================
# API KEYS
# ========================================================================
output "api_key_ids" {
  description = "Mapa de IDs de las API Keys creadas"
  value = {
    for key, api_key in aws_api_gateway_api_key.this : key => api_key.id
  }
}

output "api_key_values" {
  description = "Mapa de valores de las API Keys (sensible)"
  value = {
    for key, api_key in aws_api_gateway_api_key.this : key => api_key.value
  }
  sensitive = true
}

# ========================================================================
# USAGE PLANS
# ========================================================================
output "usage_plan_ids" {
  description = "Mapa de IDs de los Usage Plans creados"
  value = {
    for key, plan in aws_api_gateway_usage_plan.this : key => plan.id
  }
}

# ========================================================================
# VPC LINKS V2
# ========================================================================
output "vpc_link_v2_ids" {
  description = "Mapa de IDs de los VPC links V2 creados, por API."
  value = {
    for key, vpc_link in aws_apigatewayv2_vpc_link.this : key => vpc_link.id
  }
}

output "vpc_link_v2_arns" {
  description = "Mapa de ARNs de los VPC links V2 creados, por API."
  value = {
    for key, vpc_link in aws_apigatewayv2_vpc_link.this : key => vpc_link.arn
  }
}

output "vpc_link_v2_security_group_ids" {
  description = "Security groups de cada VPC link V2, por API. El security group del ALB o NLB debe admitir entrada desde ellos."
  value = {
    for key, vpc_link in aws_apigatewayv2_vpc_link.this : key => vpc_link.security_group_ids
  }
}

# ========================================================================
# CUSTOM DOMAIN
# ========================================================================
output "custom_domain_names" {
  description = "Mapa de información de dominios personalizados"
  value = {
    for key, domain in aws_api_gateway_domain_name.this : key => {
      domain_name            = domain.domain_name
      regional_domain_name   = domain.regional_domain_name
      regional_zone_id       = domain.regional_zone_id
      cloudfront_domain_name = domain.cloudfront_domain_name
      cloudfront_zone_id     = domain.cloudfront_zone_id
    }
  }
}

output "base_path_mappings" {
  description = "Mapeos de base path creados: dominio, base path y stage por API"
  value = {
    for key, mapping in aws_api_gateway_base_path_mapping.this : key => {
      domain_name = mapping.domain_name
      base_path   = mapping.base_path
      stage_name  = mapping.stage_name
    }
  }
}

# ========================================================================
# RECURSOS (para referencia) - 5 niveles
# ========================================================================
output "resource_ids" {
  description = "Mapa de IDs de los recursos (paths) creados - soporta hasta 5 niveles"
  value = merge(
    { for key, resource in aws_api_gateway_resource.level_0 : key => resource.id },
    { for key, resource in aws_api_gateway_resource.level_1 : key => resource.id },
    { for key, resource in aws_api_gateway_resource.level_2 : key => resource.id },
    { for key, resource in aws_api_gateway_resource.level_3 : key => resource.id },
    { for key, resource in aws_api_gateway_resource.level_4 : key => resource.id }
  )
}

# ========================================================================
# CLOUDWATCH LOG GROUPS
# ========================================================================
output "log_group_arns" {
  description = "Mapa de ARNs de los Log Groups creados para Access Logs"
  value = {
    for key, log_group in aws_cloudwatch_log_group.api_gateway : key => log_group.arn
  }
}

output "log_group_names" {
  description = "Mapa de nombres de los Log Groups creados"
  value = {
    for key, log_group in aws_cloudwatch_log_group.api_gateway : key => log_group.name
  }
}

# ========================================================================
# WAF ASSOCIATIONS
# ========================================================================
output "waf_associations" {
  description = "Mapa de asociaciones WAF Web ACL"
  value = {
    for key, assoc in aws_wafv2_web_acl_association.this : key => {
      resource_arn = assoc.resource_arn
      web_acl_arn  = assoc.web_acl_arn
    }
  }
}

# ========================================================================
# OUTPUT CONSOLIDADO
# ========================================================================
output "apis" {
  description = "Mapa consolidado con toda la información de las APIs"
  value = {
    for key in keys(var.api_config) : key => {
      rest_api_id      = aws_api_gateway_rest_api.this[key].id
      rest_api_arn     = aws_api_gateway_rest_api.this[key].arn
      execution_arn    = aws_api_gateway_rest_api.this[key].execution_arn
      root_resource_id = aws_api_gateway_rest_api.this[key].root_resource_id
      invoke_url       = aws_api_gateway_stage.this[key].invoke_url
      stage_arn        = aws_api_gateway_stage.this[key].arn
      stage_name       = aws_api_gateway_stage.this[key].stage_name
      deployment_id    = aws_api_gateway_deployment.this[key].id
    }
  }
}
