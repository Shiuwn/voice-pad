package main

import (
	"encoding/base64"
	"strconv"
	"syscall"
	"unsafe"

	"github.com/lxn/win"
	qr "github.com/skip2/go-qrcode"
)

const (
	viewWidth  = 552
	viewHeight = 562
	white      = 0xffffff
	ink        = 0x171e30
	muted      = 0x57637b
	accent     = 0x294fc2
	wave       = 0xeaf1ff
	panel      = 0xeaf0ff
	border     = 0xdce2ef
	success    = 0x00725b
	caution    = 0x8b4707
	danger     = 0x9d3039
)

var (
	dpi      int32
	brand    win.HICON
	fonts    = map[[2]int32]win.HFONT{}
	buttons  = map[int]win.HWND{}
	setBrush = syscall.NewLazyDLL("gdi32.dll").NewProc("SetDCBrushColor")
)

func px(n int32) int32 { return (n*dpi + 48) / 96 }

func loadBrand(inst win.HINSTANCE, size int32) win.HICON {
	return win.HICON(win.LoadImage(inst, win.MAKEINTRESOURCE(1), win.IMAGE_ICON, size, size, win.LR_SHARED))
}
func initDisplay(inst win.HINSTANCE) {
	dc := win.GetDC(0)
	dpi = win.GetDeviceCaps(dc, win.LOGPIXELSX)
	win.ReleaseDC(0, dc)
	if dpi <= 0 {
		dpi = 96
	}
	// Keep the title bar and controls within the work area on small laptops.
	var work win.RECT
	if win.SystemParametersInfo(0x30, 0, unsafe.Pointer(&work), 0) {
		for dpi > 84 && (px(viewHeight+48) > work.Bottom-work.Top || px(viewWidth+20) > work.Right-work.Left) {
			dpi--
		}
	}
	brand = loadBrand(inst, px(44))
}

func font(size, weight int32) win.HFONT {
	key := [2]int32{size, weight}
	if f := fonts[key]; f != 0 {
		return f
	}
	lf := win.LOGFONT{LfHeight: -px(size), LfWeight: weight, LfQuality: 5, LfCharSet: 1}
	face := "Segoe UI"
	switch uiLanguage {
	case "zh":
		face = "Microsoft YaHei UI"
	case "zh-Hant":
		face = "Microsoft JhengHei"
	case "ja":
		face = "Meiryo UI"
	case "ko":
		face = "Malgun Gothic"
	}
	copy(lf.LfFaceName[:], syscall.StringToUTF16(face))
	fonts[key] = win.CreateFontIndirect(&lf)
	return fonts[key]
}
func releaseFonts() {
	for _, f := range fonts {
		win.DeleteObject(win.HGDIOBJ(f))
	}
}

type canvas struct{ dc win.HDC }

func rgb(hex int) win.COLORREF { return win.COLORREF(hex>>16 | hex&0xff00 | (hex&255)<<16) }
func (c canvas) fill(color int) {
	win.SelectObject(c.dc, win.GetStockObject(win.DC_BRUSH))
	win.SelectObject(c.dc, win.GetStockObject(win.NULL_PEN))
	setBrush.Call(uintptr(c.dc), uintptr(rgb(color)))
}
func (c canvas) box(x, y, w, h, r int32, color int) {
	c.fill(color)
	win.RoundRect(c.dc, px(x), px(y), px(x+w)+1, px(y+h)+1, px(2*r), px(2*r))
}
func (c canvas) text(x, y, w, h, size, weight int32, color int, s string, flags uint32) {
	win.SelectObject(c.dc, win.HGDIOBJ(font(size, weight)))
	win.SetBkMode(c.dc, win.TRANSPARENT)
	win.SetTextColor(c.dc, rgb(color))
	// Measure translated labels at the actual system DPI before painting.
	for size > 12 {
		bounds := win.RECT{Right: px(w)}
		win.DrawTextEx(c.dc, ptr(s), -1, &bounds, flags|win.DT_NOPREFIX|win.DT_CALCRECT, nil)
		if bounds.Right <= px(w) && bounds.Bottom <= px(h) {
			break
		}
		size--
		win.SelectObject(c.dc, win.HGDIOBJ(font(size, weight)))
	}
	rect := win.RECT{Left: px(x), Top: px(y), Right: px(x + w), Bottom: px(y + h)}
	win.DrawTextEx(c.dc, ptr(s), -1, &rect, flags|win.DT_NOPREFIX, nil)
}

