# Build stage
FROM rust:1.84-bookworm AS builder

WORKDIR /app
RUN apt-get update && apt-get install -y pkg-config libssl-dev && rm -rf /var/lib/apt/lists/*

COPY Cargo.toml Cargo.lock* ./
COPY crates ./crates
COPY migrations ./migrations

RUN cargo build --release -p luna-server

# Runtime stage
FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y ca-certificates && rm -rf /var/lib/apt/lists/*

RUN useradd -r -s /bin/false luna
WORKDIR /app

COPY --from=builder /app/target/release/luna-server /app/luna-server
COPY migrations /app/migrations

RUN mkdir -p /data && chown luna:luna /data

USER luna
ENV DATABASE_URL=sqlite:///data/luna.db?mode=rwc
ENV BIND_ADDR=0.0.0.0:8080
ENV RUST_LOG=luna_server=info

EXPOSE 8080
VOLUME ["/data"]

ENTRYPOINT ["/app/luna-server"]
