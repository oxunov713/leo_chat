package migrations

import "embed"

// Files contains the ordered up migrations bundled into the backend binary.
//
//go:embed *.up.sql
var Files embed.FS
