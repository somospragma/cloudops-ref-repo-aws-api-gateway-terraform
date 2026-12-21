############################################################################
# API Gateway REST API - Terraform Nativo (PC-IAC-010: for_each obligatorio)
# Soporta hasta 5 niveles de profundidad en paths
############################################################################

# ========================================================================
# VPC LINK V2 (Opcional) — integración privada con un ALB o NLB de la VPC
# ========================================================================
# Security group del VPC link: solo salida, hacia los balanceadores (egress_cidr_blocks y egress_ports).
# El security group del ALB debe admitir entrada desde este security group (output vpc_link_v2_security_group_ids).
resource "aws_security_group" "vpc_link_v2" {
  provider = aws.project
  for_each = local.vpc_link_v2_security_groups

  name        = each.value.name
  description = "VPC link V2 de API Gateway: salida hacia los balanceadores privados"
  vpc_id      = each.value.vpc_id

  tags = each.value.tags
}

resource "aws_vpc_security_group_egress_rule" "vpc_link_v2" {
  provider = aws.project
  for_each = local.vpc_link_v2_egress_rules

  security_group_id = aws_security_group.vpc_link_v2[each.value.api_key].id
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
  cidr_ipv4         = each.value.cidr
  description       = "Salida del VPC link V2 hacia los balanceadores (${each.value.cidr}:${each.value.port})"
}

resource "aws_apigatewayv2_vpc_link" "this" {
  provider = aws.project
  for_each = local.vpc_links_v2_to_create

  name       = each.value.name
  subnet_ids = each.value.subnet_ids
  security_group_ids = length(local.api_resources[each.key].vpc_link_v2.security_group_ids) > 0 ? (
    local.api_resources[each.key].vpc_link_v2.security_group_ids
  ) : [aws_security_group.vpc_link_v2[each.key].id]

  tags = each.value.tags
}

# ========================================================================
# REST API
# ========================================================================
resource "aws_api_gateway_rest_api" "this" {
  provider = aws.project
  for_each = local.api_resources

  name        = each.value.name
  description = each.value.description

  endpoint_configuration {
    types            = [each.value.endpoint_type]
    vpc_endpoint_ids = each.value.endpoint_type == "PRIVATE" ? each.value.vpc_endpoint_ids : null
  }

  disable_execute_api_endpoint = each.value.disable_execute_api_endpoint
  minimum_compression_size     = each.value.minimum_compression_size >= 0 ? each.value.minimum_compression_size : null
  binary_media_types           = length(each.value.binary_media_types) > 0 ? each.value.binary_media_types : null

  tags = each.value.tags

  lifecycle {
    create_before_destroy = true
  }
}

# ========================================================================
# AUTHORIZERS (Cognito o Lambda)
# ========================================================================
resource "aws_api_gateway_authorizer" "this" {
  provider = aws.project
  for_each = local.authorizers_map

  name        = each.value.name
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  type        = each.value.type

  # Para Cognito
  provider_arns = each.value.type == "COGNITO_USER_POOLS" ? each.value.provider_arns : null

  # Para Lambda Authorizer
  authorizer_uri                   = contains(["TOKEN", "REQUEST"], each.value.type) ? each.value.authorizer_uri : null
  authorizer_credentials           = each.value.authorizer_credentials != "" ? each.value.authorizer_credentials : null
  authorizer_result_ttl_in_seconds = each.value.authorizer_result_ttl_in_seconds
  identity_source                  = each.value.identity_source
  identity_validation_expression   = each.value.identity_validation_expression != "" ? each.value.identity_validation_expression : null
}

# ========================================================================
# API GATEWAY RESOURCES (Paths) - 5 Niveles de Profundidad
# ========================================================================

# Nivel 0: /resource (directamente bajo root)
resource "aws_api_gateway_resource" "level_0" {
  provider = aws.project
  for_each = { for key, res in local.path_resources : key => res if res.depth == 0 }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  parent_id   = aws_api_gateway_rest_api.this[each.value.api_key].root_resource_id
  path_part   = each.value.segment
}

# Nivel 1: /resource/child
resource "aws_api_gateway_resource" "level_1" {
  provider = aws.project
  for_each = { for key, res in local.path_resources : key => res if res.depth == 1 }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  parent_id   = aws_api_gateway_resource.level_0["${each.value.api_key}:${each.value.parent_path}"].id
  path_part   = each.value.segment

  depends_on = [aws_api_gateway_resource.level_0]
}

