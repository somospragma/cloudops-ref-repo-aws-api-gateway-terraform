# Changelog

Todos los cambios notables en este módulo serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.2.0] - 2026-12-18
### Added
- `create_custom_domain` por API (por defecto `true`). Con `false` el módulo crea solo el mapeo (`aws_api_gateway_base_path_mapping`) sobre un nombre de dominio que ya existe, sin necesitar `certificate_arn`. Permite que varias APIs compartan un mismo dominio con distinto `base_path`.
- Output `base_path_mappings`.
- Pruebas en `tests/shared-custom-domain.tftest.hcl`, incluida la que garantiza el comportamiento anterior por defecto.
### Compatibility
- Compatible hacia atrás: sin el campo nuevo se crea el dominio y el mapeo juntos, como en 2.1.0.
## [2.1.0] - 2026-12-16
### Added
- `integration_request_parameters` por ruta: mapeo de headers, querystring y path hacia el backend (ej. desde `context.authorizer.*`). Se combina con el mapeo de `{proxy+}`.
- `gateway_responses` por API: `aws_api_gateway_gateway_response` por `response_type`, con `status_code`, `response_templates` y `response_parameters`.
- Validaciones de las claves de `integration_request_parameters` y del `response_type`.
- Los cambios en gateway responses disparan un nuevo deployment.
- Pruebas en `tests/integration-params-gateway-responses.tftest.hcl`.
### Compatibility
- Compatible hacia atrás: los campos nuevos son opcionales.
## [2.0.0] - 2026-12-10

### Added
- VPC link V2 (`aws_apigatewayv2_vpc_link`) por API, con security group de salida opcional (`vpc_link_v2`).
- `integration_target` en las rutas `VPC_LINK`: integración privada directa con un ALB o NLB.
- Outputs `vpc_link_v2_ids`, `vpc_link_v2_arns` y `vpc_link_v2_security_group_ids`.
- Validaciones de las rutas `VPC_LINK` y de `vpc_link_v2`.
- Pruebas con `terraform test` (`tests/vpc-link-v2.tftest.hcl`).

### Changed
- Parte de `feature/vpc-link-proxy-passthrough`: proxy passthrough para `{proxy+}` y redespliegue por atributos.
- El disparador del despliegue incluye `integration_target`, `authorization`, `authorizer_id` y `api_key_required`.
- AWS provider `>= 6.25.0` y Terraform `>= 1.5.0`.

### Removed
- VPC link V1 (`aws_api_gateway_vpc_link`, solo NLB) y la variable `vpc_link`.

### Fixed
- El disparador del despliegue de la rama de origen fallaba en el plan con rutas MOCK (`uri` nulo en una plantilla de texto).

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
