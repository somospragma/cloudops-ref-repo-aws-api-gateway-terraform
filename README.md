# cloudops-ref-repo-aws-api-gateway-terraform

Módulo de Terraform para crear API Gateway REST APIs usando recursos nativos de Terraform (sin OpenAPI).

> **v2.0.0** incluye el proxy passthrough y el redespliegue por atributos, y cambia VPC link V1 por VPC link V2.
> Requiere **AWS provider >= 6.25.0**: el argumento `integration_target`, que lleva el ARN del ALB o NLB, existe
> desde esa versión. Quien necesite VPC link V1 (solo NLB) debe quedarse en `?ref=v1.0.0`.

## Características Principales

- ✅ **Terraform Nativo**: Usa recursos individuales (`aws_api_gateway_method`, `aws_api_gateway_integration`) en lugar de OpenAPI body
- ✅ **API Key + Cognito**: Soporta combinación de `api_key_required = true` con `authorization = COGNITO_USER_POOLS` en el mismo endpoint
- ✅ **Integraciones**: LAMBDA, VPC_LINK (V2), MOCK, HTTP
- ✅ **Autenticación**: NONE, COGNITO_USER_POOLS, CUSTOM (Lambda Authorizer), AWS_IAM
- ✅ **API Keys y Usage Plans**: Configuración completa de throttling y quotas
- ✅ **CORS**: Configurable global y por ruta
- ✅ **Custom Domain**: Con certificados ACM
- ✅ **VPC Link V2**: integración privada directa con un ALB o NLB de la VPC (crear uno por API o usar uno existente). Sin VPC link V1
- ✅ **Proxy passthrough**: las rutas `{proxy+}` de VPC_LINK y HTTP reenvían el sub-path al backend
- ✅ **CloudWatch Access Logs**: Con retención configurable y KMS opcional
- ✅ **WAF Integration**: Asociación con Web ACL existente
- ✅ **Resource Policy**: Políticas de acceso configurables
- ✅ **5 Niveles de Profundidad**: Soporta paths hasta `/a/b/c/d/e`
- ✅ **Cumple PC-IAC**: Reglas 001-020 de Pragma CloudOps

## Uso Básico

### API con Lambda + API Key

```hcl
module "api" {
  source = "git::https://github.com/somospragma/cloudops-ref-repo-aws-api-gateway-terraform.git?ref=v2.0.0"

  providers = {
    aws.project = aws.principal
  }

  client      = "pragma"
  project     = "sopp"
  environment = "dev"
  region      = "us-east-1"

  api_config = {
    hub = {
      stage_name = "v1"
      
      routes = {
        "/health" = {
          methods          = ["GET"]
          integration_type = "LAMBDA"
          lambda_arn       = "arn:aws:lambda:us-east-1:123456789012:function:health-check"
          api_key_required = true
          authorization    = "NONE"
        }
      }

      api_keys = {
        main = {
          rate_limit  = 100
          burst_limit = 50
        }
      }
    }
  }
}
```

### API Key + Cognito (Caso Principal)

```hcl
api_config = {
  hub = {
    stage_name = "v1"
    
    # Definir authorizers
    authorizers = {
      cognito = {
        type          = "COGNITO_USER_POOLS"
        provider_arns = ["arn:aws:cognito-idp:us-east-1:123456789012:userpool/us-east-1_ABC123"]
      }
    }
    
    routes = {
      # Solo API Key (sin Cognito)
      "/auth/login" = {
        methods          = ["GET"]
        integration_type = "LAMBDA"
        lambda_arn       = "arn:aws:lambda:...:function:auth"
        api_key_required = true
        authorization    = "NONE"
      }
      
      # API Key + Cognito (CLAVE: ambos funcionan juntos)
      "/accounts" = {
        methods          = ["GET"]
        integration_type = "LAMBDA"
        lambda_arn       = "arn:aws:lambda:...:function:accounts"
        api_key_required = true           # Requiere x-api-key header
        authorization    = "COGNITO_USER_POOLS"  # Requiere Authorization header
        authorizer_key   = "cognito"      # Referencia al authorizer
      }
      
      "/sync" = {
        methods          = ["POST"]
        integration_type = "LAMBDA"
        lambda_arn       = "arn:aws:lambda:...:function:sync"
        api_key_required = true
        authorization    = "COGNITO_USER_POOLS"
        authorizer_key   = "cognito"
      }
    }

    api_keys = {
      hub = {
        rate_limit   = 100
        burst_limit  = 50
        quota_limit  = 10000
        quota_period = "MONTH"
      }
    }
  }
}
```

