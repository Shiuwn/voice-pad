package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestManualProxy(t *testing.T) {
	for raw, want := range map[string]string{
		"localhost:8080":                      "http://localhost:8080",
		"http=test:9999;https=127.0.0.1:8888": "http://127.0.0.1:8888",
		"http=localhost:8888":                 "", "": "", "https=socks5://localhost:8000": "socks5://localhost:8000",
	} {
		got := ""
		if u := httpsProxy(raw); u != nil {
			got = u.String()
		}
		if got != want {
			t.Errorf("%q got %q, expected %q", raw, got, want)
		}
	}
	if !bypassProxy("cdn.hf.co", "<local>;*.hf.co") || bypassProxy("hf-mirror.com", "<local>;*.hf.co") {
		t.Error("bypass misapplied")
	}
}

func TestBaseDownload(t *testing.T) {
	if os.Getenv("VIBE_TEST_BASE_DOWNLOAD") != "1" {
		t.Skip("set VIBE_TEST_BASE_DOWNLOAD=1 to fetch the complete Base model from Hugging Face")
	}
	m := &modelManager{source: baseModel, run: runWhisper}
	m.init(t.TempDir(), nil)
	defer m.close()
	m.selectModel(baseModel, baseModel.url)
	m.work.Wait()
	if state, _ := m.status(); state != "ready" {
		t.Fatalf("failed at %s", m.failureReason())
	}
}

// Verify actual native loading through the file-import path, independently of
// both the public network and the receiver's per-user installation.
func TestBaseImport(t *testing.T) {
	dir := os.Getenv("VIBE_TEST_WHISPER")
	if dir == "" {
		t.Skip("requires local Whisper fixtures")
	}
	file := filepath.Join(dir, baseModel.fileName)
	if _, err := os.Stat(file); os.IsNotExist(err) {
		t.Skip("missing Base file")
	}
	dest := t.TempDir()
	m := &modelManager{source: baseModel, run: runWhisper}
	m.init(dest, nil)
	defer m.close()
	m.install(baseModel, "", file, false)
	expectState(t, m, "ready")
	if err := baseModel.verify(file); err != nil {
		t.Fatal(err)
	}
	restored := &modelManager{source: baseModel, run: runWhisper}
	restored.init(dest, nil)
	defer restored.close()
	expectState(t, restored, "ready")
}
