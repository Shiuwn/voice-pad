//go:build !windows

package main

import "net/http"

func configureModelTransport(*http.Transport) {}
