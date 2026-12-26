# RabbitMQ Async

[![Rust CI](https://github.com/GregTMJ/rabbitmq-async-example/actions/workflows/project_check.yaml/badge.svg?branch=main)](https://github.com/GregTMJ/rabbitmq-async-example/actions/workflows/project_check.yaml)

An asynchronous Rust service that routes client requests to RabbitMQ-backed services, stores requests and responses in PostgreSQL, and handles service responses, failures, and timeouts. Built with Tokio, Lapin 4, and SQLx 0.8.

## Run with Docker Compose

Requirements: Docker Engine with Docker Compose. Rust is only needed for local development.

```bash
git clone https://github.com/GregTMJ/rabbitmq-async-example
cd rabbitmq-async-example
cp .env.example .env
```

Edit `.env` before starting. For Compose, use `RMQ_HOST=rabbit`, `RMQ_PORT=5672`, `POSTGRES_HOST=postgres`, and `POSTGRES_PORT=5432`. Keep the credentials and database in `DATABASE_URL` consistent with the `POSTGRES_*` values. Replace the example passwords for your environment. RabbitMQ's initial credentials come from `RMQ_USER` and `RMQ_PASSWORD`.

```bash
docker compose up --build -d
docker compose logs -f app
```

Compose waits for PostgreSQL and RabbitMQ health checks before starting the app. The application container runs `sqlx migrate run` before launching `app_example`; a migration failure prevents startup. Migrations create the tables and seed service and user records. The app consumes messages; it does not expose an HTTP port.

| Service | Address from the host | Address inside Compose |
| --- | --- | --- |
| PostgreSQL | `localhost:5342` | `postgres:5432` |
| RabbitMQ AMQP | `localhost:5675` | `rabbit:5672` |
| RabbitMQ management | <http://localhost:15675> | `rabbit:15672` |

The broker uses RabbitMQ 4.2 with the bundled delayed-message exchange plugin `rabbitmq/rabbitmq_delayed_message_exchange-4.2.0.ez`. Compose mounts and enables it at startup. This version pairing follows the [plugin's compatibility notes](https://github.com/rabbitmq/rabbitmq-delayed-message-exchange/releases/tag/v4.2.0).

Stop the stack without removing its containers:

```bash
docker compose stop
```

This is a development setup: Compose does not configure named data volumes. Do not rely on data surviving container removal or recreation. If an existing broker already has data, use a separate environment for the 4.2 setup rather than downgrading its data directory.

## Docker image

```bash
docker build -t rabbitmq-async-example .
```

The multi-stage Dockerfile uses Rust 1.89 and Alpine 3.22, caches Cargo downloads and compiled dependencies with Docker BuildKit, and builds for the image's native architecture. Rust 1.89 is required by the locked `tcp-stream` dependency. The final image contains the application, SQLx CLI 0.8.6, and migrations, and runs as an unprivileged user. `.env` files are excluded from the build context; configuration is supplied at runtime.

To use the image with existing PostgreSQL and RabbitMQ instances:

```bash
docker run --rm --env-file .env rabbitmq-async-example
```

Set hostnames reachable from the container in `.env`; Compose service names only resolve on the Compose network. The broker must have the delayed-message exchange plugin enabled.

## Local development

Install Rust 1.89 or newer, plus the native build tools and TLS development libraries needed by the dependencies. Start PostgreSQL and RabbitMQ:

```bash
docker compose up -d postgres rabbit
```

Keep `.env` configured for Compose, then override connection settings in your shell for host-side commands:

```bash
export RMQ_HOST=localhost RMQ_PORT=5675
export POSTGRES_HOST=localhost POSTGRES_PORT=5342
export DATABASE_URL='postgres://servicehub:YOUR_PASSWORD@localhost:5342/servicehub'

cargo install sqlx-cli --version 0.8.6 --locked --no-default-features --features rustls,postgres
sqlx migrate run
cargo run --locked --bin app_example
```

Replace the database username, password, and database name in `DATABASE_URL` with your `.env` values. The application loads `.env` without overriding exported variables. Local `cargo run` does not run migrations automatically.

## Configuration

See [`.env.example`](.env.example) for example values and [`src/configs.rs`](src/configs.rs) for all defaults.

| Variables | Purpose |
| --- | --- |
| `RMQ_USER`, `RMQ_PASSWORD`, `RMQ_HOST`, `RMQ_PORT`, `RMQ_VHOST` | AMQP connection; `%2F` selects the default virtual host |
| `RMQ_PARAMS` | Optional AMQP URI suffix, including the leading `?` for query parameters |
| `RMQ_PREFETCH_COUNT` | Consumer prefetch; `0` means unlimited |
| `RMQ_EXCHANGE`, `RMQ_EXCHANGE_TYPE` | Main exchange name and type |
| `RMQ_REQUEST_QUEUE`, `RMQ_RESPONSE_QUEUE` | Client request and response queues |
| `RMQ_SERVICE_RESPONSE_QUEUE`, `RMQ_FAIL_TABLE_QUEUE` | Service response and failure queues |
| `RMQ_TIMEOUT_QUEUE`, `RMQ_DELAYED_EXCHANGE` | Timeout handling |
| `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | Application database connection |
| `POSTGRES_POOL_SIZE` | Maximum database connections; default `5` |
| `DATABASE_URL` | SQLx CLI connection for migrations; must point to the same database as the application |
| `AVAILABLE_USERS`, `AVAILABLE_SERVICES` | Comma-separated allowed IDs |
| `RUST_LOG` | Log filtering, for example `info` or `debug` |

## Checks

```bash
cargo test --locked
cargo build --locked --release
```

Current unit tests cover mapping, validation, and RabbitMQ schema construction. They do not require running PostgreSQL or RabbitMQ. CI runs `cargo test` and builds with cargo-chef; there is no coverage threshold or end-to-end broker/database test suite configured.

## Project structure

```text
src/
  bin/main.rs       Application startup and consumers
  configs.rs        Environment configuration
  database/         PostgreSQL models and queries
  mapping/          Message schemas and validation
  rmq/              Connections, exchanges, and queues
  tasks/            Consumer and producer logic
rmq_macros/         Deserialization derive macro
migrations/         SQLx schema and seed migrations
Dockerfile          Application image
docker-compose.yml  PostgreSQL, RabbitMQ, and application services
```

## License

[MIT](LICENSE).
