// Package migrations embeds the SQL migration files so that the migrate
// command and tests run exactly the files in this directory, with no
// dependency on the working directory or a separate CLI install.
package migrations

import "embed"

// FS contains every NNNNNN_name.{up,down}.sql file.
//
//go:embed *.sql
var FS embed.FS
