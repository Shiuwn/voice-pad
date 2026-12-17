#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build dist
cd windows
case "$(go env GOVERSION)" in
  go1.20.14) ;;
  *) echo "Windows 7 build requires Go 1.20.14" >&2; exit 1;;
esac
bash native/build.sh
go run ./internal/resources
go test ./...
export CGO_ENABLED=0 GOOS=windows GOARCH=386
go vet ./...
go test -c -o ../build/receiver.test.exe .
go build -trimpath -ldflags="-s -w -H windowsgui" -o ../dist/VibeKeyMobile.exe .
