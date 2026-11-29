package config

import "github.com/caarlos0/env/v11"

type Config struct {
	Host     string `env:"HOST" envDefault:"localhost"`
	Port     int    `env:"PORT" envDefault:"8080"`
	Database struct {
		URL string `env:"DATABASE_URL,required"`
	}
	Redis struct {
		Addr string `env:"ADDR" envDefault:"localhost:6879"`
		password string `env:"PASSWORD"`
		DB int `env:"DB" envDefault:"0"`
	} `envPrefix:"REDIS_"`
}

func Load() (*Config, error) {
	var cfg Config
	if err := env.Parse(&cfg); err != nil {
		return nil, err
	}
	return &cfg, nil
}
