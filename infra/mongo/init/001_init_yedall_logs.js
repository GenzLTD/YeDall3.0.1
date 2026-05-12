// 与 docker-compose 中 MONGO_INITDB_DATABASE=yedall_logs 对齐

const appDb = db.getSiblingDB('yedall_logs');

appDb.createCollection('device_logs');
appDb.createCollection('audit_logs');

appDb.device_logs.createIndex({ deviceId: 1, createdAt: -1 });
appDb.audit_logs.createIndex({ createdAt: -1 });
