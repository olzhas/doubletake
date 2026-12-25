//go:build !linux || !flatpak

package main

import "context"

const flatpakBuild = false

func hideCredentialInput(context.Context) func() { return nil }
