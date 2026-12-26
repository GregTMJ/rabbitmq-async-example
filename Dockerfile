FROM rust:1.89-alpine3.22 AS base

RUN apk add --no-cache musl-dev openssl-dev openssl-libs-static pkgconfig linux-headers cmake make perl
ENV CARGO_PROFILE_RELEASE_STRIP=symbols

FROM base AS sqlx
RUN cargo install sqlx-cli --version 0.8.6 --locked --no-default-features --features rustls,postgres

FROM base AS builder
WORKDIR /app
COPY Cargo.toml Cargo.lock ./
COPY rmq_macros ./rmq_macros
COPY src ./src

# Cargo checks timestamps, which can go backwards when switching branches.
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/app/target,sharing=locked \
    find src rmq_macros -type f -exec touch {} + && \
    cargo build --locked --release --bin app_example && \
    cp target/release/app_example /app/app_example

FROM alpine:3.22
RUN apk add --no-cache libgcc openssl ca-certificates && \
    addgroup -S app && adduser -S app -G app

WORKDIR /app
COPY --from=sqlx /usr/local/cargo/bin/sqlx /usr/local/bin/sqlx
COPY --from=builder /app/app_example ./
COPY migrations ./migrations

USER app
CMD ["sh", "-c", "sqlx migrate run && exec ./app_example"]
