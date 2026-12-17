package main

import (
	"reflect"
	"testing"
)

func TestKeyMapping(t *testing.T) {
	for s, want := range map[string][]uint16{"Cmd+Shift+P": {17, 16, 80}, "Cmd+Tab": {18, 9}, "Esc": {27}, "F7": {118}, "Alt+Unknown": nil} {
		if !reflect.DeepEqual(keys(s), want) {
			t.Errorf("mapping %s", s)
		}
	}
}
