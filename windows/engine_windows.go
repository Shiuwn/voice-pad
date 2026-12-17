package main

import (
	"bytes"
	"context"
	_ "embed"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"unsafe"

	"golang.org/x/sys/cpu"
)

// The two worker variants are compiled from pinned source during packaging.
// No executable code is downloaded by the app.
//
//go:embed native/worker.exe
var baseline []byte

//go:embed native/worker-avx.exe
var accelerated []byte

//go:embed native/LICENSE-whisper.cpp
var whisperLicense []byte

var speech = modelManager{source: baseModel, run: runWhisper}

func runWhisper(ctx context.Context, file, lang, vocabulary string, pcm []byte) (string, error) {
	// Isolate the native decoder from the receiver and reclaim its memory
	// when the utterance ends. Only model weights and executables touch disk.
	dir, err := os.MkdirTemp(filepath.Dir(file), "engine-")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(dir)
	worker := filepath.Join(dir, "whisper.exe")
	run := func(binary []byte) (string, error) {
		if err := os.WriteFile(worker, binary, 0700); err != nil {
			return "", err
		}
		cmd := exec.CommandContext(ctx, worker, file, lang)
		cmd.Dir = dir
		cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: 0x08000000}
		// Keep personal terms out of the process command line and filesystem.
		if lang != "check" {
			cmd.Stdin = io.MultiReader(bytes.NewReader([]byte{byte(len(vocabulary))}), strings.NewReader(vocabulary), bytes.NewReader(pcm))
		}
		var out bytes.Buffer
		cmd.Stdout = &out
		err := cmd.Run()
		return out.String(), err
	}
	if lang == "check" {
		if err := os.WriteFile(filepath.Join(filepath.Dir(file), "Whisper-LICENSE.txt"), whisperLicense, 0600); err != nil {
			return "", err
		}
	}
	if cpu.X86.HasAVX2 && cpu.X86.HasFMA {
		text, err := run(accelerated)
		if err == nil || ctx.Err() != nil {
			return text, err
		}
	}
	return run(baseline)
}

// Whisper may mix simplified and traditional characters within one sentence.
// Keep the transcript in the phone's selected Chinese script.
func chineseScript(text, locale string) string {
	src, err := syscall.UTF16FromString(text)
	if err != nil {
		return text
	}
	flag := uintptr(0x02000000) // LCMAP_SIMPLIFIED_CHINESE
	if locale == "zh-Hant" {
		flag = 0x04000000
	}
	dst := make([]uint16, len(src)*2)
	n, _, _ := syscall.NewLazyDLL("kernel32.dll").NewProc("LCMapStringW").Call(
		0x0804, flag, uintptr(unsafe.Pointer(&src[0])), uintptr(len(src)), uintptr(unsafe.Pointer(&dst[0])), uintptr(len(dst)))
	if n == 0 {
		return text
	}
	return syscall.UTF16ToString(dst[:n])
}
