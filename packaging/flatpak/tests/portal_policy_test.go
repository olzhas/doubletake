// This test is copied into upstream's internal/airplay package by the manifest.
package airplay

import (
	"os"
	"strings"
	"sync/atomic"
	"testing"

	"github.com/godbus/dbus/v5"
)

func TestFlatpakPortalUsesFreshConsent(t *testing.T) {
	service, _ := startPrivatePortalBus(t)
	dummy, err := os.Open("/dev/null")
	if err != nil {
		t.Fatal(err)
	}
	defer dummy.Close()

	portal := &flatpakPortalMock{
		conn: service, remote: dummy, selections: make(chan map[string]dbus.Variant, 2),
	}
	if err := service.Export(portal, portalObjectPath, portalScreenCastInterface); err != nil {
		t.Fatal(err)
	}
	if err := service.Export(portal, portalObjectPath, "org.freedesktop.DBus.Properties"); err != nil {
		t.Fatal(err)
	}

	node, fd, session, token, err := requestScreencast(t.Context(), true, "synthetic-old-grant", true, nil, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer session.Close()
	defer fd.Close()
	if node != 42 || token != "" || portal.opens.Load() != 1 {
		t.Fatal("successful consent must supply a remote without a restore token")
	}

	portal.cancel.Store(true)
	_, fd, session, _, err = requestScreencast(t.Context(), true, "synthetic-old-grant", true, nil, nil)
	if err == nil || fd != nil || session != nil || portal.opens.Load() != 1 {
		t.Fatal("cancelled consent must end the session before opening a remote")
	}
	for attempt := 0; attempt < 2; attempt++ {
		options := <-portal.selections
		if _, ok := options["restore_token"]; ok {
			t.Fatal("requested restoration of a previous grant")
		}
		if _, ok := options["persist_mode"]; ok {
			t.Fatal("requested persistence instead of the portal default")
		}
		if options["types"].Value() != uint32(3) || options["multiple"].Value() != false {
			t.Fatal("expected a single monitor or window")
		}
	}
}

type flatpakPortalMock struct {
	conn       *dbus.Conn
	remote     *os.File
	selections chan map[string]dbus.Variant
	opens      atomic.Int32
	cancel     atomic.Bool
}

func (p *flatpakPortalMock) Get(_ string, property string) (dbus.Variant, *dbus.Error) {
	switch property {
	case "version":
		return dbus.MakeVariant(uint32(5)), nil
	case "AvailableSourceTypes":
		return dbus.MakeVariant(uint32(7)), nil
	default:
		return dbus.Variant{}, dbus.NewError("org.freedesktop.DBus.Error.UnknownProperty", nil)
	}
}

func (p *flatpakPortalMock) CreateSession(sender dbus.Sender, options map[string]dbus.Variant) (dbus.ObjectPath, *dbus.Error) {
	session := flatpakPortalPath(portalSessionPathPrefix, sender, options["session_handle_token"])
	if err := p.conn.Export(&portalCloseRecorder{}, session, portalSessionInterface); err != nil {
		return "", dbus.MakeFailedError(err)
	}
	return p.respond(sender, options, 0, map[string]dbus.Variant{"session_handle": dbus.MakeVariant(session)})
}

func (p *flatpakPortalMock) SelectSources(sender dbus.Sender, _ dbus.ObjectPath, options map[string]dbus.Variant) (dbus.ObjectPath, *dbus.Error) {
	p.selections <- options
	return p.respond(sender, options, 0, map[string]dbus.Variant{})
}

func (p *flatpakPortalMock) Start(sender dbus.Sender, _ dbus.ObjectPath, _ string, options map[string]dbus.Variant) (dbus.ObjectPath, *dbus.Error) {
	if p.cancel.Load() {
		return p.respond(sender, options, 1, map[string]dbus.Variant{})
	}
	streams := []struct {
		Node       uint32
		Properties map[string]dbus.Variant
	}{{42, map[string]dbus.Variant{}}}
	return p.respond(sender, options, 0, map[string]dbus.Variant{
		"streams":       dbus.MakeVariant(streams),
		"restore_token": dbus.MakeVariant("synthetic-new-grant"),
	})
}

func (p *flatpakPortalMock) OpenPipeWireRemote(_ dbus.ObjectPath, _ map[string]dbus.Variant) (dbus.UnixFD, *dbus.Error) {
	p.opens.Add(1)
	return dbus.UnixFD(p.remote.Fd()), nil
}

func (p *flatpakPortalMock) respond(sender dbus.Sender, options map[string]dbus.Variant, code uint32, result map[string]dbus.Variant) (dbus.ObjectPath, *dbus.Error) {
	request := flatpakPortalPath(portalRequestPathPrefix, sender, options["handle_token"])
	if err := p.conn.Emit(request, portalRequestInterface+".Response", code, result); err != nil {
		return "", dbus.MakeFailedError(err)
	}
	return request, nil
}

func flatpakPortalPath(prefix dbus.ObjectPath, sender dbus.Sender, token dbus.Variant) dbus.ObjectPath {
	client := strings.ReplaceAll(strings.TrimPrefix(string(sender), ":"), ".", "_")
	return dbus.ObjectPath(string(prefix) + "/" + client + "/" + token.Value().(string))
}
