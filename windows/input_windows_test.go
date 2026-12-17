package main

import (
	"bytes"
	"github.com/lxn/win"

	"testing"
	"unsafe"
)

func TestInputWidth(t *testing.T) {
	if unsafe.Sizeof(uintptr(0)) == 4 && unsafe.Sizeof(win.KEYBD_INPUT{}) != 28 {
		t.Fatal("INPUT width")
	}
}
func TestPairStorage(t *testing.T) {
	b := random(32)
	c, err := protect(b, true)
	if err != nil || bytes.Equal(b, c) {
		t.Fatal(err)
	}
	d, err := protect(c, false)
	if err != nil || !bytes.Equal(b, d) {
		t.Fatal(err)
	}
}

func TestPhoneFeedbackLanguage(t *testing.T) {
	previous := uiLanguage
	defer func() { uiLanguage = previous }()
	uiLanguage = "fr"
	for _, tc := range []struct{ tag, want string }{
		{"", "Saisie suspendue ou association supprimée"},
		{"es-MX", "Entrada pausada o vínculo eliminado"},
		{"pt-BR", "Entrada pausada ou vínculo removido"},
		{"zh-Hant", "接收已暫停或配對已撤銷"},
		{"en", "Paused or revoked"},
	} {
		got := handle(nil, message{"lang": tc.tag})["error"]
		if got != tc.want {
			t.Errorf("%s: %s", tc.tag, got)
		}
	}
}
