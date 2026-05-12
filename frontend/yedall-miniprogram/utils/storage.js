/**
 * Token 安全存储 — 对齐 Flutter `core/secure_storage.dart`
 *
 * 使用 wx.setStorageSync / getStorageSync（本地缓存，
 * 正式环境建议结合微信数据加密能力）。
 */
const KEYS = {
  ACCESS_TOKEN: 'yedall_access_token',
  REFRESH_TOKEN: 'yedall_refresh_token',
  USER_ID: 'yedall_user_id',
  TOKEN_EXPIRY: 'yedall_token_expiry' // Unix ms
}

// ---- Token 读写 ---- //

function getAccessToken() {
  return wx.getStorageSync(KEYS.ACCESS_TOKEN) || null
}

function setAccessToken(token) {
  wx.setStorageSync(KEYS.ACCESS_TOKEN, token)
}

function getRefreshToken() {
  return wx.getStorageSync(KEYS.REFRESH_TOKEN) || null
}

function setRefreshToken(token) {
  wx.setStorageSync(KEYS.REFRESH_TOKEN, token)
}

// ---- userId ---- //

function getUserId() {
  return wx.getStorageSync(KEYS.USER_ID) || null
}

function setUserId(id) {
  wx.setStorageSync(KEYS.USER_ID, id)
}

// ---- token expiry (Unix ms) ---- //

function getTokenExpiryMs() {
  const v = wx.getStorageSync(KEYS.TOKEN_EXPIRY)
  return v != null ? Number(v) : null
}

function setTokenExpiryMs(ms) {
  wx.setStorageSync(KEYS.TOKEN_EXPIRY, ms)
}

// ---- batch ---- //

function saveLogin({ accessToken, refreshToken, userId, expiryMs }) {
  setAccessToken(accessToken)
  setRefreshToken(refreshToken)
  setUserId(userId)
  setTokenExpiryMs(expiryMs)
}

// ---- clear ---- //

function clearAll() {
  Object.values(KEYS).forEach(key => wx.removeStorageSync(key))
}

module.exports = {
  getAccessToken,
  setAccessToken,
  getRefreshToken,
  setRefreshToken,
  getUserId,
  setUserId,
  getTokenExpiryMs,
  setTokenExpiryMs,
  saveLogin,
  clearAll
}
