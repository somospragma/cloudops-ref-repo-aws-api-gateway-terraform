# cloudops-ref-repo-aws-api-gateway-terraform

Módulo de Terraform para crear API Gateway REST APIs usando recursos nativos de Terraform (sin OpenAPI).

## Características Principales

- ✅ **Terraform Nativo**: Usa recursos individuales (`aws_api_gateway_method`, `aws_api_gateway_integration`) en lugar de OpenAPI body
- ✅ **API Key + Cognito**: Soporta combinación de `api_key_required = true` con `authorization = COGNITO_USER_POOLS` en el mismo endpoint
- ✅ **Integraciones**: LAMBDA, VPC_LINK, MOCK, HTTP
- ✅ **Autenticación**: NONE, COGNITO_USER_POOLS, CUSTOM (Lambda Authorizer), AWS_IAM
- ✅ **API Keys y Usage Plans**: Configuración completa de throttling y quotas
- ✅ **CORS**: Configurable global y por ruta
- ✅ **Custom Domain**: Con certificados ACM
- ✅ **VPC Link**: Crear nuevo o usar existente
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

#### Ajuste de cuenta compartido (opcional)

`aws_api_gateway_account` es un ajuste **único por cuenta y región**: si dos stacks de Terraform lo gestionan, se pisan entre sí. La variable `api_gateway_account` permite no gestionarlo o usar un rol existente:

```hcl
# Usar un rol de CloudWatch existente (el módulo no crea rol ni política)
api_gateway_account = {
  create_role         = false
  cloudwatch_role_arn = "arn:aws:iam::123456789012:role/shared-apigw-cloudwatch"
}

# No gestionar el ajuste de cuenta (ya está configurado por otro stack)
api_gateway_account = {
  create = false
}
```

> **ADVERTENCIA: dejar de gestionar el ajuste en un stack que ya lo tiene.** Con el provider `aws >= 6.0`, destruir `aws_api_gateway_account` hace un `UpdateAccount` que pone `cloudwatchRoleArn` en `null`: la cuenta y región quedan **sin rol de CloudWatch para TODAS las APIs** (incluidas las de otros stacks). Con `aws 5.x` solo se quita del estado (`DeleteWithoutTimeout: NoopContext` en v5.0.0), salvo `reset_on_delete = true` en v5.100.0. Verificado leyendo `account.go` del provider (v5.0.0, v5.100.0, v6.0.0 y v6.75.0), no contra AWS. Además, pasar un stack existente a `create = false` destruye también el rol IAM y la política que creó el módulo, y el ajuste de cuenta podría estar apuntando a ese rol.
>
> Procedimiento seguro: antes de aplicar el cambio, sacá el recurso del estado **sin destruirlo**, en el root que llama al módulo.
>
> ```hcl
> # Terraform >= 1.7
> removed {
>   from = module.api_gateway.aws_api_gateway_account.this[0]
>   lifecycle {
>     destroy = false
>   }
> }
> ```
>
> Con Terraform < 1.7: `terraform state rm 'module.api_gateway.aws_api_gateway_account.this[0]'`. Verificá antes a qué rol apunta el ajuste (`aws apigateway get-account`) y cuál de los stacks lo gestionará de ahí en adelante.

- Con el valor por defecto (`{}`) el comportamiento no cambia: el módulo crea el rol, su política y el ajuste de cuenta cuando alguna API tiene `logs.enabled = true`.
- Con `create_role = false` y `cloudwatch_role_arn` el módulo no crea el rol IAM ni su política, y el ajuste de cuenta usa ese ARN. **Ese stack pasa a ser el dueño del singleton** (se configura aunque ninguna API tenga logs habilitados). Un booleano, y no el ARN, decide la creación del rol: así el ARN puede venir de un recurso creado en el mismo apply.
- Con `create = false` el módulo no crea ni el ajuste de cuenta ni el rol. Si hay APIs con logs, el rol de CloudWatch debe estar configurado en la cuenta y región, o la creación del stage falla.
- Se rechazan: `create_role = false` sin ARN, `create_role = true` con ARN, `create = false` con `create_role = false`, y un ARN que no sea de un rol IAM.

### Method Settings (opcional)