# Nivel 2: /resource/child/grandchild
resource "aws_api_gateway_resource" "level_2" {
  provider = aws.project
  for_each = { for key, res in local.path_resources : key => res if res.depth == 2 }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  parent_id   = aws_api_gateway_resource.level_1["${each.value.api_key}:${each.value.parent_path}"].id
  path_part   = each.value.segment

  depends_on = [aws_api_gateway_resource.level_1]
}

# Nivel 3: /resource/child/grandchild/great
resource "aws_api_gateway_resource" "level_3" {
  provider = aws.project
  for_each = { for key, res in local.path_resources : key => res if res.depth == 3 }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  parent_id   = aws_api_gateway_resource.level_2["${each.value.api_key}:${each.value.parent_path}"].id
  path_part   = each.value.segment

  depends_on = [aws_api_gateway_resource.level_2]
}

# Nivel 4: /resource/child/grandchild/great/greatest
resource "aws_api_gateway_resource" "level_4" {
  provider = aws.project
  for_each = { for key, res in local.path_resources : key => res if res.depth == 4 }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  parent_id   = aws_api_gateway_resource.level_3["${each.value.api_key}:${each.value.parent_path}"].id
  path_part   = each.value.segment

  depends_on = [aws_api_gateway_resource.level_3]
}

# ========================================================================
# API GATEWAY METHODS
# ========================================================================
resource "aws_api_gateway_method" "this" {
  provider = aws.project
  for_each = local.methods_map

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = each.value.http_method

  authorization = each.value.authorization
  authorizer_id = each.value.authorization != "NONE" && each.value.authorizer_key != "" ? (
    aws_api_gateway_authorizer.this["${each.value.api_key}:${each.value.authorizer_key}"].id
  ) : null
  api_key_required = each.value.api_key_required

  # Para rutas greedy ({proxy+}) se agrega automáticamente el path param del
  # proxy, necesario para reenviar el sub-path al backend. Se combina con los
  # request_parameters que el consumidor haya definido.
  request_parameters = merge(
    length(each.value.request_parameters) > 0 ? each.value.request_parameters : {},
    strcontains(each.value.route_path, "{proxy+}") ? { "method.request.path.proxy" = true } : {}
  )

  depends_on = [
    aws_api_gateway_resource.level_0,
    aws_api_gateway_resource.level_1,
    aws_api_gateway_resource.level_2,
    aws_api_gateway_resource.level_3,
    aws_api_gateway_resource.level_4,
  ]
}

# ========================================================================
# API GATEWAY INTEGRATIONS
# ========================================================================
resource "aws_api_gateway_integration" "this" {
  provider = aws.project
  for_each = local.methods_map

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = aws_api_gateway_method.this[each.key].http_method

  type = each.value.integration_type == "LAMBDA" ? "AWS_PROXY" : (
    each.value.integration_type == "VPC_LINK" ? "HTTP_PROXY" : (
      each.value.integration_type == "HTTP" ? "HTTP_PROXY" : "MOCK"
    )
  )

  integration_http_method = each.value.integration_type == "LAMBDA" ? "POST" : (
    each.value.integration_type == "MOCK" ? null : each.value.http_method_integration
  )
  # Proxy passthrough: si la ruta es greedy ({proxy+}), reenvía el sub-path al
  # backend agregando /{proxy} al uri. Aplica a VPC_LINK y HTTP.
  uri = each.value.integration_type == "LAMBDA" ? (
    can(regex("^arn:aws:apigateway:", each.value.lambda_arn)) ? each.value.lambda_arn : (
      "arn:aws:apigateway:${var.region}:lambda:path/2015-03-31/functions/${each.value.lambda_arn}/invocations"
    )
    ) : (
    each.value.integration_type == "VPC_LINK" ? (
      strcontains(each.value.route_path, "{proxy+}") ? "${each.value.backend_url}/{proxy}" : each.value.backend_url
      ) : (
      each.value.integration_type == "HTTP" ? (
        strcontains(each.value.route_path, "{proxy+}") ? "${each.value.http_url}/{proxy}" : each.value.http_url
      ) : null
    )
  )

  # VPC link V2: connection_id es el VPC link (el de la ruta o el que crea la API) e integration_target el
  # ARN del ALB o NLB. El uri (backend_url) define el header Host y el path que recibe el balanceador.
  connection_type = each.value.integration_type == "VPC_LINK" ? "VPC_LINK" : null
  connection_id = each.value.integration_type == "VPC_LINK" ? (
    each.value.vpc_link_id != "" ? each.value.vpc_link_id : aws_apigatewayv2_vpc_link.this[each.value.api_key].id
  ) : null
  integration_target = each.value.integration_type == "VPC_LINK" ? each.value.integration_target : null

  # Proxy passthrough: mapea el path capturado por {proxy+} hacia el backend.
  # Se combina con integration_request_parameters (ej. headers desde context.authorizer.*).
  request_parameters = length(each.value.integration_params) > 0 ? each.value.integration_params : null

  request_templates = each.value.integration_type == "MOCK" ? {
    "application/json" = "{\"statusCode\": ${each.value.mock_status_code}}"
  } : null

  timeout_milliseconds = 29000

  depends_on = [aws_api_gateway_method.this]
}

