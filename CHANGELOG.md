# Changelog

Todos los cambios notables en este módulo serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Este bloque apila dos cambios sobre `main`: `api_gateway_account` (1.1.0, ver más abajo) y `method_settings` (1.2.0, apilado sobre el anterior).

### 1.2.0 propuesto

#### Added
- **`api_config[*].method_settings`** (`map(object)`, default `{}`): crea un `aws_api_gateway_method_settings`
  por entrada sobre el stage de la API (logs de ejecución, métricas, data trace y throttling).
  `method_path` vale `*/*` por defecto. Dentro de una API, dos entradas con el mismo `method_path` se rechazan al
  validar. La caché por método no está soportada (el stage del módulo no crea un cache cluster).
- Pruebas con `terraform test` y `mock_provider` (`tests/method_settings.tftest.hcl`).

#### Compatibilidad
- Retrocompatible: sin `method_settings` el módulo genera los mismos recursos, nombres físicos, claves y atributos
  que `v1.0.0`. No cambian `required_version` ni las versiones mínimas de los providers (los atributos de `settings`
  existen en el provider desde 4.31.0, y el módulo exige >= 5.0.0; verificado leyendo su código).

### 1.1.0 propuesto

Versión propuesta: 1.1.0 (minor, funcionalidad nueva opcional).

### Added
- **`api_gateway_account`** (`object`, default `{}`) con `create` (`bool`, default `true`), `create_role`
  (`bool`, default `true`) y `cloudwatch_role_arn` (`string`, default `null`): permite no gestionar el recurso
  `aws_api_gateway_account` (singleton por cuenta y región) o usar un rol de CloudWatch existente en lugar de
  crear uno. La creación del rol depende de `create_role` (conocido en el plan), no del valor del ARN, por lo que
  el ARN puede venir de un recurso creado en el mismo apply. Se rechazan combinaciones inconsistentes y los ARN
  que no sean de un rol IAM.
- Pruebas con `terraform test` y `mock_provider` en `tests/` (retrocompatibilidad y funcionalidad nueva).

### Compatibilidad
- Retrocompatible: con el valor por defecto el módulo genera los mismos recursos (`aws_iam_role.api_gateway_cloudwatch[0]`,
  `aws_iam_role_policy.api_gateway_cloudwatch[0]`, `aws_api_gateway_account.this[0]`), nombres físicos y atributos que `v1.0.0`.
  No cambian `required_version` ni las versiones mínimas de los providers.
- Pasar un stack existente a `create = false` destruye el ajuste de cuenta y el rol del módulo; con el provider
  aws >= 6.0 eso deja la cuenta y región sin rol de CloudWatch para todas las APIs. Ver el procedimiento seguro en el README.

## [1.0.0] - 2025-05-19

### Added
- Versión inicial del módulo API Gateway con Terraform nativo (sin OpenAPI)
- Soporte para combinar `api_key_required = true` con `authorization = COGNITO_USER_POOLS` en el mismo endpoint
- Recursos nativos de Terraform: `aws_api_gateway_resource`, `aws_api_gateway_method`, `aws_api_gateway_integration`
- Authorizers configurables por API (Cognito y Lambda)
- API Keys y Usage Plans con throttling y quotas
- CORS configurable global y por ruta
- Integraciones soportadas: LAMBDA, VPC_LINK, MOCK, HTTP
- Custom Domain con certificados ACM
- VPC Link (crear nuevo o usar existente)
- Cumplimiento completo de reglas PC-IAC (001-026)

### Características principales
- **Autenticación mixta por ruta**: Cada ruta puede tener configuración independiente de `authorization` y `api_key_required`
- **for_each obligatorio**: Uso de `map(object)` para todas las colecciones (PC-IAC-010)
- **Nomenclatura estándar**: `{client}-{project}-{environment}-{type}-{key}` (PC-IAC-003)
- **Provider alias**: Todos los recursos usan `aws.project` (PC-IAC-005)
