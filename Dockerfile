FROM rust:1.89-alpine3.22 AS chef

RUN apk add --no-cache musl-dev openssl-dev openssl-libs-static pkgconfig linux-headers cmake make perl

RUN cargo install sqlx-cli --version 0.8.6 --locked --no-default-features --features rustls,postgres
RUN cargo install cargo-chef --version 0.1.71 --locked

WORKDIR /app

FROM chef AS planner

COPY . .

RUN cargo chef prepare --recipe-path recipe.json

FROM chef AS builder
COPY --from=planner /app/recipe.json recipe.json
COPY --from=planner /app/rmq_macros rmq_macros

RUN cargo chef cook --release --locked --recipe-path recipe.json

COPY . .
RUN cargo build --locked --release --bin app_example

FROM alpine:3.22

RUN apk add --no-cache libgcc openssl ca-certificates

RUN addgroup -S app && adduser -S app -G app

WORKDIR /app

COPY --from=builder /app/target/release/app_example ./
COPY --from=builder /app/migrations ./migrations
COPY --from=chef /usr/local/cargo/bin/sqlx /usr/local/bin/sqlx

RUN chown -R app:app /app

USER app

CMD ["sh", "-c", "sqlx migrate run && exec ./app_example"]
