############################################################################
# Variables de Gobernanza (PC-IAC-002)
############################################################################

variable "client" {
  description = "Nombre del cliente o unidad de negocio"
  type        = string

  validation {
    condition     = length(var.client) > 0 && length(var.client) <= 10
    error_message = "El cliente debe tener entre 1 y 10 caracteres."
  }
}

variable "project" {
  description = "Nombre del proyecto"
  type        = string

  validation {
    condition     = length(var.project) > 0 && length(var.project) <= 15
    error_message = "El proyecto debe tener entre 1 y 15 caracteres."
  }
}

variable "environment" {
  description = "Ambiente de despliegue (dev, qa, pdn)"
  type        = string

  validation {
    condition     = contains(["dev", "qa", "stg", "pdn", "prod"], var.environment)
    error_message = "El ambiente debe ser uno de: dev, qa, stg, pdn, prod."
  }
}

variable "region" {
  description = "Región de AWS"
  type        = string
  default     = "us-east-1"
}

############################################################################
# Variable de Configuración Principal - API Gateway (PC-IAC-002, PC-IAC-010)
############################################################################

variable "api_config" {
  description = <<-EOT
    Mapa de configuración de API Gateway REST APIs (Terraform nativo, sin OpenAPI).
    Cada key representa una API única.
    
    CARACTERÍSTICAS:
    - Soporta combinación de API Key + Cognito en el mismo endpoint
    - Usa recursos nativos de Terraform (no OpenAPI body)
    - Permite configuración granular por ruta
    
    RUTAS:
    - routes: Mapa de rutas con configuración individual
    - Cada ruta puede tener su propia configuración de auth
    
    AUTENTICACIÓN POR RUTA:
    - authorization: NONE, COGNITO_USER_POOLS, CUSTOM, AWS_IAM
    - api_key_required: true/false (independiente del authorization)
    - authorizer_id: ID del authorizer (si usa COGNITO o CUSTOM)
    
    AUTHORIZERS:
    - authorizers: Mapa de authorizers (Cognito o Lambda)
    
    API KEYS Y USAGE PLANS:
    - api_keys: Mapa de API Keys con configuración de throttling/quota
  EOT

  type = map(object({
    # Generales
    description                  = optional(string, "API Gateway REST API")
    endpoint_type                = optional(string, "REGIONAL")
    stage_name                   = optional(string, "v1")
    disable_execute_api_endpoint = optional(bool, false)
    minimum_compression_size     = optional(number, -1)
    binary_media_types           = optional(list(string), [])
    xray_tracing_enabled         = optional(bool, false)
    access_log_destination_arn   = optional(string, "")
    access_log_format            = optional(string, "")
    vpc_endpoint_ids             = optional(list(string), [])
    additional_tags              = optional(map(string), {})

    # ========== AUTHORIZERS ==========
    authorizers = optional(map(object({
      type                             = string # COGNITO_USER_POOLS, TOKEN, REQUEST
      provider_arns                    = optional(list(string), [])
      authorizer_uri                   = optional(string, "")
      authorizer_credentials           = optional(string, "")
      authorizer_result_ttl_in_seconds = optional(number, 300)
      identity_source                  = optional(string, "method.request.header.Authorization")
      identity_validation_expression   = optional(string, "")
    })), {})

    # ========== RUTAS ==========
    routes = map(object({
      methods          = optional(list(string), ["GET"])
      integration_type = string # LAMBDA, VPC_LINK, MOCK, HTTP

      # Autenticación por ruta (CLAVE: permite API Key + Cognito)
      authorization    = optional(string, "NONE") # NONE, COGNITO_USER_POOLS, CUSTOM, AWS_IAM
      authorizer_key   = optional(string, "")     # Key del authorizer en authorizers map
      api_key_required = optional(bool, false)

      # Para LAMBDA - ARN de la función Lambda
      # NOTA: Los permisos Lambda se gestionan con el módulo separado
      # cloudops-ref-repo-aws-lambda-permission-terraform
      lambda_arn = optional(string, "") # ARN de la función Lambda

      # Para VPC_LINK (VPC link V2 hacia un ALB o NLB privado)
      # - integration_target: ARN del ALB o NLB al que va la petición (obligatorio).
      # - backend_url: URL del backend; define el header Host y el path que recibe el balanceador
      #   (ej. "http://api.interno.ejemplo.com/items"). Con {proxy+} se le agrega /{proxy}.
      # - vpc_link_id: VPC link V2 existente. Vacío = el de la API (vpc_link_v2.create = true).
      integration_target = optional(string, "")
      backend_url        = optional(string, "")
      vpc_link_id        = optional(string, "")

      # Para MOCK
      mock_status_code = optional(number, 200)
      mock_response    = optional(string, "{\"status\":\"ok\"}")

      # Para HTTP
      http_url    = optional(string, "")
      http_method = optional(string, "ANY")

      # Request parameters (path variables)
      request_parameters = optional(map(bool), {})

      # Parámetros de la petición de integración (mapeo hacia el backend). Clave y valor como en API Gateway:
      #   "integration.request.header.X-User-Id" = "context.authorizer.userId"
      #   "integration.request.header.X-Fixed"   = "'valor-fijo'"
      # Valores admitidos: context.*, stageVariables.*, method.request.* o literal entre comillas simples.
      # Se combinan con el mapeo automático de {proxy+}. Al mapear un header, el valor del cliente se sobrescribe.
      integration_request_parameters = optional(map(string), {})

      # CORS por ruta
      cors_enabled = optional(bool, false)
    }))

    # ========== GATEWAY RESPONSES ==========
    # Personaliza las respuestas de error propias de API Gateway (401, 403, 404, 429, 500, 504...).
    # La clave es el response_type (ej. UNAUTHORIZED, ACCESS_DENIED, MISSING_AUTHENTICATION_TOKEN,
    # THROTTLED, REQUEST_TOO_LARGE, INTEGRATION_TIMEOUT, DEFAULT_5XX).
    gateway_responses = optional(map(object({
      status_code         = optional(string, null)
      response_templates  = optional(map(string), {})
      response_parameters = optional(map(string), {})
    })), {})

    # ========== API KEYS Y USAGE PLANS ==========
    api_keys = optional(map(object({
      description  = optional(string, "API Key managed by Terraform")
      enabled      = optional(bool, true)
      rate_limit   = optional(number, 100)
      burst_limit  = optional(number, 50)
      quota_limit  = optional(number, 10000)
      quota_period = optional(string, "MONTH") # DAY, WEEK, MONTH
    })), {})

    # ========== VPC LINK V2 (crear nuevo) ==========
    # Conecta API Gateway con un ALB o NLB privado de la VPC. Un VPC link V2 puede llegar a varios
    # balanceadores de la misma VPC. Con create = false, cada ruta VPC_LINK indica vpc_link_id.
    vpc_link_v2 = optional(object({
      create     = optional(bool, false)
      name       = optional(string, "")
      subnet_ids = optional(list(string), []) # subredes privadas donde API Gateway crea sus interfaces de red
      # Security groups del VPC link. Vacío + create_security_group = true: el módulo crea uno.
      security_group_ids    = optional(list(string), [])
      create_security_group = optional(bool, true)
      vpc_id                = optional(string, "")       # obligatorio si el módulo crea el security group
      egress_cidr_blocks    = optional(list(string), []) # hacia dónde sale el VPC link (los balanceadores)
      egress_ports          = optional(list(number), [80, 443])
    }), { create = false })

    # ========== CORS GLOBAL ==========
    cors = optional(object({
      enabled         = optional(bool, false)
      allowed_origins = optional(list(string), ["*"])
      allowed_methods = optional(list(string), ["GET", "POST", "PUT", "DELETE", "OPTIONS", "PATCH"])
      allowed_headers = optional(list(string), ["Content-Type", "Authorization", "X-Amz-Date", "X-Api-Key", "X-Amz-Security-Token"])
      max_age         = optional(number, 86400)
    }), { enabled = false })

    # ========== CUSTOM DOMAIN ==========
    custom_domain_name = optional(string, "")
    certificate_arn    = optional(string, "")
    base_path          = optional(string, "")
    # true (por defecto): el módulo crea el nombre de dominio con su certificado y el mapeo.
    # false: el dominio ya existe (lo registró otro repo) y el módulo crea solo el mapeo de esta API;
    # no necesita certificate_arn. Permite que varias APIs compartan un mismo nombre con distinto base_path.
    create_custom_domain = optional(bool, true)

    # ========== CLOUDWATCH LOGS ==========
    logs = optional(object({
      enabled           = optional(bool, true)
      retention_in_days = optional(number, 14)
      kms_key_id        = optional(string, null) # Si null, usa cifrado por defecto (aws/logs)
    }), { enabled = true, retention_in_days = 14, kms_key_id = null })

    # ========== WAF INTEGRATION ==========
    waf_web_acl_arn = optional(string, "") # ARN de Web ACL existente (si vacío, no asocia WAF)

    # ========== RESOURCE POLICY ==========
    resource_policy = optional(object({
      enabled         = optional(bool, false)
      policy_document = optional(string, "") # JSON policy personalizado (si vacío y enabled=true, usa policy permisivo por defecto)
    }), { enabled = false, policy_document = "" })
  }))

  default = {}

  # Validaciones (PC-IAC-002)
  validation {
    condition = alltrue([
      for key, config in var.api_config :
      contains(["REGIONAL", "EDGE", "PRIVATE"], config.endpoint_type)
    ])
    error_message = "endpoint_type debe ser REGIONAL, EDGE o PRIVATE."
  }

  validation {
    condition = alltrue([
      for key, config in var.api_config :
      config.endpoint_type != "PRIVATE" || length(config.vpc_endpoint_ids) > 0
    ])
    error_message = "vpc_endpoint_ids es requerido cuando endpoint_type es PRIVATE."
  }

  validation {
    condition = alltrue([
      for key, config in var.api_config :
      alltrue([
        for route_path, route in config.routes :
        contains(["NONE", "COGNITO_USER_POOLS", "CUSTOM", "AWS_IAM"], route.authorization)
      ])
    ])
    error_message = "authorization debe ser NONE, COGNITO_USER_POOLS, CUSTOM o AWS_IAM."
  }

  validation {
    condition = alltrue([
      for key, config in var.api_config :
      alltrue([
        for route_path, route in config.routes :
        contains(["LAMBDA", "VPC_LINK", "MOCK", "HTTP"], route.integration_type)
      ])
    ])
    error_message = "integration_type debe ser LAMBDA, VPC_LINK, MOCK o HTTP."
  }

  validation {
    condition = alltrue(flatten([
      for key, config in var.api_config : [
        for route_path, route in config.routes : [
          for k in keys(route.integration_request_parameters) :
          can(regex("^integration\\.request\\.(header|querystring|path)\\.[^.\\s]+$", k))
        ]
      ]
    ]))
    error_message = "Las claves de integration_request_parameters deben ser integration.request.header.<n>, integration.request.querystring.<n> o integration.request.path.<n>."
  }

  validation {
    condition = alltrue(flatten([
      for key, config in var.api_config : [
        for response_type, response in config.gateway_responses :
        contains([
          "ACCESS_DENIED", "API_CONFIGURATION_ERROR", "AUTHORIZER_CONFIGURATION_ERROR", "AUTHORIZER_FAILURE",
          "BAD_REQUEST_PARAMETERS", "BAD_REQUEST_BODY", "DEFAULT_4XX", "DEFAULT_5XX", "EXPIRED_TOKEN",
          "INTEGRATION_FAILURE", "INTEGRATION_TIMEOUT", "INVALID_API_KEY", "INVALID_SIGNATURE",
          "MISSING_AUTHENTICATION_TOKEN", "QUOTA_EXCEEDED", "REQUEST_TOO_LARGE", "RESOURCE_NOT_FOUND",
          "THROTTLED", "UNAUTHORIZED", "UNSUPPORTED_MEDIA_TYPE", "WAF_FILTERED"
        ], response_type)
      ]
    ]))
    error_message = "La clave de gateway_responses debe ser un response_type válido de API Gateway (ej. UNAUTHORIZED, ACCESS_DENIED, THROTTLED, DEFAULT_5XX)."
  }

  # ========== VPC LINK V2 ==========
  validation {
    condition = alltrue(flatten([
      for key, config in var.api_config : [
        for route_path, route in config.routes :
        route.integration_type != "VPC_LINK" || can(regex("^arn:aws[a-z-]*:elasticloadbalancing:[a-z0-9-]+:[0-9]{12}:loadbalancer/(app|net)/", route.integration_target))
      ]
    ]))
    error_message = "Una ruta VPC_LINK necesita integration_target con el ARN de un ALB o NLB (arn:aws:elasticloadbalancing:<región>:<cuenta>:loadbalancer/app|net/...)."
  }
  validation {
    condition = alltrue(flatten([
      for key, config in var.api_config : [
        for route_path, route in config.routes :
        route.integration_type != "VPC_LINK" || can(regex("^https?://[^/\\s]+", route.backend_url))
      ]
    ]))
    error_message = "Una ruta VPC_LINK necesita backend_url con http:// o https:// y el host que debe recibir el balanceador (ej. http://api.interno.ejemplo.com/items)."
  }
  validation {
    condition = alltrue(flatten([
      for key, config in var.api_config : [
        for route_path, route in config.routes :
        route.integration_type != "VPC_LINK" || route.vpc_link_id != "" || config.vpc_link_v2.create
      ]
    ]))
    error_message = "Una ruta VPC_LINK necesita un VPC link V2: vpc_link_v2.create = true en la API, o vpc_link_id en la ruta."
  }
  validation {
    condition = alltrue([
      for key, config in var.api_config :
      !config.vpc_link_v2.create || length(config.vpc_link_v2.subnet_ids) > 0
    ])
    error_message = "vpc_link_v2.create = true necesita subnet_ids (subredes privadas de la VPC de los balanceadores)."
  }
  validation {
    condition = alltrue([
      for key, config in var.api_config :
      !config.vpc_link_v2.create || length(config.vpc_link_v2.security_group_ids) > 0 || (
        config.vpc_link_v2.create_security_group &&
        can(regex("^vpc-[0-9a-f]+$", config.vpc_link_v2.vpc_id)) &&
        length(config.vpc_link_v2.egress_cidr_blocks) > 0 &&
        alltrue([for c in config.vpc_link_v2.egress_cidr_blocks : can(cidrnetmask(c))])
      )
    ])
    error_message = "vpc_link_v2.create = true necesita security_group_ids existentes, o create_security_group = true con vpc_id (vpc-...) y egress_cidr_blocks válidos (los CIDR de los balanceadores)."
  }
}
