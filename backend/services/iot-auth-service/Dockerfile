# syntax=docker/dockerfile:1
# YeDall 3.0 — iot-auth-service 多阶段构建
# 构建: docker build -f services/iot-auth-service/Dockerfile -t yedall3/iot-auth-service:latest .
# apt 慢：可加 --build-arg APT_MIRROR_HOST=mirrors.aliyun.com
#
# workspace 含多个 services/*；构建本服务时需其余成员的 Cargo.toml + 最小占位 src。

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

# 注意：勿使用 COPY crates/*/Cargo.toml ./crates/ — Docker 会把同名文件摊平覆盖，破坏 workspace 路径。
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

RUN cargo build --release -p iot-auth-service || true && \
    rm -rf services/iot-auth-service/src

COPY services/iot-auth-service ./services/iot-auth-service
# 占位 src 预热后再 COPY 真实源码时，增量编译可能错误复用旧 rmeta；clean 强制按完整源码链接
RUN cargo clean --release -p iot-auth-service && cargo build --release -p iot-auth-service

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

COPY --from=builder /app/target/release/iot-auth-service /app/iot-auth-service
COPY services/iot-auth-service/migrations ./migrations

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD curl -sf http://localhost:3001/health || exit 1

ENV RUST_LOG=info
EXPOSE 3001
CMD ["/app/iot-auth-service"]
