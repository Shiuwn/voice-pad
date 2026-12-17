package main

import (
	"crypto/subtle"
	"github.com/lxn/win"
	"golang.org/x/sys/windows"
	"path/filepath"
	"strings"
	"syscall"
	"time"
	"unicode/utf16"
	"unsafe"
)

var user = syscall.NewLazyDLL("user32.dll")

func current() (focus, bool) {
	hwnd := win.GetForegroundWindow()
	f := focus{window: uintptr(hwnd)}
	thread := win.GetWindowThreadProcessId(hwnd, &f.pid)
	if thread == 0 || f.pid == windows.GetCurrentProcessId() {
		return f, false
	}
	var gui struct {
		size, flags                               uint32
		active, focus, capture, menu, move, caret win.HWND
		rect                                      win.RECT
	}
	gui.size = uint32(unsafe.Sizeof(gui))
	ok, _, _ := user.NewProc("GetGUIThreadInfo").Call(uintptr(thread), uintptr(unsafe.Pointer(&gui)))
	if ok == 0 || gui.focus == 0 || gui.active != hwnd {
		return f, false
	}
	f.field = uintptr(gui.focus)
	var class [256]uint16
	if _, err := win.GetClassName(gui.focus, &class[0], len(class)); err != nil {
		return f, false
	}
	if strings.Contains(strings.ToLower(syscall.UTF16ToString(class[:])), "edit") && win.GetWindowLong(gui.focus, win.GWL_STYLE)&0x20 != 0 {
		return f, false
	}
	p, e := windows.OpenProcess(windows.PROCESS_QUERY_LIMITED_INFORMATION, false, f.pid)
	if e != nil {
		return f, false
	}
	defer windows.CloseHandle(p)
	var buf [1024]uint16
	n := uint32(len(buf))
	if windows.QueryFullProcessImageName(p, 0, &buf[0], &n) != nil {
		return f, false
	}
	f.app = strings.TrimSuffix(filepath.Base(syscall.UTF16ToString(buf[:])), ".exe")
	return f, true
}

func inject(f focus, value string, text bool) bool {
	var events []win.KEYBD_INPUT
	add := func(v, scan uint16, flags uint32) {
		events = append(events, win.KEYBD_INPUT{Type: 1, Ki: win.KEYBDINPUT{WVk: v, WScan: scan, DwFlags: flags}})
	}
	if text {
		value = strings.ReplaceAll(value, "\r\n", "\n")
		for _, u := range utf16.Encode([]rune(value)) {
			if u < 32 && u != 10 && u != 9 {
				return false
			}
			add(0, u, 4)
			add(0, u, 6)
		}
	} else {
		k := keys(value)
		for _, v := range k {
			add(v, 0, 0)
		}
		for i := len(k) - 1; i >= 0; i-- {
			add(k[i], 0, 2)
		}
	}
	if now, ok := current(); !ok || now != f || len(events) == 0 {
		return false
	}
	return win.SendInput(uint32(len(events)), unsafe.Pointer(&events[0]), int32(unsafe.Sizeof(events[0]))) == uint32(len(events))
}

func handle(key []byte, r message) message {
	mu.Lock()
	defer mu.Unlock()
	fail := func(c, e string) message {
		return message{"error": localized(messageLanguage(r["lang"], uiLanguage), c, e)}
	}
	if paused || len(key) != 32 || subtle.ConstantTimeCompare(key, secret) != 1 {
		return fail("接收已暂停或配对已撤销", "Paused or revoked")
	}
	lastContact.Store(time.Now().Unix())
	if r["op"] == "audio" {
		// Inference can take minutes. Keep pause/revoke, status and keys live.
		mu.Unlock()
		reply := speech.transcribe(r, fail)
		if text := reply["text"]; text != "" && r["speechLang"] == "zh" {
			reply["text"] = chineseScript(text, r["lang"])
		}
		mu.Lock()
		if paused || subtle.ConstantTimeCompare(key, secret) != 1 {
			return fail("接收已暂停或配对已撤销", "Paused or revoked")
		}
		lastContact.Store(time.Now().Unix())
		return reply
	}
	f, ok := current()
	// Pairing leaves our QR window in front. Acknowledge the connection
	// but never allow input into the receiver itself.
	if r["op"] == "status" {
		if !ok {
			f.app = "Vibe Key Mobile"
		}
		return speech.capabilities(f.app)
	}
	if !ok {
		return fail("请聚焦普通输入框", "Focus a regular input field")
	}
	return dispatch(r, f, fail, inject)
}
