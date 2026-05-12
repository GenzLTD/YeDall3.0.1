//! # 短信验证码服务（Redis 存储）

use redis::aio::ConnectionManager;
use redis::AsyncCommands;

/// 存储验证码到 Redis，key = sms:{phone}:{type}，TTL = sms_code_ttl
pub async fn store_code(
    redis: &mut ConnectionManager,
    phone: &str,
    code: &str,
    code_type: &str,
    ttl_secs: u64,
) -> anyhow::Result<()> {
    let key = format!("sms:{}:{}", phone, code_type);
    redis
        .set_ex::<_, _, ()>(&key, code, ttl_secs as usize)
        .await?;
    Ok(())
}

/// 验证验证码（验证成功后删除，单次使用）
pub async fn verify_code(
    redis: &mut ConnectionManager,
    phone: &str,
    code: &str,
    code_type: &str,
) -> anyhow::Result<bool> {
    let key = format!("sms:{}:{}", phone, code_type);
    let stored: Option<String> = redis.get(&key).await?;

    match stored {
        Some(stored_code) if stored_code == code => {
            // 验证成功，删除验证码（防止重用）
            let _: () = redis.del(&key).await?;
            Ok(true)
        }
        Some(_) => Ok(false),   // 验证码不匹配
        None => Ok(false),      // 验证码已过期或不存在
    }
}

/// 生成 6 位随机数字验证码
pub fn generate_code() -> String {
    use rand::Rng;
    let code: u32 = rand::thread_rng().gen_range(100000..999999);
    code.to_string()
}
