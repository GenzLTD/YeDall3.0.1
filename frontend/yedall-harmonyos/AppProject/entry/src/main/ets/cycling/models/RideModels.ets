// cycling/models/RideModels.ets
// 骑行 AI 助手 - 数据模型

// ==================== 骑行状态 ====================

export enum RideStatus {
  IDLE = 'idle',           // 未骑行
  UNLOCKING = 'unlocking', // 解锁中
  RIDING = 'riding',       // 骑行中
  PAUSED = 'paused',       // 暂停
  FINISHED = 'finished'    // 已结束
}

// ==================== 位置数据 ====================

export interface LatLng {
  latitude: number;
  longitude: number;
}

export interface LocationData extends LatLng {
  accuracy: number;
  altitude: number;
  speed: number;          // m/s
  bearing: number;        // 方向角度
  timestamp: number;
}

// ==================== 骑行实时数据 ====================

export interface RideStatistics {
  status: RideStatus;
  currentSpeed: number;         // km/h
  avgSpeed: number;             // km/h
  maxSpeed: number;             // km/h
  totalDistance: number;        // km
  rideDuration: number;         // 秒
  calories: number;             // kcal
  elevationGain: number;        // 米
  currentPosition: LatLng;
}

// ==================== 骑行轨迹 ====================

export interface RoutePoint extends LatLng {
  speed: number;
  timestamp: number;
  altitude: number;
}

export interface RideRoute {
  routeId: string;
  points: RoutePoint[];
  startTime: number;
  endTime: number;
  totalDistance: number;
  avgSpeed: number;
  maxSpeed: number;
  calories: number;
}

// ==================== 骑行报告 ====================

export interface RideReport {
  reportId: string;
  routeId: string;
  date: string;
  duration: number;          // 秒
  distance: number;          // km
  avgSpeed: number;          // km/h
  maxSpeed: number;          // km/h
  calories: number;          // kcal
  elevationGain: number;     // 米
  carbonReduction: number;   // 碳减排 g
  speedChart: SpeedDataPoint[];
  startLocation: string;
  endLocation: string;
}

export interface SpeedDataPoint {
  time: number;              // 相对时间（秒）
  speed: number;             // km/h
}

// ==================== 单车信息 ====================

export interface BikeInfo {
  bikeId: string;
  bikeNumber: string;
  model: string;
  batteryLevel: number;      // 0-100
  estimatedRange: number;    // 剩余续航 km
  lat: number;
  lng: number;
  isLocked: boolean;
}

// ==================== 扫码结果 ====================

export interface ScanResult {
  bikeId: string;
  bikeNumber: string;
  unlockCode?: string;
}

// ==================== 安全事件 ====================

export enum SafetyEvent {
  FALL_DETECTED = 'fall_detected',
  SOS_TRIGGERED = 'sos_triggered',
  GEO_FENCE_EXIT = 'geo_fence_exit',
  LOW_BATTERY = 'low_battery'
}

export interface SOSContact {
  name: string;
  phone: string;
}

// ==================== 路线规划 ====================

export interface RoutePlan {
  planId: string;
  name: string;
  distance: number;          // km
  duration: number;          // 预计分钟
  difficulty: 'easy' | 'medium' | 'hard';
  startPoint: LatLng;
  endPoint: LatLng;
  waypoints: LatLng[];
  scenicSpots: string[];
}

// ==================== 常量 ====================

export class RIDE_CONSTANTS {
  static readonly MIN_SPEED_THRESHOLD: number = 0.5;
  static readonly AUTO_PAUSE_TIMEOUT: number = 30;
  static readonly FALL_ACCELERATION_THRESHOLD: number = 25;
  static readonly FALL_COOLDOWN_MS: number = 5000;
  static readonly LOCATION_UPDATE_INTERVAL: number = 1;
  static readonly CALORIES_PER_KM: number = 35;
  static readonly CARBON_PER_KM: number = 272;
}
