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
	if strings.Contains(help, "-check-capture") != flatpakBuild {
		t.Fatal("unexpected visibility of -check-capture")
	}
	if !flatpakBuild {
		return
	}
	t.Setenv("XDG_SESSION_TYPE", "x11")
	t.Setenv("DISPLAY", "")
	if out, err := run("-check-capture"); err == nil || !strings.Contains(out, "--socket=x11") {
		t.Fatalf("expected instructions for enabling X11: %v\n%s", err, out)
	}
	if out, err := run("-check-capture", "-test"); err == nil || !strings.Contains(out, "cannot be combined") {
		t.Fatalf("expected rejection of synthetic capture: %v\n%s", err, out)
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

func TestFlatpakPortalOnly(t *testing.T) {
	for _, tc := range []struct {
		session, display string
		portal, wantErr  bool
	}{
		{"x11", ":99.0", false, false},
		{"x11", "", false, true},
		{"wayland", ":0", true, false},
		{"wayland", "", true, false},
		{"", ":0", true, false},
	} {
		portal, err := flatpakPortalOnly(tc.session, tc.display)
		if portal != tc.portal || (err != nil) != tc.wantErr {
			t.Errorf("session %q, display %q: got portal=%t, err=%v", tc.session, tc.display, portal, err)
		}
	}
}