const centered = win.DT_CENTER | win.DT_SINGLELINE | win.DT_VCENTER

func (c canvas) illustration() {
	// Linked desktop and phone, using the same waveform as the app icon.
	c.box(334, 130, 152, 100, 10, ink)
	c.box(339, 135, 142, 90, 6, accent)
	c.box(399, 230, 22, 15, 0, ink)
	c.box(378, 244, 64, 5, 2, ink)
	for i, h := range []int32{12, 26, 42, 24, 52, 34, 18, 28, 12} {
		c.box(366+int32(i)*10, 180-h/2, 5, h, 3, wave)
	}
	c.box(452, 166, 54, 100, 10, ink)
	c.box(456, 170, 46, 92, 7, white)
	c.box(472, 173, 14, 3, 2, ink)
	c.box(462, 223, 34, 30, 6, panel)
	win.DrawIconEx(c.dc, px(465), px(186), brand, px(28), px(28), 0, 0, win.DI_NORMAL)
	for i := int32(0); i < 3; i++ {
		c.box(468, 230+i*7, 22-i*4, 3, 1, accent)
	}
}

func (c canvas) pairingCode() {
	code, err := qr.New(addresses[index]+"|"+base64.StdEncoding.EncodeToString(secret), qr.Medium)
	if err != nil {
		return
	}
	matrix := code.Bitmap()
	step := px(192) / int32(len(matrix))
	size := step * int32(len(matrix))
	left, top := px(412)-size/2, px(194)-size/2
	c.box(312, 94, 200, 200, 12, white)
	c.fill(0)
	for y, row := range matrix {
		for x, on := range row {
			if on {
				a, b := left+int32(x)*step, top+int32(y)*step
				win.Rectangle_(c.dc, a, b, a+step+1, b+step+1)
			}
		}
	}
}

