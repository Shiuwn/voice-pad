package main

import (
	"go/ast"
	"go/parser"
	"go/token"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
)

func TestLocaleSelection(t *testing.T) {
	for _, tc := range []struct {
		id        uintptr
		tag, code string
	}{
		{0x804, "zh-CN", "zh"}, {0x404, "zh-Hant", "zh-Hant"}, {0xc04, "zh-HK", "zh-Hant"},
		{0x409, "en-US", "en"}, {0x411, "ja-JP", "ja"}, {0x412, "ko", "ko"}, {0x80a, "es-MX", "es"},
		{0x416, "pt_BR", "pt"}, {0x816, "pt-PT", "pt"}, {0xc0c, "fr-CA", "fr"}, {0x807, "de-CH", "de"},
		{0x419, "ru-RU", "ru"},
	} {
		if systemLanguage(tc.id) != tc.code || messageLanguage(tc.tag, "") != tc.code {
			t.Error(tc)
		}
	}
	if systemLanguage(0x410) != "en" || messageLanguage("", "es") != "es" || messageLanguage("unknown", "ko") != "ko" {
		t.Fatal("locale fallback")
	}
}

func TestTranslationCoverage(t *testing.T) {
	for key, row := range translations {
		for i, text := range row {
			if strings.TrimSpace(text) == "" || strings.Count(key, "%s") != strings.Count(text, "%s") || strings.Count(key, "&") != strings.Count(text, "&") {
				t.Errorf("bad translation for %q (%s)", key, extraLanguages[i])
			}
		}
	}
	// Catch changed English lookup keys, including those in Windows-only files.
	paths, err := filepath.Glob("*.go")
	if err != nil {
		t.Fatal(err)
	}
	files := token.NewFileSet()
	for _, path := range paths {
		if strings.HasSuffix(path, "_test.go") {
			continue
		}
		f, err := parser.ParseFile(files, path, nil, 0)
		if err != nil {
			t.Fatal(err)
		}
		ast.Inspect(f, func(node ast.Node) bool {
			call, ok := node.(*ast.CallExpr)
			if !ok || len(call.Args) != 2 {
				return true
			}
			id, ok := call.Fun.(*ast.Ident)
			if !ok || id.Name != "tr" && id.Name != "fail" {
				return true
			}
			literal, ok := call.Args[1].(*ast.BasicLit)
			if !ok {
				t.Errorf("%s: translation needs a static key", files.Position(call.Pos()))
				return true
			}
			key, err := strconv.Unquote(literal.Value)
			if err != nil {
				t.Fatal(err)
			}
			if _, ok := translations[key]; !ok && key != "Vibe Key Mobile" {
				t.Errorf("%s: missing %q", files.Position(call.Pos()), key)
			}
			return true
		})
	}
}
