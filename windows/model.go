package main

import (
	"context"
	"crypto/sha256"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
	"unicode"
	"unicode/utf8"
)

const (
	maxPCM        = 16000 * 2 * 120
	modelRepo     = "/ggerganov/whisper.cpp/resolve/main/"
	selectionFile = "whisper-model.txt"
)

type modelSource struct {
	name, fileName, url, digest string
	size                        int64
}

func (m modelSource) mirror() string    { return "https://hf-mirror.com" + modelRepo + m.fileName }
func (m modelSource) sizeLabel() string { return fmt.Sprintf("%.0f MB", float64(m.size)/1e6) }

var baseModel = modelSource{
	name:     "Base",
	fileName: "ggml-base.bin",
	url:      "https://huggingface.co" + modelRepo + "ggml-base.bin",
	digest:   "60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe",
	size:     147951465,
}

var turboModel = modelSource{
	name:     "Large V3 Turbo · Q5_0",
	fileName: "ggml-large-v3-turbo-q5_0.bin",
	url:      "https://huggingface.co" + modelRepo + "ggml-large-v3-turbo-q5_0.bin",
	digest:   "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2",
	size:     574041195,
}

type inference func(context.Context, string, string, string, []byte) (string, error)

type modelManager struct {
	mu         sync.Mutex
	work       sync.WaitGroup
	dir        string
	source     modelSource
	file       string
	run        inference
	notify     func()
	state      string
	failure    string
	failureErr error
	percent    int
	stop       context.CancelFunc
	closed     bool
}

func (s *modelManager) failureReason() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.failure
}

func (s *modelManager) status() (string, int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.state, s.percent
}

// Called with the model lock held. The notifier only posts a window message.
func (s *modelManager) set(state string, percent int) {
	if state == s.state && percent == s.percent {
		return
	}
	s.state, s.percent = state, percent
	if !s.closed && s.notify != nil {
		s.notify()
	}
}

func (s *modelManager) installed(m modelSource) bool {
	info, err := os.Stat(filepath.Join(s.dir, m.fileName))
	return err == nil && info.Mode().IsRegular()
}

func (s *modelManager) init(dir string, notify func()) {
	s.dir, s.notify, s.state = dir, notify, "absent"
	// Resolve only known names. Startup never follows a path from preferences
	// or fetches weights, including when the selected file was deleted.
	if s.source == baseModel && s.installed(turboModel) {
		pref, _ := os.ReadFile(filepath.Join(dir, selectionFile))
		if string(pref) == turboModel.fileName || !s.installed(baseModel) {
			s.source = turboModel
		}
	}
	s.file = filepath.Join(dir, s.source.fileName)
	if s.installed(s.source) {
		s.selectModel(s.source, "")
	}
}

func (s *modelManager) currentModel() modelSource {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.source
}

// A local selection always runs the same checksum and native load checks.
// Only the explicit source menu supplies a nonempty download URL.
func (s *modelManager) selectModel(model modelSource, url string) {
	s.install(model, url, "", false)
}

func (s *modelManager) install(model modelSource, url, localFile string, direct bool) {
	staged := url != "" || localFile != ""
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.closed || (s.state != "absent" && s.state != "failed" && s.state != "ready") {
		return
	}
	s.source = model
	s.file = filepath.Join(s.dir, model.fileName)
	ctx, cancel := context.WithTimeout(context.Background(), 45*time.Minute)
	s.stop = cancel
	s.failure = ""
	s.failureErr = nil
	if url != "" {
		s.set("downloading", 0)
	} else {
		s.set("checking", 0)
	}
	s.work.Add(1)
	go func() {
		defer s.work.Done()
		defer cancel()
		file := s.file
		var err error
		if staged {
			// A unique staging path also keeps imports safe when the
			// selected file lives inside the application's model folder.
			var tmp *os.File
			tmp, err = os.CreateTemp(s.dir, model.fileName+"-*.part")
			if err == nil {
				file = tmp.Name()
				defer os.Remove(file)
				err = tmp.Close()
			}
		}
		reason := "disk"
		if err == nil && localFile != "" {
			err = model.copyLocal(localFile, file)
		} else if err == nil && staged {
			reason = "network"
			err = s.fetch(ctx, url, file, direct)
		}
		if err == nil && ctx.Err() == nil {
			s.mu.Lock()
			s.set("checking", 100)
			s.mu.Unlock()
			reason = "checksum"
			if err = model.verify(file); err == nil {
				reason = "load"
				check, done := context.WithTimeout(ctx, 60*time.Second)
				_, err = s.run(check, file, "check", "", nil)
				done()
			}
		}
		s.mu.Lock()
		defer s.mu.Unlock()
		s.stop = nil
		if ctx.Err() == context.Canceled {
			s.set("absent", 0)
			return
		}
		if err == nil {
			err = ctx.Err()
		}
		if err == nil && staged {
			reason = "disk"
			err = os.Rename(file, s.file)
		}
		if err != nil {
			var pathError *os.PathError
			if errors.As(err, &pathError) {
				reason = "disk"
			}
			s.failure = reason
			s.failureErr = err
			s.set("failed", 0)
		} else {
			// A read-only preference must not invalidate a working model.
			_ = os.WriteFile(filepath.Join(s.dir, selectionFile), []byte(model.fileName), 0600)
			s.set("ready", 100)
		}
	}()
}