func draw(h win.HWND) {
	var ps win.PAINTSTRUCT
	dest := win.BeginPaint(h, &ps)
	defer win.EndPaint(h, &ps)
	dc := win.CreateCompatibleDC(dest)
	defer win.DeleteDC(dc)
	bmp := win.CreateCompatibleBitmap(dest, px(viewWidth), px(viewHeight))
	defer win.DeleteObject(win.HGDIOBJ(bmp))
	old := win.SelectObject(dc, win.HGDIOBJ(bmp))
	defer win.SelectObject(dc, old)
	c := canvas{dc}
	c.box(0, 0, viewWidth, viewHeight, 0, white)
	win.DrawIconEx(dc, px(24), px(19), brand, px(44), px(44), 0, 0, win.DI_NORMAL)
	c.text(80, 16, 310, 28, 20, 700, ink, tr("声键", "Vibe Key Mobile"), 0)
	c.text(80, 44, 310, 23, 13, 400, muted, tr("Vibe Key Mobile  /  Windows 接收端", "Windows receiver"), 0)
	status := tr("等待连接", "Listening")
	title := tr("连接你的手机", "Pair your phone")
	detail := tr("手机和电脑连上同一 Wi-Fi。\n在手机上点「配对电脑」扫码。", "Join the same Wi-Fi. Open Vibe Key Mobile on your phone and tap Pair computer.")
	fg, bg := accent, panel
	switch {
	case paused:
		status, title = tr("已暂停", "Paused"), tr("接收已暂停", "Input paused")
		detail = tr("配对信息已保留。恢复接收后，手机可继续发送文字和快捷键。", "Your pairings are saved. Resume input to receive text and shortcuts again.")
		fg, bg = caution, 0xfff1d7
	case len(addresses) == 0:
		status, title = tr("无局域网", "Offline"), tr("连接局域网", "Join a network")
		detail = tr("未找到可用的局域网地址。连接 Wi-Fi 或网线后，点击「刷新网络」。", "No private IPv4 address found. Connect to Wi-Fi or Ethernet, then refresh.")
		fg, bg = caution, 0xfff1d7
	case show:
		title = tr("扫码配对", "Scan to pair")
		detail = tr("打开手机上的声键扫码。\n配对码将在 60 秒后隐藏，请勿分享。", "Scan with the app. Keep this code private. It hides automatically after 60 seconds.")
	case online:
		fg, bg = success, 0xe2f7ef
		status, title = tr("手机在线", "Connected"), tr("开始语音输入", "Ready to dictate")
		detail = tr("在电脑上点一下输入框，在手机上按住说话。松开后检查文字，再点发送。", "Focus a text field on this PC. Hold to talk on your phone, then review the text before sending.")
	}
	c.box(396, 23, 132, 36, 18, bg)
	c.box(410, 37, 9, 9, 5, fg)
	c.text(421, 23, 98, 36, 14, 600, fg, status, centered)
	c.box(24, 82, 504, 224, 18, panel)
	c.text(48, 107, 260, 42, 25, 700, ink, title, win.DT_SINGLELINE)
	c.text(48, 154, 250, 80, 15, 400, muted, detail, win.DT_WORDBREAK)
	if show {
		c.pairingCode()
	} else {
		c.illustration()
	}
	ip := tr("暂无地址", "Not available")
	if len(addresses) > 0 {
		ip = addresses[index]
	}
	c.text(28, 320, 300, 22, 13, 400, muted, tr("本机局域网地址", "Local IPv4 address"), 0)
	c.text(28, 340, 300, 30, 18, 600, ink, ip, 0)
	c.box(24, 376, 504, 1, 0, border)
	c.modelRow()
	c.box(24, 456, 504, 1, 0, border)
	hint := tr("关闭窗口后仍在托盘运行。右键托盘图标可退出。", "Close to keep running in the tray. Right-click the tray icon to quit.")
	if !trayReady {
		hint = tr("托盘暂不可用，请保留此窗口。", "Tray unavailable. Keep this window open.")
	}
	c.text(16, 522, 520, 30, 13, 400, muted, hint, centered)
	win.BitBlt(dest, 0, 0, px(viewWidth), px(viewHeight), dc, 0, 0, win.SRCCOPY)
}

// Keep text and button actions in sync with the last painted model state.
var displayedModel modelSource
var modelState string
var modelPercent int

func (c canvas) modelRow() {
	title := "Whisper " + displayedModel.name
	desc, color := tr("选择离线模型 · 148 MB 或 574 MB", "Choose a model · 148 MB or 574 MB"), muted
	switch modelState {
	case "absent", "":
		title = "Whisper Base / Large V3 Turbo"
	case "checking":
		desc = tr("正在校验模型…", "Verifying model…")
	case "downloading":
		desc = tr("正在下载 ", "Downloading ") + strconv.Itoa(modelPercent) + "%  /  " + displayedModel.sizeLabel()
		c.box(28, 444, 264, 4, 2, border)
		if modelPercent > 0 {
			c.box(28, 444, 264*int32(modelPercent)/100, 4, 2, accent)
		}
	case "ready":
		color = success
		desc = tr("已就绪 · 可在手机上选择电脑转写", "Ready · Select Whisper on your phone")
	case "busy":
		color = accent
		desc = tr("正在本机转写语音…", "Transcribing on this PC…")
	case "failed":
		color = danger
		switch speech.failureReason() {
		case "network":
			desc = tr("连接失败，请换源或试用 HF-Mirror", "Connection failed. Try HF-Mirror.")
		case "checksum":
			desc = tr("校验失败，请切换下载源", "Verification failed. Switch sources.")
		case "load":
			desc = tr("加载失败，请检查可用内存", "Load failed. Check available memory.")
		case "disk":
			desc = tr("请检查磁盘空间和写入权限", "Check disk space and permissions.")
		default:
			desc = tr("下载或校验失败，请检查网络与磁盘", "Check the network and disk space.")
		}
	}
	c.text(28, 389, 316, 26, 17, 600, ink, title, win.DT_SINGLELINE)
	c.text(28, 416, 278, 24, 13, 400, color, desc, win.DT_SINGLELINE|win.DT_END_ELLIPSIS)
}