```hcl
api_config = {
  hub = {
    stage_name = "v1"

    method_settings = {
      all = {
        # method_path por defecto: "*/*" (todos los métodos)
        metrics_enabled        = true
        logging_level          = "ERROR"
        data_trace_enabled     = false
        throttling_rate_limit  = 100
        throttling_burst_limit = 50
      }
      create_order = {
        method_path            = "orders/POST" # {recurso}/{MÉTODO}; con rutas anidadas, trimprefix(<path>, "/") como en la documentación del provider
        metrics_enabled        = true
        logging_level          = "ERROR"
        throttling_rate_limit  = 5
        throttling_burst_limit = 10
      }
    }

    routes = { ... }
  }
}
```

- Sin `method_settings` (por defecto `{}`) no se crea ningún recurso y el plan no cambia.
- Cada entrada crea un `aws_api_gateway_method_settings` sobre el stage de esa API; la clave del `for_each` es `{api}:{ajuste}`.
- Un ajuste para un método concreto podría no heredar los valores de `"*/*"` para ese método (no lo verificamos contra AWS): repetí en él los atributos que quieras conservar.
- Dentro de una API, dos entradas no pueden tener el mismo `method_path` (se pisarían entre sí); el módulo lo rechaza al validar.
- Los atributos `null` no se envían, salvo el throttling: si no se define, el provider envía `-1` (sin límite a nivel de método) en `throttling_rate_limit` y `throttling_burst_limit` (`Default: -1` en `method_settings.go`, leído en v5.0.0 y v6.75.0).
- La caché por método no está soportada: el stage del módulo no configura un cache cluster, y sin él API Gateway no activa la caché.
- `logging_level` distinto de `OFF` requiere el rol de CloudWatch a nivel de cuenta y región (`aws_api_gateway_account`). Con `logs.enabled = true` (por defecto) el módulo crea el log group de ejecución con retención; con `logs.enabled = false`, API Gateway crea por su cuenta `API-Gateway-Execution-Logs_{id}/{stage}` sin retención y fuera de Terraform. `data_trace_enabled = true` guarda en CloudWatch las peticiones y respuestas completas.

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

### VPC Link

```hcl
api_config = {
  backend = {
    stage_name = "v1"
    
    routes = {
      "/api/{proxy+}" = {
        methods          = ["ANY"]
        integration_type = "VPC_LINK"
        backend_url      = "http://internal-nlb-xxx.elb.amazonaws.com/api/{proxy}"
        vpc_link_id      = "abc123"
        api_key_required = true
        request_parameters = {
          "method.request.path.proxy" = true
        }
      }
    }
  }
}
```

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

### api_gateway_account (opcional)

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `create` | Gestionar `aws_api_gateway_account` y su rol IAM | bool | true |
| `create_role` | Crear el rol IAM y su política. `false`: usar `cloudwatch_role_arn` | bool | true |
| `cloudwatch_role_arn` | ARN del rol existente. Obligatorio con `create_role = false`; no se admite con `create_role = true` | string | null |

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
| `method_settings` | Ajustes de métodos del stage (ver más abajo) | map | {} |

### method_settings (por ajuste, dentro de api_config)

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `method_path` | `"*/*"` o `"{recurso}/{MÉTODO}"` | string | "*/*" |
| `metrics_enabled` | Métricas detalladas | bool | null (no se envía) |
| `logging_level` | OFF, ERROR o INFO | string | null (no se envía) |
| `data_trace_enabled` | Guarda peticiones y respuestas completas | bool | null (no se envía) |
| `throttling_rate_limit` / `throttling_burst_limit` | Throttling del método | number | null (el provider envía -1, sin límite) |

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

### routes (por ruta)

| Atributo | Descripción | Tipo | Default |
|----------|-------------|------|---------|
| `methods` | Métodos HTTP | list(string) | ["GET"] |
| `integration_type` | LAMBDA, VPC_LINK, MOCK, HTTP | string | (requerido) |
| `authorization` | NONE, COGNITO_USER_POOLS, CUSTOM, AWS_IAM | string | "NONE" |
| `authorizer_key` | Key del authorizer en el mapa | string | "" |
| `api_key_required` | Requiere API Key | bool | false |
| `lambda_arn` | ARN de Lambda (si LAMBDA) | string | "" |
| `backend_url` | URL backend (si VPC_LINK/HTTP) | string | "" |
| `vpc_link_id` | ID de VPC Link | string | "" |
| `cors_enabled` | Habilitar CORS para esta ruta | bool | false |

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
