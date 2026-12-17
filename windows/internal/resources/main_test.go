package main

import "testing"

func TestBlueShellIcons(t *testing.T) {
	for _, size := range iconSizes {
		img := mark(size)
		// Check the entire frame because stroke spacing snaps at small shell sizes.
		blue := 0
		for y := 0; y < size; y++ {
			for x := 0; x < size; x++ {
				r, g, b, a := img.At(x, y).RGBA()
				if a == 0xffff && b > g && g > r {
					blue++
				}
			}
		}
		if blue < size*size/2 {
			t.Errorf("%d px: only %d blue background pixels", size, blue)
		}
	}
}
