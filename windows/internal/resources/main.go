// Command resources builds Win32 resources on the host before cross-compilation.
package main

import (
	"bytes"
	"image"
	"image/color"
	"log"
	"math"
	"os"

	"github.com/tc-hib/winres"
)

// Render the five round-ended strokes from web/public/logo.svg directly
// at each shell size. Snap spacing on small tray icons so gaps stay visible.
func mark(size int) image.Image {
	img := image.NewNRGBA(image.Rect(0, 0, size, size))
	scale := float64(size) / 40
	step, radius := 6*scale, 1.7*scale
	if size <= 24 {
		step = math.Max(3, math.Round(step))
		radius = 1
	}
	const samples = 4
	for y := 0; y < size; y++ {
		for x := 0; x < size; x++ {
			var covered, ink int
			for i := 0; i < samples*samples; i++ {
				dx := math.Abs(float64(x-size/2) + (float64(i%samples)+0.5)/samples)
				dy := math.Abs(float64(y-size/2) + (float64(i/samples)+0.5)/samples)
				u, v := math.Max(0, dx-8*scale), math.Max(0, dy-8*scale)
				if u*u+v*v > 144*scale*scale {
					continue
				}
				covered++
				bar := int(math.Round(dx / step))
				if bar > 2 {
					continue
				}
				u = dx - float64(bar)*step
				v = math.Max(0, dy-[...]float64{12, 7, 2.5}[bar]*scale)
				if u*u+v*v <= radius*radius {
					ink++
				}
			}
			if covered > 0 {
				mix := func(bg, fg int) uint8 { return uint8((bg*(covered-ink) + fg*ink) / covered) }
				img.SetNRGBA(x, y, color.NRGBA{R: mix(41, 255), G: mix(79, 255), B: mix(194, 255), A: uint8(255 * covered / (samples * samples))})
			}
		}
	}
	return img
}

var iconSizes = [...]int{16, 20, 24, 32, 40, 48, 64, 96, 128, 256}

func main() {
	var resources winres.ResourceSet
	var frames []image.Image
	for _, size := range iconSizes {
		frames = append(frames, mark(size))
	}
	icon, err := winres.NewIconFromImages(frames)
	if err != nil {
		log.Fatal(err)
	}
	if err := resources.SetIcon(winres.ID(1), icon); err != nil {
		log.Fatal(err)
	}
	resources.SetManifest(winres.AppManifest{
		Description:         "Vibe Key Mobile",
		Compatibility:       winres.Win7AndAbove,
		DPIAwareness:        winres.DPIAware,
		UseCommonControlsV6: true,
	})
	var object bytes.Buffer
	if err := resources.WriteObject(&object, winres.ArchI386); err != nil {
		log.Fatal(err)
	}
	if err := os.WriteFile("brand_windows_386.syso", object.Bytes(), 0644); err != nil {
		log.Fatal(err)
	}
}
