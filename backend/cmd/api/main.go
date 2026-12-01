package main

import (
	"context"
	"log"
	"log/slog"
	"os"

	"tickserract.ZerithX/internal/config"
	"tickserract.ZerithX/internal/database"
)

func main() {
	ctx:= context.Background()

	opts:= &slog.HandlerOptions{
		Level: slog.LevelInfo,
		AddSource: true,
	}

	cfg, err:= config.Load() 
	if err != nil {
		log.Fatalf("No configuration app loaded")
	} 

	dbPool, err:= database.NewPostgresPool(ctx, cfg.Database.URL)
	if err != nil {
		log.Fatalf("No pool database connection")
	}
	defer dbPool.Close()

	rdbPool, err:= database.NewRedisClient(ctx, cfg.Redis.Addr, cfg.Redis.Password, cfg.Redis.DB)
	if err != nil {
		log.Fatal(err)
	}
	defer rdbPool.Close()

	logger:=  slog.New(slog.NewJSONHandler(os.Stdout, opts)).With(
		"service", "tickserract-api",
		"env", cfg.AppEnv,
	)
	slog.SetDefault(logger)
}