### CloudWatch Access Logs

```hcl
api_config = {
  hub = {
    stage_name = "v1"
    
    # Logs habilitados por defecto
    logs = {
      enabled           = true
      retention_in_days = 30      # Retención de logs
      kms_key_id        = null    # null = usa cifrado por defecto (aws/logs)
      # kms_key_id      = "arn:aws:kms:us-east-1:123456789012:key/xxx"  # KMS personalizado
    }
    
    routes = {
      "/health" = {
        methods          = ["GET"]
        integration_type = "LAMBDA"
        lambda_arn       = "arn:aws:lambda:...:function:health"
      }
    }
  }
}
```

> **Nota**: El módulo crea automáticamente el IAM Role necesario para que API Gateway pueda escribir en CloudWatch Logs (`aws_api_gateway_account`).

### WAF Integration

```hcl
api_config = {
  hub = {
    stage_name = "v1"
    
    # Asociar Web ACL existente (creada con módulo WAF separado)
    waf_web_acl_arn = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/my-web-acl/xxx"
    
    routes = {
      "/api" = {
        methods          = ["GET", "POST"]
        integration_type = "LAMBDA"
        lambda_arn       = "arn:aws:lambda:...:function:api"
      }
    }
  }
}
```

### Resource Policy

```hcl
api_config = {
  hub = {
    stage_name = "v1"
    
    # Habilitar Resource Policy
    resource_policy = {
      enabled = true
      # Si policy_document está vacío, usa policy permisivo por defecto
      policy_document = ""
    }
    
    # O con policy personalizado (restringir por IP)
    resource_policy = {
      enabled = true
      policy_document = jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Effect    = "Allow"
            Principal = "*"
            Action    = "execute-api:Invoke"
            Resource  = "execute-api:/*"
            Condition = {
              IpAddress = {
                "aws:SourceIp" = ["10.0.0.0/8", "192.168.1.0/24"]
              }
            }
          }
        ]
      })
    }
    
    routes = { ... }
  }
}
```

### VPC Link V2 hacia un ALB privado

Una REST API llega a un ALB (o NLB) interno sin exponerlo a internet ni poner un NLB en medio. El módulo crea el
VPC link V2 de la API y un security group de solo salida hacia los balanceadores; el security group del ALB debe
admitir entrada desde ese security group (output `vpc_link_v2_security_group_ids`).

```hcl
api_config = {
  main = {
    stage_name = "v1"

    vpc_link_v2 = {
      create             = true
      subnet_ids         = ["subnet-aaa", "subnet-bbb"] # subredes privadas de la VPC del ALB
      vpc_id             = "vpc-xxx"
      egress_cidr_blocks = ["10.30.0.0/24", "10.30.1.0/24"] # CIDR de las subredes del ALB
      egress_ports       = [80]
      # o security_group_ids = ["sg-existente"] para no crear uno
    }

    routes = {
      "/api/{proxy+}" = {
        methods            = ["ANY"]
        integration_type   = "VPC_LINK"
        integration_target = "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/app/mi-alb/abc"
        backend_url        = "http://api.interno.ejemplo.com/api" # header Host y path que recibe el ALB
        http_method        = "ANY"
        authorization      = "AWS_IAM"
        api_key_required   = true
        # vpc_link_id = "vl-existente" para usar un VPC link V2 compartido
      }
    }
  }
}
```

