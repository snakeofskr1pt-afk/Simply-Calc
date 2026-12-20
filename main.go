package main

import (
	"fmt"
	"log"
	"net"
	"net/http"
	"os/exec"
	"runtime"
)

func openBrowser(url string) {
	var cmd *exec.Cmd
	switch runtime.GOOS {
	case "windows":
		cmd = exec.Command("rundll32", "url.dll,FileProtocolHandler", url)
	case "darwin":
		cmd = exec.Command("open", url)
	default: // linux, freebsd, etc.
		if _, err := exec.LookPath("xdg-open"); err == nil {
			cmd = exec.Command("xdg-open", url)
		} else {
			cmd = exec.Command("gio", "open", url)
		}
	}
	_ = cmd.Start()
}

func main() {
	// Serve static UI files from the current folder.
	fs := http.FileServer(http.Dir("."))

	mux := http.NewServeMux()
	mux.Handle("/", fs)

	// Listen on a random free port (so it works on any machine).
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		log.Fatal(err)
	}
	url := "http://" + ln.Addr().String() + "/"
	fmt.Println("Simply Calc running at", url)
	fmt.Println("Press Ctrl+C to stop.")

	// Open the UI in the default browser.
	openBrowser(url)

	if err := http.Serve(ln, mux); err != nil && err != http.ErrServerClosed {
		log.Fatal(err)
	}
}
