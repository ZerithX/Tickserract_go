package database

import (
	"context"
	"time"
	"fmt"

	"github.com/redis/go-redis/v9"
)

func NewRedisClient(ctx context.Context, addr, password string, db int) (*redis.Client, error) {
	rdb := redis.NewClient(&redis.Options {
		Addr: addr,
		Password: password,
		DB: db,
		Protocol: 2,
	})

	ctx, cancel:= context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	if err := rdb.Ping(ctx).Err(); err != nil {
		return nil, fmt.Errorf("Gagal terhubung ke Redis: %v", err)
	}

	fmt.Println("Berhasil terhubung ke Redis!")

	return rdb, nil
}