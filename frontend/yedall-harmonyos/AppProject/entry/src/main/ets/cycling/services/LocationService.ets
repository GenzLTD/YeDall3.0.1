// cycling/services/LocationService.ets
// 骑行定位服务 — 连续定位 + 坐标系转换

import { geoLocationManager } from '@kit.LocationKit';
import { mapCommon, map } from '@kit.MapKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { LocationData, LatLng, RIDE_CONSTANTS } from '../models/RideModels';

const DOMAIN = 0x0000;
const TAG = 'RideLocationSvc';

type LocationCallback = (location: LocationData) => void;

export class LocationService {
  private static locationCallback?: LocationCallback;
  private static geoCallback?: (location: geoLocationManager.Location) => void;
  private static lastLocation?: LocationData;
  private static totalDistance: number = 0;

  static startTracking(onLocation: LocationCallback): void {
    LocationService.locationCallback = onLocation;
    LocationService.totalDistance = 0;

    const request: geoLocationManager.ContinuousLocationRequest = {
      interval: RIDE_CONSTANTS.LOCATION_UPDATE_INTERVAL,
      locationScenario: geoLocationManager.UserActivityScenario.NAVIGATION
    };

    LocationService.geoCallback = (location: geoLocationManager.Location): void => {
      const data = LocationService.parseLocation(location);
      if (!data) return;

      if (LocationService.lastLocation && data.speed > RIDE_CONSTANTS.MIN_SPEED_THRESHOLD) {
        const dist = LocationService.calcDistance(
          LocationService.lastLocation.latitude, LocationService.lastLocation.longitude,
          data.latitude, data.longitude
        );
        LocationService.totalDistance += dist;
      }

      LocationService.lastLocation = data;
      LocationService.locationCallback?.(data);
    };

    try {
      geoLocationManager.on('locationChange', request, LocationService.geoCallback);
      hilog.info(DOMAIN, TAG, '连续定位已启动');
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, '启动定位监听失败: %{public}d %{public}s', e.code, e.message);
    }
  }

  static stopTracking(): void {
    if (LocationService.geoCallback) {
      geoLocationManager.off('locationChange', LocationService.geoCallback);
      LocationService.geoCallback = undefined;
      LocationService.locationCallback = undefined;
      hilog.info(DOMAIN, TAG, '连续定位已停止');
    }
  }

  static async getCurrentPosition(): Promise<LatLng | null> {
    try {
      const location = await geoLocationManager.getCurrentLocation();
      const gcj02 = map.convertCoordinateSync(
        mapCommon.CoordinateType.WGS84,
        mapCommon.CoordinateType.GCJ02,
        { latitude: location.latitude, longitude: location.longitude }
      );
      return { latitude: gcj02.latitude, longitude: gcj02.longitude };
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, '获取当前位置失败: %{public}d %{public}s', e.code, e.message);
      return null;
    }
  }

  static getTotalDistance(): number {
    return LocationService.totalDistance;
  }

  static reset(): void {
    LocationService.totalDistance = 0;
    LocationService.lastLocation = undefined;
  }

  private static parseLocation(location: geoLocationManager.Location): LocationData | null {
    const gcj02 = map.convertCoordinateSync(
      mapCommon.CoordinateType.WGS84,
      mapCommon.CoordinateType.GCJ02,
      { latitude: location.latitude, longitude: location.longitude }
    );

    return {
      latitude: gcj02.latitude,
      longitude: gcj02.longitude,
      accuracy: location.accuracy,
      altitude: location.altitude,
      speed: location.speed,
      bearing: location.direction,
      timestamp: Date.now()
    };
  }

  private static calcDistance(lat1: number, lng1: number, lat2: number, lng2: number): number {
    const R = 6371;
    const dLat = LocationService.toRad(lat2 - lat1);
    const dLng = LocationService.toRad(lng2 - lng1);
    const a = Math.sin(dLat / 2) ** 2 +
      Math.cos(LocationService.toRad(lat1)) * Math.cos(LocationService.toRad(lat2)) *
      Math.sin(dLng / 2) ** 2;
    return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }

  private static toRad(deg: number): number {
    return deg * Math.PI / 180;
  }
}