# ========================================================================
# MOCK INTEGRATION RESPONSE
# ========================================================================
resource "aws_api_gateway_method_response" "mock" {
  provider = aws.project
  for_each = { for key, method in local.methods_map : key => method if method.integration_type == "MOCK" }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = aws_api_gateway_method.this[each.key].http_method
  status_code = tostring(each.value.mock_status_code)

  depends_on = [aws_api_gateway_method.this]
}

resource "aws_api_gateway_integration_response" "mock" {
  provider = aws.project
  for_each = { for key, method in local.methods_map : key => method if method.integration_type == "MOCK" }

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = aws_api_gateway_method.this[each.key].http_method
  status_code = aws_api_gateway_method_response.mock[each.key].status_code

  response_templates = {
    "application/json" = each.value.mock_response
  }

  depends_on = [aws_api_gateway_integration.this]
}

# ========================================================================
# CORS OPTIONS METHODS
# ========================================================================
resource "aws_api_gateway_method" "cors" {
  provider = aws.project
  for_each = local.cors_options_methods

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method   = "OPTIONS"
  authorization = "NONE"

  depends_on = [
    aws_api_gateway_resource.level_0,
    aws_api_gateway_resource.level_1,
    aws_api_gateway_resource.level_2,
    aws_api_gateway_resource.level_3,
    aws_api_gateway_resource.level_4,
  ]
}

resource "aws_api_gateway_integration" "cors" {
  provider = aws.project
  for_each = local.cors_options_methods

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = aws_api_gateway_method.cors[each.key].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }

  depends_on = [aws_api_gateway_method.cors]
}

resource "aws_api_gateway_method_response" "cors" {
  provider = aws.project
  for_each = local.cors_options_methods

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
    "method.response.header.Access-Control-Max-Age"       = true
  }

  depends_on = [aws_api_gateway_method.cors]
}

