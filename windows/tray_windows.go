package main

import (
	"syscall"
	"unsafe"

	"github.com/lxn/win"
)

const (
	trayCallback = win.WM_APP + 71
	trayRestore  = win.WM_APP + 72
	trayRetry    = 0x564b
	trayOpen     = 10
	trayExit     = 11
)

// All shell calls and menu commands run on the window thread.
var (
	trayReady, trayV4 bool
	trayIcon          win.HICON
	taskbarCreated    uint32
	appendMenuW       = user.NewProc("AppendMenuW")
)

func restoreExisting() bool {
	h := win.FindWindow(ptr("VibeKeyMobile"), nil)
	return h != 0 && win.PostMessage(h, trayRestore, 0, 0) != 0
}

func restoreWindow(h win.HWND) {
	win.ShowWindow(h, win.SW_RESTORE)
	win.SetForegroundWindow(h)
}

func startTray(h win.HWND, icon win.HICON) {
	taskbarCreated = win.RegisterWindowMessage(ptr("TaskbarCreated"))
	if icon == 0 {
		icon = win.LoadIcon(0, win.MAKEINTRESOURCE(win.IDI_APPLICATION))
	}
	trayIcon = icon
	updateTray(h)
}

func trayData(h win.HWND) win.NOTIFYICONDATA {
	data := win.NOTIFYICONDATA{HWnd: h, UID: 1, HIcon: trayIcon, UCallbackMessage: trayCallback,
		UFlags: win.NIF_ICON | win.NIF_MESSAGE | win.NIF_TIP | win.NIF_SHOWTIP}
	data.CbSize = uint32(unsafe.Sizeof(data))
	status := tr("接收中", "Listening")
	if paused {
		status = tr("已暂停", "Paused")
	} else if len(addresses) == 0 {
		status = tr("等待网络", "Waiting for network")
	}
	copy(data.SzTip[:], syscall.StringToUTF16(tr("声键", "Vibe Key Mobile")+" · "+status))
	return data
}

func updateTray(h win.HWND) {
	data := trayData(h)
	// Check the icon is actually reachable before removing the taskbar button.
	if trayReady && win.Shell_NotifyIcon(win.NIM_MODIFY, &data) {
		return
	}
	trayReady = win.Shell_NotifyIcon(win.NIM_ADD, &data)
	if trayReady {
		data.UVersion = win.NOTIFYICON_VERSION_4
		trayV4 = win.Shell_NotifyIcon(win.NIM_SETVERSION, &data)
		win.KillTimer(h, trayRetry)
	} else {
		// Explorer can broadcast TaskbarCreated before its notification area is ready.
		win.SetTimer(h, trayRetry, 3000, 0)
		if !win.IsWindowVisible(h) {
			win.ShowWindow(h, win.SW_SHOWNOACTIVATE)
		}
	}
	win.InvalidateRect(h, nil, false)
}

func trayMenu(h win.HWND, pos win.POINT) {
	menu := win.CreatePopupMenu()
	if menu == 0 {
		restoreWindow(h)
		return
	}
	defer win.DestroyMenu(menu)
	item := func(id uintptr, text string) {
		appendMenuW.Call(uintptr(menu), win.MF_STRING, id, uintptr(unsafe.Pointer(ptr(text))))
	}
	item(trayOpen, tr("打开声键(&O)", "&Open Vibe Key Mobile"))
	win.SetMenuDefaultItem(menu, trayOpen, false)
	if paused {
		item(2, tr("恢复接收(&R)", "&Resume input"))
	} else {
		item(2, tr("暂停接收(&P)", "&Pause input"))
	}
	item(3, tr("撤销所有配对(&V)…", "Re&voke all pairings…"))
	appendMenuW.Call(uintptr(menu), win.MF_SEPARATOR, 0, 0)
	item(trayExit, tr("退出声键(&X)", "E&xit Vibe Key Mobile"))

	win.SetForegroundWindow(h)
	id := win.TrackPopupMenu(menu, win.TPM_RETURNCMD|win.TPM_NONOTIFY|win.TPM_RIGHTBUTTON|win.TPM_BOTTOMALIGN, pos.X, pos.Y, 0, h, nil)
	win.PostMessage(h, win.WM_NULL, 0, 0)
	switch id {
	case trayOpen:
		restoreWindow(h)
	case 2, 3:
		if id == 3 {
			restoreWindow(h)
		}
		win.SendMessage(h, win.WM_COMMAND, uintptr(id), 0)
	case trayExit:
		win.DestroyWindow(h)
	default:
		data := trayData(h)
		win.Shell_NotifyIcon(win.NIM_SETFOCUS, &data)
	}
}

func trayMessage(h win.HWND, m uint32, w, l uintptr) (uintptr, bool) {
	switch {
	case m == trayRestore:
		restoreWindow(h)
	case m == trayCallback:
		if !win.IsWindowEnabled(h) {
			return 0, true
		}
		event := uint32(l) & 0xffff
		switch event {
		case win.WM_LBUTTONUP, win.NIN_SELECT, win.NIN_KEYSELECT:
			restoreWindow(h)
		case win.WM_CONTEXTMENU, win.WM_RBUTTONUP:
			if trayV4 && event == win.WM_RBUTTONUP {
				break
			}
			// Version 4 supplies the icon position for keyboard invocation too.
			p := win.POINT{X: int32(int16(w)), Y: int32(int16(w >> 16))}
			if !trayV4 || (p.X == -1 && p.Y == -1) {
				win.GetCursorPos(&p)
			}
			trayMenu(h, p)
		}
	case m == win.WM_CLOSE, m == win.WM_SYSCOMMAND && w&0xfff0 == win.SC_MINIMIZE, m == win.WM_SIZE && w == 1:
		hidePairing(h)
		updateTray(h)
		if trayReady {
			win.ShowWindow(h, win.SW_HIDE)
		} else if m == win.WM_CLOSE {
			msg := tr("无法创建托盘图标。要退出声键并停止接收吗？", "The tray icon is unavailable. Quit and stop receiving input?")
			if win.MessageBox(h, ptr(msg), ptr("Vibe Key Mobile"), win.MB_YESNO|win.MB_ICONWARNING|win.MB_DEFBUTTON2) == win.IDYES {
				win.DestroyWindow(h)
			}
		} else {
			return 0, false
		}
	case taskbarCreated != 0 && m == taskbarCreated, m == win.WM_TIMER && w == trayRetry:
		updateTray(h)
	case m == win.WM_DESTROY:
		win.KillTimer(h, trayRetry)
		data := trayData(h)
		win.Shell_NotifyIcon(win.NIM_DELETE, &data)
		trayReady = false
		return 0, false // Main window owns PostQuitMessage.
	default:
		return 0, false
	}
	return 0, true
}