- `backend_url` no es a dónde se conecta API Gateway (eso es `integration_target`): define el header `Host` y el
  path que recibe el balanceador. Con `{proxy+}` el módulo le agrega `/{proxy}`.
- Con `https://`, el certificado del listener del ALB debe ser válido para el host de `backend_url`.

### Mock con CORS

```hcl
api_config = {
  mock = {
    stage_name = "v1"
    
    cors = {
      enabled         = true
      allowed_origins = ["https://example.com"]
      allowed_methods = ["GET", "POST", "OPTIONS"]
      allowed_headers = ["Content-Type", "Authorization", "X-Api-Key"]
      max_age         = 86400
    }
    
    routes = {
      "/health" = {
        methods          = ["GET"]
        integration_type = "MOCK"
        mock_status_code = 200
        mock_response    = "{\"status\":\"healthy\"}"
        cors_enabled     = true
      }
    }
  }
}
```

### Lambda Authorizer

```hcl
api_config = {
  secure = {
    stage_name = "v1"
    
    authorizers = {
      custom = {
        type           = "TOKEN"
        authorizer_uri = "arn:aws:apigateway:us-east-1:lambda:path/2015-03-31/functions/arn:aws:lambda:us-east-1:123456789012:function:authorizer/invocations"
        authorizer_result_ttl_in_seconds = 300
      }
    }
    
    routes = {
      "/protected" = {
        methods          = ["GET"]
        integration_type = "LAMBDA"
        lambda_arn       = "arn:aws:lambda:...:function:protected"
        authorization    = "CUSTOM"
        authorizer_key   = "custom"
      }
    }
  }
}
```

### Paths con Múltiples Niveles (hasta 5)

```hcl
api_config = {
  hub = {
    stage_name = "v1"
    
    routes = {
      # Nivel 0
      "/users" = { ... }
      
      # Nivel 1
      "/users/{userId}" = { ... }
      
      # Nivel 2
      "/users/{userId}/orders" = { ... }
      
      # Nivel 3
      "/users/{userId}/orders/{orderId}" = { ... }
      
      # Nivel 4
      "/users/{userId}/orders/{orderId}/items" = { ... }
    }
  }
}
```

## Variables

### Gobernanza (Obligatorias)

| Variable | Descripción | Tipo |
|----------|-------------|------|
| `client` | Nombre del cliente (máx 10 chars) | string |
| `project` | Nombre del proyecto (máx 15 chars) | string |
| `environment` | Ambiente: dev, qa, stg, pdn, prod | string |
| `region` | Región AWS | string |

### api_config

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `description` | Descripción de la API | string | "API Gateway REST API" |
| `endpoint_type` | REGIONAL, EDGE, PRIVATE | string | "REGIONAL" |
| `stage_name` | Nombre del stage | string | "v1" |
| `xray_tracing_enabled` | Habilitar X-Ray | bool | false |
| `authorizers` | Mapa de authorizers (Cognito/Lambda) | map | {} |
| `routes` | Mapa de rutas con configuración | map | (requerido) |
| `api_keys` | Mapa de API Keys | map | {} |
| `cors` | Configuración CORS global | object | { enabled = false } |
| `custom_domain_name` | Dominio personalizado | string | "" |
| `certificate_arn` | ARN del certificado ACM | string | "" |
| `logs` | Configuración de CloudWatch Logs | object | { enabled = true, retention_in_days = 14 } |
| `waf_web_acl_arn` | ARN de Web ACL WAF existente | string | "" |
| `resource_policy` | Configuración de Resource Policy | object | { enabled = false } |

### logs

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `enabled` | Habilitar Access Logs | bool | true |
| `retention_in_days` | Días de retención | number | 14 |
| `kms_key_id` | ARN de KMS (null = aws/logs) | string | null |

### resource_policy

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `enabled` | Habilitar Resource Policy | bool | false |
| `policy_document` | JSON policy (vacío = permisivo) | string | "" |

### vpc_link_v2