func buttonLabel(id int) string {
	switch id {
	case 1:
		if show {
			return tr("隐藏二维码", "Hide code")
		}
		if online {
			return tr("配对其他手机", "Pair another phone")
		}
		return tr("显示配对码", "Show QR code")
	case 2:
		if paused {
			return tr("恢复接收", "Resume input")
		}
		return tr("暂停接收", "Pause input")
	case 3:
		return tr("撤销所有配对", "Revoke all pairings")
	case 5:
		switch modelState {
		case "downloading":
			return tr("取消下载", "Cancel download")
		case "checking":
			return tr("校验中…", "Verifying…")
		case "busy":
			return tr("转写中…", "Transcribing…")
		case "ready":
			return tr("管理模型…", "Manage models…")
		case "failed":
			return tr("重试或切换模型…", "Retry or switch…")
		default:
			return tr("选择模型…", "Choose model…")
		}
	case 4:
		if len(addresses) < 2 {
			return tr("刷新网络", "Refresh network")
		}
		return tr("切换网络", "Switch network")
	}
	return ""
}

var hover win.HWND
var originalButtonProc uintptr

func buttonProc(h win.HWND, m uint32, w, l uintptr) uintptr {
	switch m {
	case win.WM_MOUSEMOVE:
		if hover != h {
			hover = h
			t := win.TRACKMOUSEEVENT{DwFlags: win.TME_LEAVE, HwndTrack: h}
			t.CbSize = uint32(unsafe.Sizeof(t))
			win.TrackMouseEvent(&t)
			win.InvalidateRect(h, nil, false)
		}
	case win.WM_MOUSELEAVE:
		if hover == h {
			hover = 0
		}
		win.InvalidateRect(h, nil, false)
	}
	return win.CallWindowProc(originalButtonProc, h, m, w, l)
}

func createButtons(h win.HWND, inst win.HINSTANCE) {
	cb := syscall.NewCallback(buttonProc)
	for _, layout := range [][4]int32{{1, 48, 238, 206}, {4, 354, 322, 174}, {5, 310, 394, 218}, {2, 24, 470, 246}, {3, 282, 470, 246}} {
		id, x, y, width := layout[0], layout[1], layout[2], layout[3]
		b := win.CreateWindowEx(0, ptr("BUTTON"), ptr(buttonLabel(int(id))), win.WS_CHILD|win.WS_VISIBLE|win.WS_TABSTOP|win.BS_OWNERDRAW, px(x), px(y), px(width), px(44), h, win.HMENU(id), inst, nil)
		if b == 0 {
			continue
		}
		buttons[int(id)] = b
		originalButtonProc = win.SetWindowLongPtr(b, win.GWLP_WNDPROC, cb)
	}
}

func drawButton(item *win.DRAWITEMSTRUCT) {
	c := canvas{item.HDC}
	saved := win.SaveDC(c.dc)
	defer win.RestoreDC(c.dc, saved)
	id := int(item.CtlID)
	width := (item.RcItem.Right*96 + dpi/2) / dpi
	outer, bg, fg, line := white, white, ink, 0xb7c5df
	if id == 1 {
		outer, bg, fg, line = panel, accent, white, accent
	}
	if id == 3 {
		fg = danger
	}
	if id == 4 || id == 5 {
		fg = accent
	}
	if item.ItemState&win.ODS_DISABLED != 0 || !win.IsWindowEnabled(item.HwndItem) {
		bg, fg, line = 0xdfe5f1, muted, 0xdfe5f1
	} else if item.ItemState&win.ODS_SELECTED != 0 {
		bg = border
		if id == 1 {
			bg = ink
		}
	} else if hover == item.HwndItem {
		bg = panel
		if id == 1 {
			bg = 0x1d3b9d
		}
		if id == 3 {
			bg = 0xffeeee
		}
	}
	c.box(0, 0, width, 44, 0, outer)
	c.box(0, 0, width, 44, 10, line)
	c.box(1, 1, width-2, 42, 9, bg)
	if item.ItemState&win.ODS_FOCUS != 0 {
		c.box(3, 3, width-6, 38, 8, fg)
		c.box(5, 5, width-10, 34, 6, bg)
	}
	c.text(8, 0, width-16, 44, 15, 600, fg, buttonLabel(id), centered)
}
