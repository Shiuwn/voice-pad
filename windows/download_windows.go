package main

import (
	"net/http"
	"net/url"
	"os"
	"strings"
	"syscall"
	"unicode/utf16"
	"unsafe"

	"github.com/lxn/win"
	"golang.org/x/sys/windows/registry"
)

// Go's default HTTP transport reads environment variables only. Check the
// current user's manual Windows proxy for each new model download as well.
func hasManualProxy() bool {
	transport := &http.Transport{}
	configureModelTransport(transport)
	return transport.Proxy != nil
}
func configureModelTransport(t *http.Transport) {
	if os.Getenv("HTTPS_PROXY") != "" || os.Getenv("https_proxy") != "" {
		return
	}
	key, err := registry.OpenKey(registry.CURRENT_USER, `Software\Microsoft\Windows\CurrentVersion\Internet Settings`, registry.QUERY_VALUE)
	if err != nil {
		return
	}
	defer key.Close()
	enabled, _, _ := key.GetIntegerValue("ProxyEnable")
	if enabled == 0 {
		return
	}
	server, _, _ := key.GetStringValue("ProxyServer")
	bypass, _, _ := key.GetStringValue("ProxyOverride")
	proxy := httpsProxy(server)
	if proxy == nil {
		return
	}
	t.Proxy = func(r *http.Request) (*url.URL, error) {
		if r.URL.Scheme != "https" || bypassProxy(r.URL.Hostname(), bypass+";"+os.Getenv("NO_PROXY")+";"+os.Getenv("no_proxy")) {
			return http.ProxyFromEnvironment(r)
		}
		return proxy, nil
	}
}

func httpsProxy(setting string) *url.URL {
	for _, value := range strings.Split(setting, ";") {
		value = strings.TrimSpace(value)
		if scheme, addr, ok := strings.Cut(value, "="); ok {
			if !strings.EqualFold(strings.TrimSpace(scheme), "https") {
				continue
			}
			value = strings.TrimSpace(addr)
		}
		if !strings.Contains(value, "://") {
			value = "http://" + value
		}
		u, err := url.Parse(value)
		if err == nil && u.Hostname() != "" && u.User == nil && u.Path == "" && (u.Scheme == "http" || u.Scheme == "https" || u.Scheme == "socks5") {
			return u
		}
	}
	return nil
}

func bypassProxy(host, rules string) bool {
	host = strings.ToLower(host)
	for _, v := range strings.FieldsFunc(strings.ToLower(rules), func(r rune) bool { return r == ';' || r == ',' }) {
		rule := strings.TrimSpace(v)
		if rule == "" {
			continue
		}
		if rule == "*" || rule == host || (rule == "<local>" && !strings.Contains(host, ".")) || (strings.HasPrefix(rule, "*.") && strings.HasSuffix(host, rule[1:])) || (strings.HasPrefix(rule, ".") && strings.HasSuffix(host, rule)) {
			return true
		}
	}
	return false
}

func importModel(h win.HWND, model modelSource) {
	var buf [32768]uint16
	filter := utf16.Encode([]rune(model.fileName + "\x00*.bin\x00\x00"))
	dialog := win.OPENFILENAME{
		HwndOwner: h, LpstrFile: &buf[0], NMaxFile: uint32(len(buf)), LpstrFilter: &filter[0],
		LpstrTitle: ptr("Whisper " + model.name + " · " + model.fileName),
		Flags:      win.OFN_FILEMUSTEXIST | win.OFN_PATHMUSTEXIST | win.OFN_NOCHANGEDIR | win.OFN_HIDEREADONLY,
	}
	dialog.LStructSize = uint32(unsafe.Sizeof(dialog))
	if win.GetOpenFileName(&dialog) {
		speech.install(model, "", syscall.UTF16ToString(buf[:]), false)
	}
}
