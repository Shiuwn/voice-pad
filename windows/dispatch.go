package main

import (
	"encoding/hex"
	"strings"
	"time"
)

type focus struct {
	window, field uintptr
	pid           uint32
	app           string
}

type target struct {
	f     focus
	until time.Time
}

var targets = map[string]target{}

func dispatch(r message, f focus, fail func(string, string) message, send func(focus, string, bool) bool) message {
	reply := message{"app": f.app}
	if r["target"] != "" && r["target"] != f.app {
		if r["op"] == "text" {
			delete(targets, r["token"])
		}
		return fail("应用已变化", "App changed")
	}
	for id, t := range targets {
		if time.Now().After(t.until) {
			delete(targets, id)
		}
	}
	v := r["value"]
	switch r["op"] {
	case "begin":
		id := hex.EncodeToString(random(16))
		targets[id] = target{f, time.Now().Add(180 * time.Second)}
		reply["token"] = id
	case "key":
		if !send(f, v, false) {
			return fail("快捷键失败", "Shortcut failed")
		}
	case "text":
		if id, exists := r["token"]; exists {
			t, found := targets[id]
			delete(targets, id)
			if !found || t.f != f {
				return fail("焦点已变化，请手动填入", "Focus changed. Insert manually.")
			}
		}
		if len(v) > 16000 || strings.TrimSpace(v) == "" || !send(f, v, true) {
			return fail("请检查光标及权限", "Check focus and permissions")
		}
	default:
		return fail("请用手机识别并手动发送", "Use phone dictation and manual send")
	}
	return reply
}