// Only the staging copy is verified or removed. Never rename a user file.
func (source modelSource) copyLocal(input, stage string) error {
	f, err := os.Open(input)
	if err != nil {
		return err
	}
	defer f.Close()
	if info, err := f.Stat(); err != nil || !info.Mode().IsRegular() {
		return errors.New("unexpected model file")
	}
	out, err := os.OpenFile(stage, os.O_WRONLY|os.O_TRUNC|os.O_CREATE, 0600)
	if err != nil {
		return err
	}
	_, err = io.Copy(out, io.LimitReader(f, source.size+1))
	if e := out.Close(); err == nil {
		err = e
	}
	return err
}

func (source modelSource) verify(file string) error {
	f, err := os.Open(file)
	if err != nil {
		return err
	}
	defer f.Close()
	hash := sha256.New()
	n, err := io.Copy(hash, io.LimitReader(f, source.size+1))
	if err != nil {
		return err
	}
	if n != source.size || fmt.Sprintf("%x", hash.Sum(nil)) != source.digest {
		return errors.New("invalid model checksum")
	}
	return nil
}

// The public mirror can throttle a single long transfer. Fetch bounded
// ranges, falling back to a normal stream when the first request returns 200.
func (s *modelManager) fetch(ctx context.Context, url, file string, direct bool) error {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	transport := http.DefaultTransport.(*http.Transport).Clone()
	if direct {
		transport.Proxy = nil
	} else {
		configureModelTransport(transport)
	}
	transport.ResponseHeaderTimeout = 30 * time.Second
	defer transport.CloseIdleConnections()
	client := http.Client{Transport: transport, CheckRedirect: func(req *http.Request, via []*http.Request) error {
		if len(via) > 6 || req.URL.Scheme != "https" {
			return errors.New("invalid model redirect")
		}
		return nil
	}}
	f, err := os.OpenFile(file, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0600)
	if err != nil {
		return err
	}
	defer f.Close()
	const partSize int64 = 4000000
	total := s.source.size
	var received int64
	attempt := func(start int64, credited *int64) (int64, error) {
		ctx, stop := context.WithCancel(ctx)
		defer stop()
		offset := start
		end := start + partSize
		if end > total {
			end = total
		}
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
		if err != nil {
			return 0, err
		}
		if total > partSize {
			// Resume an interrupted range at the last complete block.
			// If the server only supports whole files, retry from zero.
			if *credited < end {
				offset = *credited
			}
			req.Header.Set("Range", fmt.Sprintf("bytes=%d-%d", offset, end-1))
		}
		res, err := client.Do(req)
		if err != nil {
			return 0, err
		}
		defer res.Body.Close()
		switch {
		case start == 0 && res.StatusCode == http.StatusOK:
			offset = 0
			end = total
		case res.StatusCode == http.StatusPartialContent && res.Header.Get("Content-Range") == fmt.Sprintf("bytes %d-%d/%d", offset, end-1, total):
			timer := time.AfterFunc(90*time.Second, stop)
			defer timer.Stop()
		default:
			return 0, fmt.Errorf("unexpected model range (HTTP %d)", res.StatusCode)
		}
		if res.ContentLength >= 0 && res.ContentLength != end-offset {
			return 0, errors.New("unexpected model length")
		}
		dst := io.NewOffsetWriter(f, offset)
		for offset < end {
			count := int64(256 * 1024)
			if count > end-offset {
				count = end - offset
			}
			if _, err := io.CopyN(dst, res.Body, count); err != nil {
				return 0, err
			}
			offset += count
			s.mu.Lock()
			// Retrying an incomplete part overwrites the same file range.
			if offset > *credited {
				received += offset - *credited
				*credited = offset
			}
			s.set("downloading", int(received*100/total))
			s.mu.Unlock()
		}
		return end, nil
	}
	part := func(offset int64) (int64, error) {
		credited := offset
		for i := 0; ; i++ {
			end, err := attempt(offset, &credited)
			if err == nil || i == 4 || ctx.Err() != nil {
				return end, err
			}
			select {
			case <-ctx.Done():
				return 0, ctx.Err()
			case <-time.After(time.Second << i):
			}
		}
	}
	next, err := part(0)
	if err != nil {
		return err
	}
	const workers = 6
	results := make(chan error, workers)
	for i := int64(0); i < workers; i++ {
		go func(start int64) {
			for offset := start; offset < total; offset += partSize * workers {
				if _, err := part(offset); err != nil {
					results <- err
					return
				}
			}
			results <- nil
		}(next + i*partSize)
	}
	for i := 0; i < workers; i++ {
		if e := <-results; e != nil && err == nil {
			err = e
			cancel()
		}
	}
	if err != nil {
		return err
	}
	return f.Close()
}

