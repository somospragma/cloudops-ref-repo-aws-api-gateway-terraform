# Changelog

Todos los cambios notables en este módulo serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### BREAKING CHANGES
- `required_providers.aws` sube de `>= 5.0.0` a `>= 6.53.0` (requerido por `security_policy` / `endpoint_access_mode`). Para actualizar: subir el provider AWS a `>= 6.53.0` en el root module y ejecutar `terraform init -upgrade`.
- `required_version` de Terraform sube de `>= 1.0.0` a `>= 1.5.0` (uso de `optional()` con default y `startswith`).
- Versión propuesta para el release: **v2.0.0** (el tag no se crea en este PR).

### Added
- `authorization_scopes` por ruta (aplicado a `aws_api_gateway_method`; solo efectivo con `COGNITO_USER_POOLS`).
- `security_policy` y `endpoint_access_mode` por API (REST API).
- `method_settings` por API: `aws_api_gateway_method_settings` por `method_path` (incluye `*/*`).
- `manage_account_cloudwatch_role` (variable a nivel de módulo, default `true`): con `false` no se crean el rol de CloudWatch ni `aws_api_gateway_account`; la cuenta ya debe tener el rol configurado si se usan access logs o `logging_level` != OFF. El cálculo de `first_api_with_logs` no cambia respecto a v1.0.0 (no se renombra el rol).
- `name_override` para fijar el nombre exacto del REST API (adopción de APIs existentes sin recrear).

### Changed
- El trigger de redeploy ahora incluye atributos de métodos, integraciones (incl. CORS) y authorizers, no solo sus IDs. Primera aplicación tras actualizar: un redeploy único del stage.
- Nuevas validaciones: `security_policy` con EDGE debe terminar en `_EDGE`, formato de las keys de `method_settings` y `name_override` no vacío.
- Las keys de `method_settings` se normalizan con `trimprefix(method_path, "/")`.

### Notes
- `endpoint_type` ya era configurable (`REGIONAL`, `EDGE`, `PRIVATE`); sin cambios.
- Los inputs nuevos son opcionales con el comportamiento previo como default, pero los mínimos de provider y Terraform son un cambio incompatible (ver BREAKING CHANGES).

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
