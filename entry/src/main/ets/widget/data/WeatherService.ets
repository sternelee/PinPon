/**
 * 天气数据采集：Location Kit 定位 + Open-Meteo 免费天气 API（无需 key）。
 * 输出降水概率、天气词、贴纸 key，供出门前天气卡使用。
 */

import { common } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { http } from '@kit.NetworkKit';

export interface WeatherInfo {
  rainProbability: number;   // 降水概率 %
  weatherTitle: string;      // 天气词（晴/多云/小雨/雨/雪/雷）
  weatherIcon: string;       // 贴纸 key（sun/cloud/rain）
  temperature: number;       // 气温 ℃
  city: string;              // 城市（可选，Open-Meteo 不带，留空）
}

const FALLBACK: WeatherInfo = {
  rainProbability: 0,
  weatherTitle: '晴天',
  weatherIcon: 'sun',
  temperature: 0,
  city: ''
};

/** 采集当前天气（定位 + Open-Meteo，失败返回兜底） */
export async function fetchWeather(context: common.Context): Promise<WeatherInfo> {
  try {
    const loc = await getLocation();
    if (loc === null) {
      return FALLBACK;
    }
    return await queryOpenMeteo(loc.latitude, loc.longitude);
  } catch (e) {
    return FALLBACK;
  }
}

interface LatLon {
  latitude: number;
  longitude: number;
}

async function getLocation(): Promise<LatLon | null> {
  try {
    // 优先最近定位（省电、快），没有再实时定位
    const last = geoLocationManager.getLastLocation();
    if (last !== null && last !== undefined) {
      return { latitude: last.latitude, longitude: last.longitude };
    }
  } catch (e) {
    // 继续尝试实时定位
  }
  try {
    const cur = await geoLocationManager.getCurrentLocation();
    return { latitude: cur.latitude, longitude: cur.longitude };
  } catch (e) {
    return null;
  }
}

async function queryOpenMeteo(lat: number, lon: number): Promise<WeatherInfo> {
  return new Promise<WeatherInfo>((resolve) => {
    const url = `https://api.open-meteo.com/v1/forecast?latitude=${lat.toFixed(4)}&longitude=${lon.toFixed(4)}&current=temperature_2m,weather_code&hourly=precipitation_probability&forecast_days=1&timezone=auto`;
    const req = http.createHttp();
    const timer = setTimeout(() => {
      resolve(FALLBACK);
      try { req.destroy(); } catch (ignore) { /* ignore */ }
    }, 10000);
    req.request(url, {
      method: http.RequestMethod.GET,
      connectTimeout: 8000,
      readTimeout: 8000
    }).then((res) => {
      clearTimeout(timer);
      if (res.responseCode !== 200) {
        resolve(FALLBACK);
        req.destroy();
        return;
      }
      try {
        const body = JSON.parse(res.result as string) as Record<string, Object>;
        const current = body['current'] as Record<string, Object>;
        const hourly = body['hourly'] as Record<string, Object>;
        const weatherCode = typeof current['weather_code'] === 'number' ? current['weather_code'] as number : 0;
        const temp = typeof current['temperature_2m'] === 'number' ? current['temperature_2m'] as number : 0;
        // 当前时刻的降水概率（hourly 数组按小时，取当前小时）
        let rainProb = 0;
        const probs = hourly['precipitation_probability'] as Object[];
        if (Array.isArray(probs) && probs.length > 0) {
          const hour = new Date().getHours();
          const idx = Math.min(hour, probs.length - 1);
          const p = probs[idx];
          rainProb = typeof p === 'number' ? Math.round(p as number) : 0;
        }
        resolve({
          rainProbability: rainProb,
          weatherTitle: weatherTitleFor(weatherCode),
          weatherIcon: weatherIconFor(weatherCode, rainProb),
          temperature: Math.round(temp),
          city: ''
        });
      } catch (e) {
        resolve(FALLBACK);
      }
      req.destroy();
    }).catch(() => {
      clearTimeout(timer);
      resolve(FALLBACK);
      req.destroy();
    });
  });
}

/** WMO 天气码 → 中文天气词 */
function weatherTitleFor(code: number): string {
  if (code === 0) { return '晴天'; }
  if (code <= 3) { return '多云'; }
  if (code <= 48) { return '雾'; }
  if (code <= 57) { return '毛毛雨'; }
  if (code <= 65) { return '小雨'; }
  if (code <= 67) { return '冻雨'; }
  if (code <= 77) { return '雪'; }
  if (code <= 82) { return '阵雨'; }
  if (code <= 86) { return '阵雪'; }
  if (code <= 99) { return '雷阵雨'; }
  return '阴天';
}

function weatherIconFor(code: number, rainProb: number): string {
  if (rainProb >= 50 || (code >= 51 && code <= 99)) {
    return 'rain';
  }
  if (code <= 3) {
    return code === 0 ? 'sun' : 'cloud';
  }
  return 'cloud';
}
