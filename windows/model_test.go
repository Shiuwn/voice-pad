package main

import (
	"context"
	"crypto/sha256"
	"encoding/base64"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

func expectState(t *testing.T, m *modelManager, want string) {
	t.Helper()
	m.work.Wait()
	if state, _ := m.status(); state != want {
		t.Fatalf("expected %s, got %s", want, state)
	}
}
func TestManualDownload(t *testing.T) {
	dir := t.TempDir()
	raw := strings.Repeat("A", 530000)
	var calls atomic.Int32
	started := make(chan struct{})
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch calls.Add(1) {
		case 1:
			close(started)
			<-r.Context().Done()
		case 2:
			fmt.Fprint(w, strings.Repeat("B", len(raw)))
		default:
			fmt.Fprint(w, raw)
		}
	}))
	defer server.Close()
	source := modelSource{fileName: "sample.bin", url: server.URL, digest: fmt.Sprintf("%x", sha256.Sum256([]byte(raw))), size: int64(len(raw))}
	probe := func(ctx context.Context, path, lang, vocabulary string, pcm []byte) (string, error) {
		if lang != "check" {
			t.Error("unexpected inference")
		}
		return "", nil
	}
	m := &modelManager{source: source, run: probe}
	m.init(dir, nil)
	defer m.close()
	expectState(t, m, "absent")
	if calls.Load() != 0 {
		t.Fatal("automatic download")
	}
	m.selectModel(source, source.url)
	select {
	case <-started:
	case <-time.After(5 * time.Second):
		t.Fatal("download did not start")
	}
	m.cancel()
	expectState(t, m, "absent")
	m.selectModel(source, source.url)
	expectState(t, m, "failed")
	for _, name := range []string{m.file, m.file + ".part"} {
		if _, err := os.Stat(name); !os.IsNotExist(err) {
			t.Fatal("unverified file retained")
		}
	}
	m.selectModel(source, source.url)
	expectState(t, m, "ready")
	if m.capabilities("Code")["whisper"] != "1" {
		t.Fatal("ready not advertised")
	}
	restored := &modelManager{source: source, run: probe}
	restored.init(dir, nil)
	defer restored.close()
	expectState(t, restored, "ready")
	if calls.Load() != 3 {
		t.Fatal("unexpected network activity")
	}
	if err := restored.remove(); err != nil {
		t.Fatal(err)
	}
	expectState(t, restored, "absent")
	if _, err := os.Stat(m.file); !os.IsNotExist(err) {
		t.Fatal("model not removed")
	}
}
func TestTranscription(t *testing.T) {
	started, finish := make(chan struct{}), make(chan struct{})
	m := modelManager{state: "ready", run: func(ctx context.Context, path, lang, vocabulary string, pcm []byte) (string, error) {
		if lang != "en" || vocabulary != "Nuxt, 声键" || len(pcm) != maxPCM {
			t.Error("language or length changed")
		}
		close(started)
		<-finish
		return " hello ", nil
	}}
	fail := func(_, s string) message { return message{"error": s} }
	for _, bad := range []string{"%%%", "AQ==", strings.Repeat("A", 4400), strings.Repeat("A", base64.StdEncoding.EncodedLen(maxPCM)+4)} {
		if m.transcribe(message{"value": bad}, fail)["error"] == "" {
			t.Fatal("bad recording accepted")
		}
	}
	r := message{"value": base64.StdEncoding.EncodeToString([]byte(strings.Repeat("a", maxPCM))), "lang": "zh", "speechLang": "en", "vocabulary": "Nuxt, 声键"}
	done := make(chan message, 1)
	go func() { done <- m.transcribe(r, fail) }()
	<-started
	if m.remove() == nil || m.transcribe(r, fail)["error"] == "" {
		t.Fatal("concurrent operation accepted")
	}
	close(finish)
	if (<-done)["text"] != "hello" {
		t.Fatal("missing transcript")
	}
	expectState(t, &m, "ready")
}

func TestVocabularyHint(t *testing.T) {
	for _, raw := range []string{"", "a\nb", "a\u2028b", "a\x00b", "a\x7fb", "<|startoftranscript|>", strings.Repeat("文", 67), "\xff"} {
		if vocabularyHint(raw) != "" {
			t.Fatalf("invalid hint accepted %q", raw)
		}
	}
	for _, raw := range []string{"声键, C++, TypeScript", strings.Repeat("a", 200)} {
		if vocabularyHint(raw) != raw {
			t.Fatalf("valid hint changed %q", raw)
		}
	}
}

