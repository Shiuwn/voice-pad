package main

import (
	"fmt"
	"github.com/lxn/win"
	"golang.org/x/sys/windows"
	"net"
	"os"
	"path/filepath"
	"runtime"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
	"unsafe"
)

var (
	mu           sync.Mutex
	secret       []byte
	paused, show bool
	uiLanguage   string
	path         string
	addresses    []string
	index        int
)

func localized(lang, c, e string) string {
	text := translate(lang, c, e)
	if lang == "zh-Hant" {
		return chineseScript(text, lang)
	}
	return text
}

func tr(c, e string) string { return localized(uiLanguage, c, e) }

func ptr(s string) *uint16 { return syscall.StringToUTF16Ptr(s) }
func protect(data []byte, save bool) ([]byte, error) {
	var out windows.DataBlob
	in := windows.DataBlob{Size: uint32(len(data)), Data: &data[0]}
	var err error
	if save {
		err = windows.CryptProtectData(&in, nil, nil, 0, nil, 1, &out)
	} else {
		err = windows.CryptUnprotectData(&in, nil, nil, 0, nil, 1, &out)
	}
	if err != nil {
		return nil, err
	}
	defer windows.LocalFree(windows.Handle(unsafe.Pointer(out.Data)))
	return append([]byte{}, unsafe.Slice(out.Data, out.Size)...), nil
}
func rotate() bool {
	key := random(32)
	data, err := protect(key, true)
	if err != nil || os.WriteFile(path+".new", data, 0600) != nil || os.Rename(path+".new", path) != nil {
		return false
	}
	secret = key
	targets = map[string]target{}
	return true
}
func alert(s string) { win.MessageBox(0, ptr(s), ptr("Vibe Key Mobile"), win.MB_ICONERROR) }
func refresh() {
	addresses = nil
	index = 0
	all, _ := net.InterfaceAddrs()
	for _, a := range all {
		ip, _, _ := net.ParseCIDR(a.String())
		if ip.To4() != nil && ip.IsPrivate() {
			addresses = append(addresses, ip.String())
		}
	}
}

// A phone polls every few seconds. No pairing history or address is logged.
var lastContact atomic.Int64
var online bool

func hidePairing(h win.HWND) {
	win.KillTimer(h, 1)
	show = false
	syncControls(h)
}

func syncControls(h win.HWND) {
	for id, btn := range buttons {
		caption(btn, buttonLabel(id))
		win.InvalidateRect(btn, nil, false)
	}
	win.EnableWindow(buttons[1], !paused && len(addresses) > 0)
	win.InvalidateRect(h, nil, false)
}

func caption(h win.HWND, s string) {
	user.NewProc("SetWindowTextW").Call(uintptr(h), uintptr(unsafe.Pointer(ptr(s))))
}

const modelChanged = win.WM_APP + 73

func syncModel(h win.HWND) {
	state, percent := speech.status()
	source := speech.currentModel()
	if state == modelState && percent == modelPercent && source == displayedModel {
		return
	}
	changed := state != modelState || source != displayedModel
	displayedModel = source
	modelState, modelPercent = state, percent
	if btn := buttons[5]; changed && btn != 0 {
		caption(btn, buttonLabel(5))
		win.EnableWindow(btn, state != "busy" && state != "checking")
		win.InvalidateRect(btn, nil, false)
	}
	row := win.RECT{Left: px(24), Top: px(378), Right: px(528), Bottom: px(456)}
	win.InvalidateRect(h, &row, false)
}

