//! # 优雅关闭支持
//!
//! 处理服务关闭时的资源清理

use tokio::signal;

/// 等待关闭信号（支持 Ctrl+C 和 Unix SIGTERM）
pub async fn wait_for_shutdown() {
    #[cfg(unix)]
    {
        let terminate = async {
            signal::unix::signal(signal::unix::SignalKind::terminate())
                .expect("Failed to install SIGTERM handler")
                .recv()
                .await;
        };

        let ctrl_c = async {
            signal::ctrl_c()
                .await
                .expect("Failed to install Ctrl+C handler");
        };

        tokio::select! {
            _ = ctrl_c => {
                tracing::info!("Received Ctrl+C, shutting down...");
            }
            _ = terminate => {
                tracing::info!("Received SIGTERM, shutting down...");
            }
        }
    }

    #[cfg(not(unix))]
    {
        signal::ctrl_c()
            .await
            .expect("Failed to install Ctrl+C handler");
        tracing::info!("Received Ctrl+C, shutting down...");
    }
}

/// 服务关闭时执行清理操作
pub struct ShutdownGuard {
    callbacks: Vec<Box<dyn Fn() + Send + Sync>>,
}

impl ShutdownGuard {
    pub fn new() -> Self {
        Self {
            callbacks: Vec::new(),
        }
    }

    /// 添加关闭时的回调
    pub fn on_shutdown<F>(&mut self, f: F)
    where
        F: Fn() + Send + Sync + 'static,
    {
        self.callbacks.push(Box::new(f));
    }

    /// 执行清理
    pub async fn wait(self) {
        wait_for_shutdown().await;

        tracing::info!("Running shutdown callbacks...");
        for callback in self.callbacks {
            callback();
        }
        tracing::info!("Shutdown complete");
    }
}

impl Default for ShutdownGuard {
    fn default() -> Self {
        Self::new()
    }
}
