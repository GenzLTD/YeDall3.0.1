//! # 应用构建器
//!
//! 提供标准化的应用构建流程

use axum::{Router, Server};
use std::net::SocketAddr;
use std::sync::Arc;
use tokio::signal;
use tower_http::{cors::CorsLayer, trace::TraceLayer};
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

use zervi_config::AppConfig;

/// 应用构建器
pub struct AppBuilder<S> {
    config: AppConfig,
    state: Option<S>,
    router_builder: Option<Box<dyn FnOnce(Router<S>) -> Router<S> + Send>>,
}

impl<S: Clone + Send + Sync + 'static> AppBuilder<S> {
    /// 创建新的构建器
    pub fn new(config: AppConfig) -> Self {
        Self {
            config,
            state: None,
            router_builder: None,
        }
    }

    /// 添加应用状态
    pub fn with_state(mut self, state: S) -> Self {
        self.state = Some(state);
        self
    }

    /// 配置路由
    pub fn build_router<F>(mut self, f: F) -> Self
    where
        F: FnOnce(Router<S>) -> Router<S> + 'static + Send,
    {
        self.router_builder = Some(Box::new(f));
        self
    }

    /// 运行应用
    pub async fn run(self) -> anyhow::Result<()> {
        // 初始化日志
        self.init_tracing();

        // 获取状态
        let state = self
            .state
            .expect("State must be set before running");

        // 构建路由
        let mut app = Router::new();

        if let Some(builder) = self.router_builder {
            app = builder(app);
        }

        // 添加默认中间件
        app = app.layer(CorsLayer::permissive());

        let addr = SocketAddr::from(([0, 0, 0, 0], self.config.server.port));

        tracing::info!("Starting server on {}", addr);
        tracing::info!("Health check: http://{}/health", addr);

        // 启动服务器
        let server = Server::bind(&addr)
            .serve(app.with_state(state))
            .with_graceful_shutdown(shutdown_signal());

        server.await?;

        Ok(())
    }

    /// 初始化日志
    fn init_tracing(&self) {
        let filter = tracing_subscriber::EnvFilter::try_from_default_env()
            .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new(&self.config.log.level));

        tracing_subscriber::registry()
            .with(filter)
            .with(tracing_subscriber::fmt::layer())
            .init();
    }
}

/// 等待关闭信号
async fn shutdown_signal() {
    let ctrl_c = async {
        signal::ctrl_c()
            .await
            .expect("Failed to install Ctrl+C handler");
    };

    #[cfg(unix)]
    let terminate = async {
        signal::unix::signal(signal::unix::SignalKind::terminate())
            .expect("Failed to install signal handler")
            .recv()
            .await;
    };

    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        _ = ctrl_c => {},
        _ = terminate => {},
    }
}

/// 简单的状态结构示例
#[derive(Clone)]
pub struct SimpleState {
    pub config: AppConfig,
}

impl SimpleState {
    pub fn new(config: AppConfig) -> Self {
        Self { config }
    }
}
