package main

import (
	"testing"
	"time"
)

func TestTargetBinding(t *testing.T) {
	editor := focus{1, 2, 3, "Code"}
	calls := 0
	request := func(f focus, r message) message {
		return dispatch(r, f, func(_, e string) message { return message{"error": e} }, func(dst focus, value string, text bool) bool {
			calls++
			return dst == editor && text && value == "你好"
		})
	}
	if status := new(modelManager).capabilities(editor.app); status["platform"] != "windows" || status["app"] != "Code" || status["submit"] != "0" || status["whisper"] != "0" {
		t.Fatal(status)
	}
	begin := func() message {
		token := request(editor, message{"op": "begin"})["token"]
		if token == "" {
			t.Fatal("no target token")
		}
		return message{"op": "text", "token": token, "value": "你好"}
	}
	reject := func(f focus, r message) {
		t.Helper()
		before := calls
		if request(f, r)["error"] == "" || calls != before {
			t.Fatalf("unexpected dispatch %v", r)
		}
	}
	r := begin()
	if request(editor, r)["app"] != "Code" || calls != 1 {
		t.Fatal("missing input")
	}
	reject(editor, r)
	changed := editor
	changed.field++
	r = begin()
	reject(changed, r)
	reject(editor, r)
	r = begin()
	targets[r["token"]] = target{editor, time.Now().Add(-time.Second)}
	reject(editor, r)
	reject(editor, message{"op": "submit", "value": "你好"})
	reject(editor, message{"op": "key", "target": "Other", "value": "Enter"})
}
