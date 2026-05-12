# syntax=docker/dockerfile:1
# YeDall 3.0 — iot-device-service 多阶段构建
# 构建: docker build -f services/iot-device-service/Dockerfile -t yedall3/iot-device-service:latest .
#
# workspace 在根 Cargo.toml 中列出了全部 services/*；构建本服务时，其余成员的 Cargo.toml
#（及可解析的最小 src）必须在镜像内存在，否则 cargo 无法加载 workspace。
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

RUN cargo build --release -p iot-device-service || true && \
    rm -rf services/iot-device-service/src

COPY services/iot-device-service ./services/iot-device-service
# 避免占位 main 的 release 产物在 COPY 真实源码后被增量编译错误复用
RUN cargo clean --release -p iot-device-service && cargo build --release -p iot-device-service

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

COPY --from=builder /app/target/release/iot-device-service /app/iot-device-service

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD curl -sf http://localhost:3002/health || exit 1

ENV RUST_LOG=info
EXPOSE 3002
CMD ["/app/iot-device-service"]