| Campo | Descripción | Default |
|---|---|---|
| `create` | Crea un VPC link V2 para la API | `false` |
| `name` | Nombre; vacío = `{client}-{project}-{environment}-vpclink-<api>` | `""` |
| `subnet_ids` | Subredes privadas del VPC link (obligatorio con `create`) | `[]` |
| `security_group_ids` | Security groups existentes; vacío + `create_security_group` = el módulo crea uno | `[]` |
| `create_security_group` | Crea el security group de salida | `true` |
| `vpc_id`, `egress_cidr_blocks`, `egress_ports` | VPC, CIDR y puertos de salida del security group creado | `""`, `[]`, `[80, 443]` |

### routes (por ruta)

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `methods` | Métodos HTTP | list(string) | ["GET"] |
| `integration_type` | LAMBDA, VPC_LINK, MOCK, HTTP | string | (requerido) |
| `authorization` | NONE, COGNITO_USER_POOLS, CUSTOM, AWS_IAM | string | "NONE" |
| `authorizer_key` | Key del authorizer en el mapa | string | "" |
| `api_key_required` | Requiere API Key | bool | false |
| `lambda_arn` | ARN de Lambda (si LAMBDA) | string | "" |
| `backend_url` | URL del backend (VPC_LINK/HTTP). En VPC_LINK define el header Host y el path | string | "" |
| `integration_target` | ARN del ALB o NLB (obligatorio en VPC_LINK) | string | "" |
| `vpc_link_id` | VPC link V2 existente; vacío = el que crea la API | string | "" |
| `cors_enabled` | Habilitar CORS para esta ruta | bool | false |
| `integration_request_parameters` | Mapeo hacia el backend, ej. `"integration.request.header.X-User-Id" = "context.authorizer.userId"`. Se combina con el mapeo de `{proxy+}` | map(string) | {} |

### Mapeo de headers hacia el backend

```hcl
routes = {
  "/api/{proxy+}" = {
    methods            = ["ANY"]
    integration_type   = "VPC_LINK"
    integration_target = var.alb_arn
    backend_url        = "http://${var.alb_dns}:8081/api"
    authorization      = "CUSTOM"
    authorizer_key     = "lambda"
    integration_request_parameters = {
      "integration.request.header.X-User-Id" = "context.authorizer.userId"
      "integration.request.header.X-Source"  = "'api-gateway'" # literal entre comillas simples
    }
  }
}
```

Al mapear un header, API Gateway sobrescribe el que envíe el cliente, así el backend puede confiar en el valor. El valor de `context.authorizer.*` solo existe si la Lambda authorizer lo devuelve en el `context` de su respuesta.

### gateway_responses (por API)

La clave es el `response_type` de API Gateway (`UNAUTHORIZED`, `ACCESS_DENIED`, `THROTTLED`, `DEFAULT_5XX`, ...).

```hcl
gateway_responses = {
  UNAUTHORIZED = {
    status_code        = "401"
    response_templates = { "application/problem+json" = "{\"type\":\"GW-401-UNAUTHORIZED\",\"status\":401}" }
  }
}
```

Los cambios en `gateway_responses` disparan un nuevo deployment.

### Dominio propio compartido por varias APIs

El nombre de dominio de API Gateway se registra **una sola vez** por región y cuenta. Con `custom_domain_name` y `certificate_arn` el módulo lo crea junto con el mapeo, pensado para una API con su propio dominio. Si varias APIs usan el mismo nombre, el dominio lo crea otro repo y cada API pone `create_custom_domain = false`:

```hcl
custom_domain_name   = "si-dev.pragma.com.co"
create_custom_domain = false   # el dominio ya existe; solo se crea el mapeo
base_path            = "customers-fronts"
```

Detrás de un dominio propio, el base path y el stage no forman parte de la ruta que recibe la API: con `base_path = "customers-fronts"` la petición `/customers-fronts/v1/items` llega a la API como `/v1/items`.

## Outputs