// Each remote model has its own source submenu. Installed models only
// need local verification when selected. The menu owns its submenus.
func manageModels(h win.HWND, state string) {
	menu := win.CreatePopupMenu()
	if menu == 0 {
		return
	}
	defer win.DestroyMenu(menu)
	item := func(parent win.HMENU, flags, id uintptr, label string) {
		appendMenuW.Call(uintptr(parent), flags, id, uintptr(unsafe.Pointer(ptr(label))))
	}
	models := []modelSource{baseModel, turboModel}
	const remove = 1
	for i, model := range models {
		id := uintptr(10 * (i + 1))
		label := model.name + " · " + model.sizeLabel()
		active := displayedModel == model
		switch {
		case active && state == "ready":
			item(menu, win.MF_CHECKED|win.MF_GRAYED, id, label)
		case speech.installed(model) && !(active && state == "failed"):
			item(menu, win.MF_STRING, id, tr("使用 ", "Use ")+label)
		default:
			sources := win.CreatePopupMenu()
			if sources == 0 {
				continue
			}
			item(sources, win.MF_STRING, id+1, "Hugging Face")
			item(sources, win.MF_STRING, id+2, tr("HF-Mirror（第三方镜像）", "HF-Mirror (third-party mirror)"))
			if hasManualProxy() {
				item(sources, win.MF_STRING, id+4, tr("HF-Mirror（第三方镜像 · 直连）", "HF-Mirror (third party, direct)"))
			}
			item(sources, win.MF_STRING, id+3, tr("从文件导入…", "Import model…"))
			item(menu, win.MF_POPUP, uintptr(sources), tr("下载 ", "Download ")+label)
		}
	}
	if state == "ready" {
		appendMenuW.Call(uintptr(menu), win.MF_SEPARATOR, 0, 0)
		item(menu, win.MF_STRING, remove, tr("移除 ", "Remove ")+displayedModel.name+"…")
	}
	var r win.RECT
	win.GetWindowRect(buttons[5], &r)
	choice := int(win.TrackPopupMenu(menu, win.TPM_RETURNCMD|win.TPM_NONOTIFY|win.TPM_RIGHTALIGN, r.Right, r.Bottom, 0, h, nil))
	if choice == remove {
		msg := fmt.Sprintf(tr("移除 Whisper %s 模型？\n其他模型和配对不受影响。", "Remove Whisper %s?\nOther models and pairings will be kept."), displayedModel.name)
		if win.MessageBox(h, ptr(msg), ptr("Vibe Key Mobile"), win.MB_YESNO|win.MB_DEFBUTTON2|win.MB_ICONWARNING) == win.IDYES {
			if err := speech.remove(); err != nil {
				alert(tr("移除失败，请在转写结束后重试。", "Could not remove the model. Retry when transcription has finished."))
			}
		}
	} else if choice >= 10 && choice/10 <= len(models) {
		model := models[choice/10-1]
		switch choice % 10 {
		case 0:
			speech.selectModel(model, "")
		case 1:
			speech.selectModel(model, model.url)
		case 2:
			speech.selectModel(model, model.mirror())
		case 3:
			importModel(h, model)
		case 4:
			speech.install(model, model.mirror(), "", true)
		}
	}
}

func modelAction(h win.HWND) {
	state, _ := speech.status()
	if state == modelState {
		switch state {
		case "absent", "failed", "ready":
			manageModels(h, state)
		case "downloading":
			speech.cancel()
		}
	}
	syncModel(h)
}

func proc(h win.HWND, m uint32, w, l uintptr) uintptr {
	if result, handled := trayMessage(h, m, w, l); handled {
		return result
	}
	switch m {
	case modelChanged:
		syncModel(h)
		return 0
	case win.WM_ERASEBKGND:
		return 1
	case win.WM_DRAWITEM:
		// WM_DRAWITEM supplies a pointer for the duration of this call.
		item := *(**win.DRAWITEMSTRUCT)(unsafe.Pointer(&l))
		if item != nil && item.CtlType == 4 {
			drawButton(item)
			return 1
		}
	case win.WM_SHOWWINDOW:
		if w == 0 {
			win.KillTimer(h, 2)
		} else {
			win.SetTimer(h, 2, 1000, 0)
			checkConnection(h)
		}
	case win.WM_PAINT:
		draw(h)
		return 0
	case win.WM_TIMER:
		switch w {
		case 1:
			hidePairing(h)
		case 2:
			checkConnection(h)
		}
		return 0
	case win.WM_COMMAND:
		switch w & 65535 {
		case 1:
			if !paused && len(addresses) > 0 {
				show = !show
			}
		case 2:
			mu.Lock()
			paused = !paused
			targets = map[string]target{}
			lastContact.Store(0)
			mu.Unlock()
			online, show = false, false
		case 3:
			hidePairing(h)
			if win.MessageBox(h, ptr(tr("撤销所有手机的配对？之后需要重新扫码。", "Revoke all phones? You will need to pair them again.")), ptr("Vibe Key Mobile"), win.MB_YESNO|win.MB_DEFBUTTON2|win.MB_ICONWARNING) != win.IDYES {
				return 0
			}
			mu.Lock()
			ok := rotate()
			if ok {
				lastContact.Store(0)
				online = false
			}
			mu.Unlock()
			if !ok {
				alert(tr("撤销失败", "Revocation failed"))
			}
		case 5:
			modelAction(h)
			return 0
		case 4:
			if index+1 < len(addresses) {
				index++
			} else {
				refresh()
			}
		default:
			return win.DefWindowProc(h, m, w, l)
		}
		if len(addresses) == 0 {
			show = false
		}
		win.KillTimer(h, 1)
		if show && win.SetTimer(h, 1, 60000, 0) == 0 {
			show = false
		}
		syncControls(h)
		updateTray(h)
		return 0
	case win.WM_DESTROY:
		win.PostQuitMessage(0)
		return 0
	}
	return win.DefWindowProc(h, m, w, l)
}
func checkConnection(h win.HWND) {
	active := !paused && (modelState == "busy" || time.Now().Unix()-lastContact.Load() < 12)
	if active != online {
		online = active
		if active {
			hidePairing(h)
		} else {
			syncControls(h)
		}
	}
}

