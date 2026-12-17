package main

import "strings"

func keys(spec string) []uint16 {
	parts := strings.Split(strings.ToUpper(spec), "+")
	if len(parts) > 5 {
		return nil
	}
	last := parts[len(parts)-1]
	mods := map[string]uint16{"CMD": 17, "CTRL": 17, "SHIFT": 16, "ALT": 18, "OPTION": 18}
	if spec != "" && strings.ToUpper(spec) == "CMD+TAB" {
		mods["CMD"] = 18
	}
	var result []uint16
	for _, m := range parts[:len(parts)-1] {
		if mods[m] == 0 {
			return nil
		}
		result = append(result, mods[m])
	}
	vk := map[string]uint16{"ENTER": 13, "TAB": 9, "ESC": 27, "DELETE": 8, "LEFT": 37, "RIGHT": 39, "UP": 38, "DOWN": 40, "SPACE": 32, "F7": 118, "-": 189, "=": 187}[last]
	if len(last) == 1 && strings.Contains("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", last) {
		vk = uint16(last[0])
	}
	if vk == 0 {
		return nil
	}
	return append(result, vk)
}