| Output | Descripción |
|--------|-------------|
| `rest_api_ids` | IDs de las REST APIs |
| `rest_api_arns` | ARNs de las REST APIs |
| `execution_arns` | Execution ARNs |
| `invoke_urls` | URLs de invocación |
| `api_key_ids` | IDs de las API Keys |
| `api_key_values` | Valores de las API Keys (sensitive) |
| `usage_plan_ids` | IDs de los Usage Plans |
| `authorizer_ids` | IDs de los Authorizers |
| `log_group_arns` | ARNs de los Log Groups |
| `log_group_names` | Nombres de los Log Groups |
| `waf_associations` | Asociaciones WAF |
| `vpc_link_v2_ids`, `vpc_link_v2_arns` | VPC links V2 creados, por API |
| `vpc_link_v2_security_group_ids` | Security groups del VPC link V2: el del ALB debe admitir entrada desde ellos |
| `apis` | Mapa consolidado |

## Permisos Lambda

> **Importante**: Los permisos para que API Gateway invoque Lambda se gestionan con el módulo separado [`cloudops-ref-repo-aws-lambda-permission-terraform`](https://github.com/somospragma/cloudops-ref-repo-aws-lambda-permission-terraform).
>
> Esto evita el error de Terraform: `for_each map includes keys derived from resource attributes that cannot be determined until apply`.

## Diferencia con OpenAPI

| Característica | OpenAPI Body | Terraform Nativo (este módulo) |
|----------------|--------------|-------------------------------|
| API Key + Cognito | ❌ No soportado | ✅ Soportado |
| Flexibilidad por ruta | Limitada | Total |
| Debugging | Difícil | Fácil (recursos individuales) |
| State management | Un solo recurso | Recursos granulares |
| Paths profundos | Limitado | ✅ Hasta 5 niveles |

## Arquitectura

```
┌─────────────────────────────────────────────────────────────────┐
│                        API Gateway                               │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────────┐  │
│  │   WAF       │  │  Resource   │  │    CloudWatch Logs      │  │
│  │  Web ACL    │  │   Policy    │  │  (Access Logs + KMS)    │  │
│  └─────────────┘  └─────────────┘  └─────────────────────────┘  │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────────────┐    │
│  │                    REST API                              │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐      │    │
│  │  │ Authorizers │  │   Routes    │  │  API Keys   │      │    │
│  │  │ (Cognito/   │  │ (5 levels)  │  │ + Usage     │      │    │
│  │  │  Lambda)    │  │             │  │   Plans     │      │    │
│  │  └─────────────┘  └─────────────┘  └─────────────┘      │    │
│  └─────────────────────────────────────────────────────────┘    │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────────┐  │
│  │   Stage     │  │ Deployment  │  │    Custom Domain        │  │
│  │   (v1)      │  │             │  │  + Base Path Mapping    │  │
│  └─────────────┘  └─────────────┘  └─────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
              ┌───────────────────────────────┐
              │         Integrations          │
              │  ┌───────┐ ┌───────┐ ┌─────┐  │
              │  │Lambda │ │VPC    │ │Mock │  │
              │  │       │ │Link   │ │     │  │
              │  └───────┘ └───────┘ └─────┘  │
              └───────────────────────────────┘
```

## Cumplimiento PC-IAC

- ✅ PC-IAC-001: Estructura de archivos
- ✅ PC-IAC-002: Variables con validaciones
- ✅ PC-IAC-003: Nomenclatura `{client}-{project}-{environment}-{type}-{key}`
- ✅ PC-IAC-004: Tags con merge
- ✅ PC-IAC-005: Provider alias `aws.project`
- ✅ PC-IAC-006: Versions en versions.tf
- ✅ PC-IAC-007: Outputs granulares con description
- ✅ PC-IAC-010: for_each obligatorio (no count)
- ✅ PC-IAC-012: Lógica centralizada en locals.tf
- ✅ PC-IAC-014: Dynamic blocks donde aplica

## Licencia

Copyright © Pragma S.A. Todos los derechos reservados.