resource "aws_api_gateway_integration_response" "cors" {
  provider = aws.project
  for_each = local.cors_options_methods

  rest_api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
  resource_id = (
    each.value.path_depth == 0 ? aws_api_gateway_resource.level_0["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 1 ? aws_api_gateway_resource.level_1["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 2 ? aws_api_gateway_resource.level_2["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    each.value.path_depth == 3 ? aws_api_gateway_resource.level_3["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id :
    aws_api_gateway_resource.level_4["${each.value.api_key}:${trimprefix(each.value.route_path, "/")}"].id
  )
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = aws_api_gateway_method_response.cors[each.key].status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'${join(",", each.value.cors_config.allowed_headers)}'"
    "method.response.header.Access-Control-Allow-Methods" = "'${join(",", each.value.cors_config.allowed_methods)}'"
    "method.response.header.Access-Control-Allow-Origin"  = "'${join(",", each.value.cors_config.allowed_origins)}'"
    "method.response.header.Access-Control-Max-Age"       = "'${each.value.cors_config.max_age}'"
  }

  depends_on = [aws_api_gateway_integration.cors]
}

# ========================================================================
# GATEWAY RESPONSES (respuestas de error propias de API Gateway)
# ========================================================================
resource "aws_api_gateway_gateway_response" "this" {
  provider = aws.project
  for_each = local.gateway_responses_map

  rest_api_id   = aws_api_gateway_rest_api.this[each.value.api_key].id
  response_type = each.value.response_type
  status_code   = each.value.status_code

  response_templates  = length(each.value.response_templates) > 0 ? each.value.response_templates : null
  response_parameters = length(each.value.response_parameters) > 0 ? each.value.response_parameters : null
}

# ========================================================================
# DEPLOYMENT
# ========================================================================
resource "aws_api_gateway_deployment" "this" {
  provider = aws.project
  for_each = local.api_resources

  rest_api_id = aws_api_gateway_rest_api.this[each.key].id

  # El hash incluye los ATRIBUTOS (no solo .id) de método e integración, para
  # que un cambio de uri, request_parameters, http_method, type o connection
  # dispare un nuevo deployment. Con solo .id, modificar atributos (ej. el
  # proxy passthrough) no redesplegaba el stage y servía la versión vieja.
  triggers = {
    redeployment = sha1(jsonencode([
      [for k, v in aws_api_gateway_resource.level_0 : v.id if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_resource.level_1 : v.id if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_resource.level_2 : v.id if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_resource.level_3 : v.id if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_resource.level_4 : v.id if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_method.this : jsonencode({
        id                 = v.id
        authorization      = v.authorization
        authorizer_id      = v.authorizer_id
        api_key_required   = v.api_key_required
        request_parameters = v.request_parameters
      }) if startswith(k, "${each.key}:")],
      # jsonencode acepta nulos: una ruta MOCK no tiene uri ni connection_id (en la rama de origen eso rompía el plan).
      [for k, v in aws_api_gateway_integration.this : jsonencode({
        id                 = v.id
        uri                = v.uri
        type               = v.type
        connection_id      = v.connection_id
        integration_target = v.integration_target
        request_parameters = v.request_parameters
      }) if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_authorizer.this : v.id if startswith(k, "${each.key}:")],
      [for k, v in aws_api_gateway_gateway_response.this : jsonencode({
        id                  = v.id
        status_code         = v.status_code
        response_templates  = v.response_templates
        response_parameters = v.response_parameters
      }) if startswith(k, "${each.key}:")],
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.this,
    aws_api_gateway_integration_response.mock,
    aws_api_gateway_integration_response.cors,
  ]
}

# ========================================================================
# API GATEWAY ACCOUNT SETTINGS (CloudWatch Logs Role)
# Este recurso configura el rol IAM a nivel de cuenta para que API Gateway
# pueda escribir logs en CloudWatch. Solo se crea si hay logs habilitados.
# El nombre incluye el identificador de la primera API para evitar conflictos
# entre diferentes proyectos Terraform que usen este módulo.
# ========================================================================
resource "aws_iam_role" "api_gateway_cloudwatch" {
  provider = aws.project
  count    = local.first_api_with_logs != "" ? 1 : 0

  name = "${local.governance_prefix}-role-apigateway-cloudwatch-${local.first_api_with_logs}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "apigateway.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${local.governance_prefix}-role-apigateway-cloudwatch-${local.first_api_with_logs}"
    Description = "IAM Role for API Gateway CloudWatch Logs"
  }
}

resource "aws_iam_role_policy" "api_gateway_cloudwatch" {
  provider = aws.project
  count    = local.first_api_with_logs != "" ? 1 : 0

  name = "${local.governance_prefix}-policy-apigateway-cloudwatch-${local.first_api_with_logs}"
  role = aws_iam_role.api_gateway_cloudwatch[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams",
          "logs:PutLogEvents",
          "logs:GetLogEvents",
          "logs:FilterLogEvents"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_api_gateway_account" "this" {
  provider = aws.project
  count    = local.first_api_with_logs != "" ? 1 : 0

  cloudwatch_role_arn = aws_iam_role.api_gateway_cloudwatch[0].arn

  depends_on = [aws_iam_role_policy.api_gateway_cloudwatch]
}

# ========================================================================
# CLOUDWATCH LOG GROUP (para Access Logs)
# ========================================================================
resource "aws_cloudwatch_log_group" "api_gateway" {
  provider = aws.project
  for_each = {
    for key, api in local.api_resources : key => api
    if api.logs.enabled
  }

  name              = "API-Gateway-Execution-Logs_${aws_api_gateway_rest_api.this[each.key].id}/${each.value.stage_name}"
  retention_in_days = each.value.logs.retention_in_days
  kms_key_id        = each.value.logs.kms_key_id

  tags = each.value.tags
}

# ========================================================================
# STAGE
# ========================================================================
resource "aws_api_gateway_stage" "this" {
  provider = aws.project
  for_each = local.api_resources

  deployment_id = aws_api_gateway_deployment.this[each.key].id
  rest_api_id   = aws_api_gateway_rest_api.this[each.key].id
  stage_name    = each.value.stage_name

  xray_tracing_enabled = each.value.xray_tracing_enabled

  # Access Logs - usa el Log Group creado automáticamente si logs.enabled=true
  dynamic "access_log_settings" {
    for_each = each.value.logs.enabled ? [1] : (each.value.access_log_destination_arn != "" ? [1] : [])
    content {
      destination_arn = each.value.logs.enabled ? aws_cloudwatch_log_group.api_gateway[each.key].arn : each.value.access_log_destination_arn
      format          = each.value.access_log_format
    }
  }

  tags = each.value.tags

  depends_on = [
    aws_cloudwatch_log_group.api_gateway,
    aws_api_gateway_account.this
  ]
}

# ========================================================================
# API KEYS
# ========================================================================
resource "aws_api_gateway_api_key" "this" {
  provider = aws.project
  for_each = local.api_keys_map

  name        = each.value.name
  description = each.value.description
  enabled     = each.value.enabled

  tags = local.api_resources[each.value.api_key].tags
}

# ========================================================================
# USAGE PLANS
# ========================================================================
resource "aws_api_gateway_usage_plan" "this" {
  provider = aws.project
  for_each = local.api_keys_map

  name = "${local.governance_prefix}-usageplan-${each.value.key_name}"

  api_stages {
    api_id = aws_api_gateway_rest_api.this[each.value.api_key].id
    stage  = aws_api_gateway_stage.this[each.value.api_key].stage_name
  }

  throttle_settings {
    rate_limit  = each.value.rate_limit
    burst_limit = each.value.burst_limit
  }

  quota_settings {
    limit  = each.value.quota_limit
    period = each.value.quota_period
  }

  tags = local.api_resources[each.value.api_key].tags

  depends_on = [aws_api_gateway_stage.this]
}

# ========================================================================
# USAGE PLAN KEY
# ========================================================================
resource "aws_api_gateway_usage_plan_key" "this" {
  provider = aws.project
  for_each = local.api_keys_map

  key_id        = aws_api_gateway_api_key.this[each.key].id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.this[each.key].id
}

# ========================================================================
# NOTA: Los permisos Lambda se gestionan con el módulo separado
# cloudops-ref-repo-aws-lambda-permission-terraform
# Esto evita el error "for_each map includes keys derived from resource attributes"
# ========================================================================

# ========================================================================
# CUSTOM DOMAIN NAME (Opcional)
# ========================================================================
resource "aws_api_gateway_domain_name" "this" {
  provider = aws.project
  for_each = {
    for key, api in local.api_resources : key => api
    if api.custom_domain_name != "" && api.certificate_arn != "" && api.create_custom_domain
  }

  domain_name              = each.value.custom_domain_name
  regional_certificate_arn = each.value.endpoint_type == "REGIONAL" ? each.value.certificate_arn : null
  certificate_arn          = each.value.endpoint_type == "EDGE" ? each.value.certificate_arn : null

  endpoint_configuration {
    types = [each.value.endpoint_type]
  }

  tags = each.value.tags
}

# ========================================================================
# BASE PATH MAPPING
# ========================================================================
resource "aws_api_gateway_base_path_mapping" "this" {
  provider = aws.project
  # Con create_custom_domain = false el dominio existe fuera de este modulo y no hace falta certificado.
  for_each = {
    for key, api in local.api_resources : key => api
    if api.custom_domain_name != "" && (api.create_custom_domain ? api.certificate_arn != "" : true)
  }

  api_id      = aws_api_gateway_rest_api.this[each.key].id
  stage_name  = aws_api_gateway_stage.this[each.key].stage_name
  domain_name = try(aws_api_gateway_domain_name.this[each.key].domain_name, each.value.custom_domain_name)
  base_path   = each.value.base_path != "" ? each.value.base_path : null
}

# ========================================================================
# WAF WEB ACL ASSOCIATION (Opcional)
# ========================================================================
resource "aws_wafv2_web_acl_association" "this" {
  provider = aws.project
  for_each = {
    for key, api in local.api_resources : key => api
    if api.waf_web_acl_arn != ""
  }

  resource_arn = aws_api_gateway_stage.this[each.key].arn
  web_acl_arn  = each.value.waf_web_acl_arn
}

# ========================================================================
# RESOURCE POLICY (Opcional)
# ========================================================================
resource "aws_api_gateway_rest_api_policy" "this" {
  provider = aws.project
  for_each = {
    for key, api in local.api_resources : key => api
    if api.resource_policy.enabled
  }

  rest_api_id = aws_api_gateway_rest_api.this[each.key].id

  # Si no se pasa policy_document, usa el policy permisivo por defecto
  policy = each.value.resource_policy.policy_document != "" ? each.value.resource_policy.policy_document : jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "execute-api:Invoke"
        Resource  = "${aws_api_gateway_rest_api.this[each.key].execution_arn}/*"
      }
    ]
  })
}
