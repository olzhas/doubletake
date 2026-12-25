//go:build flatpak

package main

import (
	"context"
	"errors"
	"log"
	"os"
	"sync"

	"golang.org/x/sys/unix"
)

const flatpakBuild = true

// Restore echo on cancellation even if the terminal read is still blocked.
func hideCredentialInput(ctx context.Context) func() {
	fd := int(os.Stdin.Fd())
	terminal, err := unix.IoctlGetTermios(fd, unix.TCGETS)
	if errors.Is(err, unix.ENOTTY) {
		return nil
	}
	if err != nil {
		log.Fatalf("inspect pairing terminal: %v", err)
	}
	quiet := *terminal
	quiet.Lflag &^= unix.ECHO | unix.ECHONL
	if err := unix.IoctlSetTermios(fd, unix.TCSETS, &quiet); err != nil {
		log.Fatalf("hide pairing input: %v", err)
	}
	restore := sync.OnceFunc(func() {
		_ = unix.IoctlSetTermios(fd, unix.TCSETS, terminal)
	})
	stop := context.AfterFunc(ctx, restore)
	return func() {
		stop()
		restore()
	}
}