func (s *modelManager) cancel() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.state == "downloading" && s.stop != nil {
		s.stop()
	}
}
func (s *modelManager) close() {
	s.mu.Lock()
	s.closed = true
	if s.stop != nil {
		s.stop()
	}
	s.mu.Unlock()
	s.work.Wait()
}
func (s *modelManager) remove() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.state != "ready" {
		return errors.New("model not idle")
	}
	if err := os.Remove(s.file); err != nil && !os.IsNotExist(err) {
		return err
	}
	s.set("absent", 0)
	return nil
}

func (s *modelManager) capabilities(app string) message {
	state, _ := s.status()
	ready := "0"
	if state == "ready" || state == "busy" {
		ready = "1"
	}
	return message{"app": app, "platform": "windows", "submit": "0", "whisper": ready, "whisperEngine": "whisper.cpp"}
}

// Ignore malformed hints from older or third-party clients. Never inject
// special tokens or try to "correct" the decoded transcript with replacements.
func vocabularyHint(terms string) string {
	if len(terms) > 200 || !utf8.ValidString(terms) || strings.Contains(terms, "<|") || strings.ContainsAny(terms, "\u2028\u2029") || strings.IndexFunc(terms, unicode.IsControl) >= 0 {
		return ""
	}
	return strings.TrimSpace(terms)
}

func (s *modelManager) transcribe(r message, fail func(string, string) message) message {
	value := r["value"]
	invalid := func() message { return fail("录音长度或格式无效", "Invalid recording length or format") }
	if len(value) > base64.StdEncoding.EncodedLen(maxPCM) {
		return invalid()
	}
	pcm, err := base64.StdEncoding.DecodeString(value)
	if err != nil || len(pcm) < 3200 || len(pcm)%2 != 0 || len(pcm) > maxPCM {
		return invalid()
	}
	audible := false
	for i := 0; i < len(pcm); i += 2 {
		sample := int16(binary.LittleEndian.Uint16(pcm[i:]))
		if sample > 98 || sample < -98 {
			audible = true
			break
		}
	}
	if !audible {
		return fail("未检测到语音", "No speech detected")
	}
	s.mu.Lock()
	if s.state == "busy" {
		s.mu.Unlock()
		return fail("正在转写另一段录音", "Already transcribing another recording")
	}
	if s.closed || s.state != "ready" {
		s.mu.Unlock()
		return fail("请先在 Windows 声键选择并下载 Whisper 模型", "Choose and download a Whisper model on Windows first")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 215*time.Second)
	s.stop = cancel
	s.set("busy", 100)
	s.work.Add(1)
	s.mu.Unlock()
	defer s.work.Done()
	defer cancel()
	defer func() { s.mu.Lock(); s.stop = nil; s.set("ready", 100); s.mu.Unlock() }()
	lang := r["speechLang"]
	if lang != "zh" && lang != "en" {
		lang = localize(r["lang"], true, "zh", "en")
	}
	text, err := s.run(ctx, s.file, lang, vocabularyHint(r["vocabulary"]), pcm)
	if ctx.Err() != nil {
		return fail("转写中断或超时，请缩短录音", "Transcription interrupted or timed out. Try a shorter recording.")
	}
	if err != nil {
		return fail("本机转写失败，请检查模型或切回手机听写", "Transcription failed. Check the model or use phone dictation.")
	}
	text = strings.TrimSpace(text)
	if text == "" || len(text) > 16000 || !utf8.ValidString(text) {
		return fail("未识别到有效文字", "No valid transcript")
	}
	return message{"text": text}
}
