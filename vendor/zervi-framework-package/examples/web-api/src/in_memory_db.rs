//! # 内存数据库模拟（演示用）

use std::collections::HashMap;
use std::sync::{Arc, RwLock};

use crate::{UpdateUserRequest, User};

pub struct UserStore {
    users: Arc<RwLock<HashMap<String, User>>>,
}

impl Clone for UserStore {
    fn clone(&self) -> Self {
        Self {
            users: Arc::clone(&self.users),
        }
    }
}

impl UserStore {
    pub fn new() -> Self {
        Self {
            users: Arc::new(RwLock::new(HashMap::new())),
        }
    }

    pub fn insert(&self, user: User) {
        let mut users = self.users.write().unwrap();
        users.insert(user.id.clone(), user);
    }

    pub fn get(&self, id: &str) -> Option<User> {
        let users = self.users.read().unwrap();
        users.get(id).cloned()
    }

    pub fn update(&self, id: &str, req: UpdateUserRequest) -> Option<User> {
        let mut users = self.users.write().unwrap();

        if let Some(user) = users.get_mut(id) {
            if let Some(name) = req.name {
                user.name = name;
            }
            if let Some(email) = req.email {
                user.email = email;
            }
            return Some(user.clone());
        }

        None
    }

    pub fn delete(&self, id: &str) -> bool {
        let mut users = self.users.write().unwrap();
        users.remove(id).is_some()
    }

    pub fn list(&self, page: u64, size: u64) -> (Vec<User>, u64) {
        let users = self.users.read().unwrap();
        let total = users.len() as u64;

        let offset = ((page - 1) * size) as usize;
        let limit = size as usize;

        let mut all_users: Vec<User> = users.values().cloned().collect();
        all_users.sort_by(|a, b| b.created_at.cmp(&a.created_at));

        let list: Vec<User> = all_users
            .into_iter()
            .skip(offset)
            .take(limit)
            .collect();

        (list, total)
    }
}

impl Default for UserStore {
    fn default() -> Self {
        Self::new()
    }
}