func main() {
	runtime.LockOSThread()
	lang, _, _ := syscall.NewLazyDLL("kernel32.dll").NewProc("GetUserDefaultUILanguage").Call()
	uiLanguage = systemLanguage(lang)
	listener, e := net.Listen("tcp4", ":39681")
	if e != nil {
		if restoreExisting() {
			return
		}
		alert(tr("端口占用，请检查是否已启动", "Port busy. Already running?"))
		return
	}
	dir := filepath.Join(os.Getenv("LOCALAPPDATA"), "VibeKeyMobile")
	path = filepath.Join(dir, "pairing")
	os.MkdirAll(dir, 0700)
	if data, e := os.ReadFile(path); e == nil && len(data) > 0 {
		secret, _ = protect(data, false)
	}
	if len(secret) != 32 && !rotate() {
		alert(tr("无法保存配对信息", "Cannot save pairing"))
		return
	}
	refresh()
	inst := win.GetModuleHandle(nil)
	cls := ptr("VibeKeyMobile")
	initDisplay(inst)
	defer releaseFonts()
	smallIcon := loadBrand(inst, win.GetSystemMetrics(win.SM_CXSMICON))
	wc := win.WNDCLASSEX{HIcon: loadBrand(inst, win.GetSystemMetrics(win.SM_CXICON)), HIconSm: smallIcon, HInstance: inst, LpszClassName: cls, LpfnWndProc: syscall.NewCallback(proc), HbrBackground: win.HBRUSH(win.GetStockObject(win.WHITE_BRUSH)), HCursor: win.LoadCursor(0, win.MAKEINTRESOURCE(win.IDC_ARROW))}
	wc.CbSize = uint32(unsafe.Sizeof(wc))
	if win.RegisterClassEx(&wc) == 0 {
		return
	}
	style := uint32(win.WS_CLIPCHILDREN | win.WS_CAPTION | win.WS_SYSMENU | win.WS_MINIMIZEBOX)
	r := win.RECT{Right: px(viewWidth), Bottom: px(viewHeight)}
	user.NewProc("AdjustWindowRectEx").Call(uintptr(unsafe.Pointer(&r)), uintptr(style), 0, 0)
	h := win.CreateWindowEx(0, cls, ptr(tr("声键", "Vibe Key Mobile")), style, win.CW_USEDEFAULT, win.CW_USEDEFAULT, r.Right-r.Left, r.Bottom-r.Top, 0, 0, inst, nil)
	if h == 0 {
		return
	}
	createButtons(h, inst)
	speech.init(dir, func() { win.PostMessage(h, modelChanged, 0, 0) })
	defer speech.close()
	syncModel(h)
	startTray(h, smallIcon)
	syncControls(h)
	win.ShowWindow(h, win.SW_SHOW)
	go serve(listener, func() []byte { mu.Lock(); defer mu.Unlock(); return secret }, handle)
	var msg win.MSG
	for win.GetMessage(&msg, 0, 0, 0) > 0 {
		if msg.Message == win.WM_KEYDOWN {
			switch msg.WParam {
			case win.VK_ESCAPE:
				if show {
					hidePairing(h)
				} else {
					win.SendMessage(h, win.WM_CLOSE, 0, 0)
				}
				continue
			case win.VK_RETURN:
				if btn := win.GetFocus(); btn != 0 && win.IsWindowEnabled(btn) && btn != h {
					win.SendMessage(btn, win.BM_CLICK, 0, 0)
				}
				continue
			case win.VK_TAB:
				if win.IsDialogMessage(h, &msg) {
					continue
				}
			}
		}
		win.TranslateMessage(&msg)
		win.DispatchMessage(&msg)
	}
}
