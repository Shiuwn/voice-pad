package main

import (
	"os"
	"runtime"
	"syscall"
	"testing"

	"github.com/lxn/win"
)

func TestTrayStatus(t *testing.T) {
	oldLang, oldPaused, oldAddrs := uiLanguage, paused, addresses
	defer func() { uiLanguage, paused, addresses = oldLang, oldPaused, oldAddrs }()
	for _, tc := range []struct {
		language       string
		paused, online bool
		tip            string
	}{
		{"en", false, true, "Vibe Key Mobile · Listening"},
		{"zh", false, false, "声键 · 等待网络"},
		{"en", true, true, "Vibe Key Mobile · Paused"},
		{"zh", true, false, "声键 · 已暂停"},
	} {
		uiLanguage, paused, addresses = tc.language, tc.paused, nil
		if tc.online {
			addresses = []string{"192.168.1.22"}
		}
		data := trayData(123)
		if syscall.UTF16ToString(data.SzTip[:]) != tc.tip || data.HWnd != 123 || data.UCallbackMessage != trayCallback {
			t.Fatal(tc)
		}
	}
}

// This smoke test briefly displays a real notification icon on an interactive desktop.
func TestTrayLifecycle(t *testing.T) {
	if os.Getenv("VIBE_TEST_TRAY") != "1" {
		t.Skip("set VIBE_TEST_TRAY=1 on an interactive Windows desktop")
	}
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	inst := win.GetModuleHandle(nil)
	h := win.CreateWindowEx(win.WS_EX_TOOLWINDOW, ptr("STATIC"), ptr("Vibe Key Mobile test"), win.WS_POPUP, -500, -500, 32, 32, 0, 0, inst, nil)
	if h == 0 {
		t.Fatal("test window unavailable")
	}
	defer win.DestroyWindow(h)
	startTray(h, 0)
	defer trayMessage(h, win.WM_DESTROY, 0, 0)
	if !trayReady || !trayV4 || taskbarCreated == 0 {
		t.Fatal("tray unavailable")
	}
	win.ShowWindow(h, win.SW_SHOWNOACTIVATE)
	for _, tc := range []struct {
		msg uint32
		w   uintptr
	}{
		{win.WM_CLOSE, 0}, {win.WM_SYSCOMMAND, win.SC_MINIMIZE},
	} {
		show = true
		if _, handled := trayMessage(h, tc.msg, tc.w, 0); !handled || win.IsWindowVisible(h) || show {
			t.Fatal("hide failed")
		}
		data := trayData(h)
		if !win.Shell_NotifyIcon(win.NIM_DELETE, &data) {
			t.Fatal("remove before shell restart")
		}
		trayMessage(h, taskbarCreated, 0, 0)
		if !trayReady || !win.Shell_NotifyIcon(win.NIM_MODIFY, &data) {
			t.Fatal("restore tray after shell restart")
		}
		trayMessage(h, trayCallback, 0, win.NIN_KEYSELECT)
		if !win.IsWindowVisible(h) {
			t.Fatal("restore failed")
		}
	}
}
