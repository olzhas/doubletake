package main

import (
	"flag"
	"os"
	"os/exec"
	"strings"
	"testing"
)

func TestSenderProfile(t *testing.T) {
	// Run the CLI in a subprocess because -help and invalid flags call os.Exit.
	if os.Getenv("DOUBLETAKE_TEST_CLI") == "1" {
		os.Args = append([]string{"doubletake"}, flag.Args()...)
		flag.CommandLine = flag.NewFlagSet("doubletake", flag.ExitOnError)
		main()
		return
	}
	run := func(args ...string) (string, error) {
		cmd := exec.Command(os.Args[0], append([]string{"-test.run=^TestSenderProfile$", "--"}, args...)...)
		cmd.Env = append(os.Environ(), "DOUBLETAKE_TEST_CLI=1")
		out, err := cmd.CombinedOutput()
		return string(out), err
	}
	help, err := run("-help")
	if err != nil || !strings.Contains(help, "-target ") {
		t.Fatalf("help: %v\n%s", err, help)
	}
	for _, name := range []string{"daemonize", "code", "debug", "video-source", "x11-window-id", "no-video", "audio-source"} {
		if strings.Contains(help, "  -"+name) == flatpakBuild {
			t.Errorf("unexpected visibility of -%s", name)
		}
	}
	if !flatpakBuild {
		return
	}
	for _, value := range []string{"1280x720", "h264", "none"} {
		if !strings.Contains(help, "(default \""+value+"\")") {
			t.Errorf("missing Flatpak default %q", value)
		}
	}
	for _, arg := range []string{"-debug", "-daemonize", "-code=1234", "-video-source=-"} {
		if out, err := run(arg, "-version"); err == nil || !strings.Contains(out, "flag provided but not defined") {
			t.Errorf("expected rejection of %s: %v\n%s", arg, err, out)
		}
	}
	if out, err := run("-no-audio=false", "-fps=0"); err == nil || !strings.Contains(out, "audio is unavailable") {
		t.Errorf("expected rejection of audio: %v\n%s", err, out)
	}
}
