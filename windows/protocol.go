package main

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"encoding/binary"
	"encoding/json"
	"io"
	"net"
	"strings"
	"time"
)

type message map[string]string

func random(n int) []byte {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return b
}

// A fresh challenge binds both frames to this connection. Never retry an input.
func exchange(c net.Conn, key []byte, handle func(message) message) {
	defer c.Close()
	c.SetDeadline(time.Now().Add(10 * time.Second))
	block, err := aes.NewCipher(key)
	if err != nil {
		return
	}
	box, err := cipher.NewGCM(block)
	if err != nil {
		return
	}
	nonce := random(32)
	if _, err = c.Write(nonce); err != nil {
		return
	}
	var size uint32
	if binary.Read(c, binary.BigEndian, &size) != nil || size < 28 || size > 6000000 {
		return
	}
	data := make([]byte, size)
	if _, err = io.ReadFull(c, data); err != nil {
		return
	}
	plain, err := box.Open(nil, data[:12], data[12:], append(nonce, 0))
	var req message
	if err != nil || json.Unmarshal(plain, &req) != nil {
		return
	}
	// Phone clients can send up to two minutes of base64 PCM. Only an
	// authenticated audio request may extend the ordinary keyboard deadline.
	if req["op"] == "audio" {
		c.SetDeadline(time.Now().Add(230 * time.Second))
	} else if size > 128*1024 {
		return
	}
	reply, err := json.Marshal(handle(req))
	if err != nil {
		return
	}
	iv := random(12)
	data = box.Seal(iv, iv, reply, append(nonce, 1))
	if binary.Write(c, binary.BigEndian, uint32(len(data))) == nil {
		c.Write(data)
	}
}

func serve(l net.Listener, getKey func() []byte, handle func([]byte, message) message) {
	slots := make(chan struct{}, 16)
	for {
		conn, err := l.Accept()
		if err != nil {
			return
		}
		if peer, ok := conn.RemoteAddr().(*net.TCPAddr); !ok || (!peer.IP.IsPrivate() && !peer.IP.IsLoopback()) {
			conn.Close()
			continue
		}
		select {
		case slots <- struct{}{}:
			go func(c net.Conn) {
				defer func() { <-slots }()
				key := getKey()
				exchange(c, key, func(req message) message { return handle(key, req) })
			}(conn)
		default:
			conn.Close()
		}
	}
}

// Use the sender's language for mobile feedback. Older clients omit lang.
func localize(lang string, desktopChinese bool, chinese, english string) string {
	lang, _, _ = strings.Cut(lang, "-")
	if lang == "zh" || (lang != "en" && desktopChinese) {
		return chinese
	}
	return english
}