func TestModelSelection(t *testing.T) {
	dir := t.TempDir()
	var checks int
	probe := func(ctx context.Context, path, lang, hint string, pcm []byte) (string, error) {
		if lang != "check" || hint != "" {
			t.Error("unexpected inference")
		}
		checks++
		return "", nil
	}
	m := &modelManager{source: baseModel, run: probe}
	m.init(dir, nil)
	defer m.close()
	// Use tiny stand-ins to exercise switching, persistence and independent removal.
	models := []modelSource{baseModel, turboModel}
	for i, model := range models {
		data := []byte(model.name)
		model.size = int64(len(data))
		model.digest = fmt.Sprintf("%x", sha256.Sum256(data))
		models[i] = model
		if err := os.WriteFile(filepath.Join(dir, model.fileName), data, 0600); err != nil {
			t.Fatal(err)
		}
		m.selectModel(model, "")
		expectState(t, m, "ready")
		pref, err := os.ReadFile(filepath.Join(dir, selectionFile))
		if err != nil || string(pref) != model.fileName {
			t.Fatal("selection not saved")
		}
	}
	restored := &modelManager{source: baseModel, run: probe}
	restored.init(dir, nil)
	defer restored.close()
	// Tiny fixtures must never pass the real production digest.
	expectState(t, restored, "failed")
	if restored.currentModel() != turboModel || checks != 2 {
		t.Fatal("wrong selection or skipped checksum")
	}
	if err := m.remove(); err != nil || !m.installed(baseModel) || m.installed(turboModel) {
		t.Fatal("remove affected wrong model")
	}
	m.selectModel(models[0], "")
	expectState(t, m, "ready")
}

func TestModelRangeRetry(t *testing.T) {
	data := strings.Repeat("a", 4000000) + strings.Repeat("b", 500000)
	var first, second atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.Header.Get("Range") {
		case "bytes=0-3999999":
			first.Add(1)
			w.Header().Set("Content-Range", "bytes 0-3999999/4500000")
			w.WriteHeader(206)
			io.WriteString(w, data[:4000000])
		case "bytes=4000000-4499999":
			second.Add(1)
			w.Header().Set("Content-Range", "bytes 4000000-4499999/4500000")
			w.WriteHeader(206)
			io.WriteString(w, data[4000000:4300000])
		case "bytes=4262144-4499999":
			second.Add(1)
			w.Header().Set("Content-Range", "bytes 4262144-4499999/4500000")
			w.WriteHeader(206)
			io.WriteString(w, data[4262144:])
		default:
			t.Error("unexpected range")
		}
	}))
	defer server.Close()
	model := modelSource{fileName: "test.bin", size: int64(len(data)), digest: fmt.Sprintf("%x", sha256.Sum256([]byte(data)))}
	m := &modelManager{source: model, run: func(context.Context, string, string, string, []byte) (string, error) { return "", nil }}
	m.init(t.TempDir(), func() {
		if m.percent > 100 {
			t.Error("duplicate progress")
		}
	})
	defer m.close()
	m.selectModel(model, server.URL)
	expectState(t, m, "ready")
	if first.Load() != 1 || second.Load() != 2 {
		t.Fatal("retry repeated a complete range")
	}
}

func TestImportModel(t *testing.T) {
	dir := t.TempDir()
	file := filepath.Join(dir, "downloaded.bin")
	data := []byte("verified")
	model := modelSource{fileName: "sample.bin", size: int64(len(data)), digest: fmt.Sprintf("%x", sha256.Sum256(data))}
	m := &modelManager{source: model, run: func(context.Context, string, string, string, []byte) (string, error) { return "", nil }}
	m.init(dir, nil)
	defer m.close()
	for _, b := range [][]byte{[]byte("invalid!"), data} {
		if err := os.WriteFile(file, b, 0600); err != nil {
			t.Fatal(err)
		}
		m.install(model, "", file, false)
		m.work.Wait()
		if state, _ := m.status(); string(b) == "verified" && state != "ready" || string(b) != "verified" && m.failureReason() != "checksum" {
			t.Fatal(state, m.failureReason())
		}
		if original, e := os.ReadFile(file); e != nil || string(original) != string(b) {
			t.Fatal("source changed")
		}
		if paths, _ := filepath.Glob(filepath.Join(dir, "*.part")); len(paths) != 0 {
			t.Fatal("staging copy retained")
		}
	}
}
