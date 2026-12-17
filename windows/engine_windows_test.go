package main

import (
	"encoding/base64"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// Opt in with a directory containing ggml-base.bin and 16 kHz mono jfk.pcm
// from the pinned whisper.cpp sample. No public network or desktop input.
func TestNativeWhisper(t *testing.T) {
	dir := os.Getenv("VIBE_TEST_WHISPER")
	if dir == "" {
		t.Skip("set VIBE_TEST_WHISPER to the fixture directory")
	}
	server := httptest.NewServer(http.FileServer(http.Dir(dir)))
	defer server.Close()
	testNativeModel(t, dir, server.URL, baseModel)
	if _, err := os.Stat(filepath.Join(dir, turboModel.fileName)); err == nil {
		testNativeModel(t, dir, server.URL, turboModel)
	}
}

func testNativeModel(t *testing.T, dir, endpoint string, model modelSource) {
	t.Helper()
	t.Log(model.name)
	m := &modelManager{source: model, run: runWhisper}
	m.source.url = endpoint + "/" + model.fileName
	if os.Getenv("VIBE_TEST_MIRROR") == "1" {
		m.source.url = model.mirror()
	}
	m.init(t.TempDir(), nil)
	defer m.close()
	m.install(m.source, m.source.url, "", os.Getenv("VIBE_TEST_MIRROR") == "1")
	m.work.Wait()
	if m.failureErr != nil {
		err := m.failureErr
		if u, ok := err.(*url.Error); ok {
			err = u.Err
		}
		t.Fatalf("%s: %v", m.failureReason(), err)
	}
	expectState(t, m, "ready")
	for _, sample := range []struct{ name, lang, contains string }{{"jfk", "en", "fellow Americans"}, {"zh", "zh", "代"}} {
		audio, err := os.ReadFile(filepath.Join(dir, sample.name+".pcm"))
		if os.IsNotExist(err) && sample.lang == "zh" {
			continue
		}
		if err != nil {
			t.Fatal(err)
		}
		terms := ""
		if sample.lang == "zh" {
			terms = "代码, 测试, Nuxt"
		}
		r := m.transcribe(message{"speechLang": sample.lang, "vocabulary": terms, "value": base64.StdEncoding.EncodeToString(audio)}, func(_, s string) message { return message{"error": s} })
		t.Log(r)
		if !strings.Contains(r["text"], sample.contains) {
			t.Fatal("unexpected transcript")
		}
	}
	if err := m.remove(); err != nil {
		t.Fatal(err)
	}
}

func TestChineseScript(t *testing.T) {
	if chineseScript("請運行所有測試 Ctrl+C", "zh") != "请运行所有测试 Ctrl+C" || chineseScript("测试", "zh-Hant") != "測試" {
		t.Error("unexpected script")
	}
}
