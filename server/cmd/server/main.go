package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"net/http"
	"os/signal"
	"syscall"
	"time"

	"moba-offline/server/internal/api"
	"moba-offline/server/internal/catalog"
	"moba-offline/server/internal/store"
)

func main() {
	addr := flag.String("addr", "127.0.0.1:8080", "HTTP listen address (local only)")
	dbPath := flag.String("db", "./data/moba_offline.db", "SQLite database path")
	catalogDir := flag.String("catalog", "../shared/data", "Path to shared JSON catalog directory")
	flag.Parse()

	cat, err := catalog.Load(*catalogDir)
	if err != nil {
		log.Fatalf("failed to load catalog from %s: %v", *catalogDir, err)
	}

	st, err := store.Open(*dbPath, cat)
	if err != nil {
		log.Fatalf("failed to open sqlite store %s: %v", *dbPath, err)
	}
	defer func() {
		if err := st.Close(); err != nil {
			log.Printf("error closing store: %v", err)
		}
	}()

	srv := &http.Server{
		Addr:              *addr,
		Handler:           api.NewHandler(st).Routes(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	go func() {
		log.Printf("MOBA Offline local server listening on http://%s (db=%s, heroes=%d, skins=%d, items=%d)",
			*addr, *dbPath, len(cat.Heroes), len(cat.Skins), len(cat.Items))
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("server error: %v", err)
		}
	}()

	<-ctx.Done()
	log.Println("shutting down MOBA Offline local server...")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_ = srv.Shutdown(shutdownCtx)
}
