package main

import (
	"crypto/aes"
	"crypto/cipher"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"io"
	"net"
	"testing"
)

func TestExchange(t *testing.T) {
	for _, bad := range []bool{false, true} {
		a, b := net.Pipe()
		key := random(32)
		go exchange(a, key, func(m message) message {
			if bad || m["value"] != "声键" {
				t.Error("unexpected dispatch")
			}
			return message{"app": "Code"}
		})
		block, _ := aes.NewCipher(key)
		box, _ := cipher.NewGCM(block)
		n := make([]byte, 32)
		io.ReadFull(b, n)
		iv := random(12)
		body := box.Seal(iv, iv, []byte(`{"op":"text","value":"声键"}`), append(n, 0))
		if bad {
			body[15] ^= 1
		}
		binary.Write(b, binary.BigEndian, uint32(len(body)))
		b.Write(body)
		var size uint32
		err := binary.Read(b, binary.BigEndian, &size)
		if bad {
			if err == nil {
				t.Fatal("accepted invalid tag")
			}
			b.Close()
			continue
		}
		if err != nil {
			t.Fatal(err)
		}
		out := make([]byte, size)
		io.ReadFull(b, out)
		b.Close()
		p, e := box.Open(nil, out[:12], out[12:], append(n, 1))
		if e != nil || string(p) != `{"app":"Code"}` {
			t.Fatal(e, string(p))
		}
	}
}

func TestMobileLanguage(t *testing.T) {
	for _, tc := range []struct {
		lang           string
		desktopChinese bool
		want           string
	}{
		{"en", true, "English"}, {"zh", false, "中文"}, {"zh-Hant", false, "中文"}, {"", true, "中文"}, {"", false, "English"},
	} {
		if got := localize(tc.lang, tc.desktopChinese, "中文", "English"); got != tc.want {
			t.Errorf("language %q on Chinese=%v: %q", tc.lang, tc.desktopChinese, got)
		}
	}
}

// Exercise a full two-minute request across the same encrypted framing used
// by mobile clients. No speech model is needed for this transport test.
func TestAudioFrame(t *testing.T) {
	a, b := net.Pipe()
	defer b.Close()
	key := random(32)
	pcm := base64.StdEncoding.EncodeToString(make([]byte, maxPCM))
	go exchange(a, key, func(r message) message {
		if r["value"] != pcm || r["speechLang"] != "zh" {
			t.Error("invalid audio request")
		}
		return message{"text": "测试"}
	})
	block, _ := aes.NewCipher(key)
	box, _ := cipher.NewGCM(block)
	challenge := make([]byte, 32)
	if _, err := io.ReadFull(b, challenge); err != nil {
		t.Fatal(err)
	}
	iv := random(12)
	request, _ := json.Marshal(message{"op": "audio", "value": pcm, "speechLang": "zh"})
	frame := box.Seal(iv, iv, request, append(challenge, 0))
	if err := binary.Write(b, binary.BigEndian, uint32(len(frame))); err != nil {
		t.Fatal(err)
	}
	if _, err := b.Write(frame); err != nil {
		t.Fatal(err)
	}
	var n uint32
	if err := binary.Read(b, binary.BigEndian, &n); err != nil {
		t.Fatal(err)
	}
	response := make([]byte, n)
	if _, err := io.ReadFull(b, response); err != nil {
		t.Fatal(err)
	}
	plain, err := box.Open(nil, response[:12], response[12:], append(challenge, 1))
	if err != nil || string(plain) != `{"text":"测试"}` {
		t.Fatal(err, string(plain))
	}
}
