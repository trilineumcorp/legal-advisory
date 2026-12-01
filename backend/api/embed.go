// Package api embeds the OpenAPI document (openapi.yaml), the contract shared
// by the backend, the Flutter app and the admin console.
package api

import _ "embed"

// OpenAPI is the raw OpenAPI 3.1 document.
//
//go:embed openapi.yaml
var OpenAPI []byte
