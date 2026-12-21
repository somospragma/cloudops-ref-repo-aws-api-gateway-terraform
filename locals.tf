############################################################################
# Locals - Nomenclatura y Transformaciones (PC-IAC-003, PC-IAC-012)
############################################################################

locals {
  # ========================================================================
  # 1. PREFIJO DE GOBERNANZA (PC-IAC-003)
  # ========================================================================
  governance_prefix = "${var.client}-${var.project}-${var.environment}"

  # ========================================================================
  # 2. TRANSFORMACIÓN DE API CONFIG
  # ========================================================================
  api_resources = {
    for key, config in var.api_config : key => {
      # Nombres (PC-IAC-003)
      name        = "${local.governance_prefix}-api-${key}"
      description = config.description

      # Endpoint
      endpoint_type                = config.endpoint_type
      vpc_endpoint_ids             = config.vpc_endpoint_ids
      disable_execute_api_endpoint = config.disable_execute_api_endpoint

      # Stage
      stage_name           = config.stage_name
      xray_tracing_enabled = config.xray_tracing_enabled

      # Logs
      access_log_destination_arn = config.access_log_destination_arn
      access_log_format = config.access_log_format != "" ? config.access_log_format : jsonencode({
        requestId      = "$context.requestId"
        ip             = "$context.identity.sourceIp"
        requestTime    = "$context.requestTime"
        httpMethod     = "$context.httpMethod"
        resourcePath   = "$context.resourcePath"
        status         = "$context.status"
        responseLength = "$context.responseLength"
      })

      # Compresión y media types
      minimum_compression_size = config.minimum_compression_size
      binary_media_types       = config.binary_media_types

      # Custom domain
      custom_domain_name = config.custom_domain_name
      certificate_arn    = config.certificate_arn
      base_path          = config.base_path
      create_custom_domain = config.create_custom_domain

      # CORS global
      cors = config.cors

      # CloudWatch Logs
      logs = config.logs

      # WAF
      waf_web_acl_arn = config.waf_web_acl_arn

      # Resource Policy
      resource_policy = config.resource_policy

      # VPC Link V2
      vpc_link_v2 = config.vpc_link_v2

      # Authorizers
      authorizers = config.authorizers

      # Routes
      routes = config.routes

      # API Keys
      api_keys = config.api_keys

      # Gateway responses
      gateway_responses = config.gateway_responses

      # Tags (PC-IAC-004)
      tags = merge(
        { Name = "${local.governance_prefix}-api-${key}" },
        config.additional_tags
      )
    }
  }

  # ========================================================================
  # 3. FLATTEN DE RUTAS PARA for_each (PC-IAC-012)
  # ========================================================================
  routes_flat = flatten([
    for api_key, api in local.api_resources : [
      for route_path, route in api.routes : {
        api_key            = api_key
        route_path         = route_path
        route_key          = "${api_key}:${replace(replace(replace(route_path, "/", "-"), "{", ""), "}", "")}"
        methods            = route.methods
        integration_type   = route.integration_type
        authorization      = route.authorization
        authorizer_key     = route.authorizer_key
        api_key_required   = route.api_key_required
        lambda_arn         = route.lambda_arn
        backend_url        = route.backend_url
        vpc_link_id        = route.vpc_link_id
        integration_target = route.integration_target
        mock_status_code   = route.mock_status_code
        mock_response      = route.mock_response
        http_url           = route.http_url
        http_method        = route.http_method
        request_parameters = route.request_parameters
        integration_request_parameters = route.integration_request_parameters
        cors_enabled       = route.cors_enabled
        cors_config        = api.cors
      }
    ]
  ])

  # Mapa de rutas para for_each
  routes_map = {
    for route in local.routes_flat : route.route_key => merge(route, {
      path_depth = length(split("/", trimprefix(route.route_path, "/"))) - 1
    })
  }

  # ========================================================================
  # 4. FLATTEN DE MÉTODOS (cada ruta puede tener múltiples métodos)
  # ========================================================================
  methods_flat = flatten([
    for route_key, route in local.routes_map : [
      for method in route.methods : {
        api_key                 = route.api_key
        route_key               = route_key
        route_path              = route.route_path
        method_key              = "${route_key}:${method}"
        http_method             = method
        integration_type        = route.integration_type
        authorization           = route.authorization
        authorizer_key          = route.authorizer_key
        api_key_required        = route.api_key_required
        lambda_arn              = route.lambda_arn
        backend_url             = route.backend_url
        vpc_link_id             = route.vpc_link_id
        integration_target      = route.integration_target
        mock_status_code        = route.mock_status_code
        mock_response           = route.mock_response
        http_url                = route.http_url
        http_method_integration = route.http_method
        request_parameters      = route.request_parameters
        integration_request_parameters = route.integration_request_parameters
        # Calcular depth del path para lookup de recursos
        path_depth = length(split("/", trimprefix(route.route_path, "/"))) - 1
      }
    ]
  ])

  # Mapa de métodos para for_each
  methods_map = {
    for method in local.methods_flat : method.method_key => merge(method, {
      # Parámetros de la petición de integración: mapeo automático de {proxy+} + los definidos por el consumidor
      integration_params = merge(
        contains(["VPC_LINK", "HTTP"], method.integration_type) && strcontains(method.route_path, "{proxy+}")
        ? { "integration.request.path.proxy" = "method.request.path.proxy" } : {},
        method.integration_request_parameters
      )
    })
  }

  # ========================================================================
  # 4b. GATEWAY RESPONSES
  # ========================================================================
  gateway_responses_map = merge([
    for api_key, api in local.api_resources : {
      for response_type, response in api.gateway_responses :
      "${api_key}:${response_type}" => merge(response, {
        api_key       = api_key
        response_type = response_type
      })
    }
  ]...)

  # ========================================================================
  # 5. FLATTEN DE AUTHORIZERS
  # ========================================================================
  authorizers_flat = flatten([
    for api_key, api in local.api_resources : [
      for auth_key, auth in api.authorizers : {
        api_key                          = api_key
        auth_key                         = auth_key
        authorizer_key                   = "${api_key}:${auth_key}"
        name                             = "${local.governance_prefix}-authorizer-${auth_key}"
        type                             = auth.type
        provider_arns                    = auth.provider_arns
        authorizer_uri                   = auth.authorizer_uri
        authorizer_credentials           = auth.authorizer_credentials
        authorizer_result_ttl_in_seconds = auth.authorizer_result_ttl_in_seconds
        identity_source                  = auth.identity_source
        identity_validation_expression   = auth.identity_validation_expression
      }
    ]
  ])

  authorizers_map = {
    for auth in local.authorizers_flat : auth.authorizer_key => auth
  }

  # ========================================================================
  # 6. FLATTEN DE API KEYS Y USAGE PLANS
  # ========================================================================
  api_keys_flat = flatten([
    for api_key, api in local.api_resources : [
      for key_name, key_config in api.api_keys : {
        api_key      = api_key
        key_name     = key_name
        key_key      = "${api_key}:${key_name}"
        name         = "${local.governance_prefix}-apikey-${key_name}"
        description  = key_config.description
        enabled      = key_config.enabled
        rate_limit   = key_config.rate_limit
        burst_limit  = key_config.burst_limit
        quota_limit  = key_config.quota_limit
        quota_period = key_config.quota_period
      }
    ]
  ])

  api_keys_map = {
    for key in local.api_keys_flat : key.key_key => key
  }

  # ========================================================================
  # 7. VPC LINKS V2 A CREAR (uno por API con vpc_link_v2.create = true)
  # ========================================================================
  vpc_links_v2_to_create = {
    for api_key, api in local.api_resources : api_key => {
      name       = api.vpc_link_v2.name != "" ? api.vpc_link_v2.name : "${local.governance_prefix}-vpclink-${api_key}"
      subnet_ids = api.vpc_link_v2.subnet_ids
      tags       = merge(api.tags, { Name = api.vpc_link_v2.name != "" ? api.vpc_link_v2.name : "${local.governance_prefix}-vpclink-${api_key}" })
    } if api.vpc_link_v2.create
  }

  # Security group que crea el módulo para el VPC link V2 (si no se pasan security_group_ids).
  vpc_link_v2_security_groups = {
    for api_key, api in local.api_resources : api_key => {
      name               = "${local.governance_prefix}-sg-vpclink-${api_key}"
      vpc_id             = api.vpc_link_v2.vpc_id
      egress_cidr_blocks = api.vpc_link_v2.egress_cidr_blocks
      egress_ports       = api.vpc_link_v2.egress_ports
      tags               = merge(api.tags, { Name = "${local.governance_prefix}-sg-vpclink-${api_key}" })
    } if api.vpc_link_v2.create && length(api.vpc_link_v2.security_group_ids) == 0 && api.vpc_link_v2.create_security_group
  }

  # Una regla de salida por API, puerto y CIDR, para el security group del VPC link V2.
  vpc_link_v2_egress_rules = {
    for rule in flatten([
      for api_key, sg in local.vpc_link_v2_security_groups : [
        for pair in setproduct(sg.egress_ports, sg.egress_cidr_blocks) : {
          key     = "${api_key}:${pair[0]}:${pair[1]}"
          api_key = api_key
          port    = pair[0]
          cidr    = pair[1]
        }
      ]
    ]) : rule.key => rule
  }

  # ========================================================================
  # 8. CORS OPTIONS METHODS (para rutas con CORS habilitado)
  # ========================================================================
  cors_options_methods = {
    for route_key, route in local.routes_map : route_key => route
    if route.cors_enabled || (route.cors_config != null && route.cors_config.enabled)
  }

  # ========================================================================
  # 9. RECURSOS DE PATH (extraer paths únicos)
  # ========================================================================
  # Extraer todos los segmentos de path necesarios
  path_segments = flatten([
    for route_key, route in local.routes_map : [
      for i, segment in split("/", trimprefix(route.route_path, "/")) : {
        api_key      = route.api_key
        full_path    = route.route_path
        segment      = segment
        depth        = i
        parent_path  = i == 0 ? "" : join("/", slice(split("/", trimprefix(route.route_path, "/")), 0, i))
        resource_key = "${route.api_key}:${join("/", slice(split("/", trimprefix(route.route_path, "/")), 0, i + 1))}"
      } if segment != ""
    ]
  ])

  # Mapa único de recursos de path
  path_resources_map = {
    for segment in local.path_segments : segment.resource_key => segment...
  }

  # Aplanar a un solo elemento por key
  path_resources = {
    for key, segments in local.path_resources_map : key => segments[0]
  }

  # ========================================================================
  # 10. SEPARAR PATHS POR NIVEL DE PROFUNDIDAD (5 niveles)
  # ========================================================================
  path_resources_level_0 = {
    for key, res in local.path_resources : key => res if res.depth == 0
  }
  path_resources_level_1 = {
    for key, res in local.path_resources : key => res if res.depth == 1
  }
  path_resources_level_2 = {
    for key, res in local.path_resources : key => res if res.depth == 2
  }
  path_resources_level_3 = {
    for key, res in local.path_resources : key => res if res.depth == 3
  }
  path_resources_level_4 = {
    for key, res in local.path_resources : key => res if res.depth == 4
  }

  # ========================================================================
  # 11. CLOUDWATCH LOG GROUPS
  # ========================================================================
  log_groups_to_create = {
    for key, api in local.api_resources : key => {
      name              = "API-Gateway-Execution-Logs_${aws_api_gateway_rest_api.this[key].id}/${api.stage_name}"
      retention_in_days = api.logs.retention_in_days
      kms_key_id        = api.logs.kms_key_id
      tags              = api.tags
    } if api.logs.enabled
  }

  # ========================================================================
  # 12. RESOURCE POLICIES
  # ========================================================================
  # Policy por defecto (permisivo) cuando enabled=true pero no se pasa policy_document
  default_resource_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "execute-api:Invoke"
        Resource  = "execute-api:/*"
      }
    ]
  })

  resource_policies_to_create = {
    for key, api in local.api_resources : key => {
      policy = api.resource_policy.policy_document != "" ? api.resource_policy.policy_document : local.default_resource_policy
    } if api.resource_policy.enabled
  }

  # ========================================================================
  # 13. CLOUDWATCH LOGS ROLE (identificador único por proyecto)
  # ========================================================================
  # Obtener la primera key de las APIs que tienen logs habilitados (para el nombre del rol)
  # Esto evita conflictos entre diferentes proyectos Terraform que usen este módulo
  first_api_with_logs = try(
    [for k, v in local.api_resources : k if v.logs.enabled][0],
    ""
  )
}
