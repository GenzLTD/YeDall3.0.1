# syntax=docker/dockerfile:1
# YeDall 3.0 — ai-brain-service 多阶段构建
# 构建: docker build -f services/ai-brain-service/Dockerfile -t yedall3/ai-brain-service:latest .
#
# workspace 含多个 services/*；构建本服务时需其余成员的 Cargo.toml + 最小占位 src。
# apt 慢: BuildKit 缓存 + 可选 --build-arg APT_MIRROR_HOST=mirrors.aliyun.com

# ─── Builder Stage ─────────────────────────────────────
FROM rust:1.95-slim AS builder

ARG APT_MIRROR_HOST=
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    bash -ec '\
    if [ -n "${APT_MIRROR_HOST}" ]; then \
      shopt -s nullglob; \
      for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list; do \
        [ -f "$f" ] && sed -i "s/deb.debian.org/${APT_MIRROR_HOST}/g" "$f"; \
      done; \
    fi; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      pkg-config libssl-dev git'

WORKDIR /app

# 勿用 COPY crates/*/Cargo.toml — 同名文件会在目标目录互相覆盖，workspace 成员路径会丢失。
COPY Cargo.toml Cargo.lock ./
COPY crates ./crates
COPY services/iot-auth-service/Cargo.toml ./services/iot-auth-service/
COPY services/iot-device-service/Cargo.toml ./services/iot-device-service/
COPY services/ai-brain-service/Cargo.toml ./services/ai-brain-service/

RUN mkdir -p services/iot-auth-service/src services/iot-device-service/src services/ai-brain-service/src && \
    printf '%s\n' 'fn main() {}' > services/iot-auth-service/src/main.rs && \
    printf '%s\n' 'pub fn _stub() {}' > services/iot-auth-service/src/lib.rs && \
    printf '%s\n' 'fn main() {}' > services/iot-device-service/src/main.rs && \
    printf '%s\n' 'fn main() {}' > services/ai-brain-service/src/main.rs

RUN cargo build --release -p ai-brain-service || true && \
    rm -rf services/ai-brain-service/src

COPY services/ai-brain-service ./services/ai-brain-service
# 避免占位 main 的 release 产物在 COPY 真实源码后被增量编译错误复用
RUN cargo clean --release -p ai-brain-service && cargo build --release -p ai-brain-service

# ─── Final Stage ───────────────────────────────────────
FROM debian:bookworm-slim

ARG APT_MIRROR_HOST=
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    bash -ec '\
    if [ -n "${APT_MIRROR_HOST}" ]; then \
      shopt -s nullglob; \
      for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list; do \
        [ -f "$f" ] && sed -i "s/deb.debian.org/${APT_MIRROR_HOST}/g" "$f"; \
      done; \
    fi; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl'

WORKDIR /app

COPY --from=builder /app/target/release/ai-brain-service /app/ai-brain-service

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD curl -sf http://localhost:3003/health || exit 1

ENV RUST_LOG=info
EXPOSE 3003
CMD ["/app/ai-brain-service"]
