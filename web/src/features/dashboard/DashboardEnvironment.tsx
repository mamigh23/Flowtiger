import { useEffect, useState } from 'react';

const date = new Intl.DateTimeFormat('tr-TR', { dateStyle: 'full' });
const clock = new Intl.DateTimeFormat('tr-TR', {
  hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23',
});

export function DashboardClock() {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const timer = window.setInterval(() => setNow(new Date()), 1000);
    return () => window.clearInterval(timer);
  }, []);

  const parts = clock.formatToParts(now);
  const hour = parts.find((part) => part.type === 'hour')?.value;
  const minute = parts.find((part) => part.type === 'minute')?.value;
  const seconds = parts.find((part) => part.type === 'second')?.value;

  return (
    <div className="ft-console__clock">
      <p className="ft-console__label">Tarih ve saat</p>
      <time dateTime={now.toISOString()} className="ft-console__time">
        {hour}:{minute}<span aria-hidden="true">{seconds}</span>
      </time>
      <p className="ft-console__date">{date.format(now)}</p>
    </div>
  );
}

const localForecast = 'https://api.open-meteo.com/v1/forecast?latitude=41.0082&longitude=28.9784'
  + '&current=temperature_2m,apparent_temperature,weather_code'
  + '&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max'
  + '&timezone=Europe%2FIstanbul&forecast_days=1';

const forecastUrl = import.meta.env.VITE_DASHBOARD_WEATHER_URL
  || (import.meta.env.DEV ? localForecast : '');

type Weather = { temperature: number; feelsLike: number; high: number; low: number; rain: number; code: number };

function weatherDescription(code: number) {
  if (code === 0) return 'Açık';
  if (code <= 2) return 'Parçalı bulutlu';
  if (code === 3) return 'Bulutlu';
  if (code <= 48) return 'Sisli';
  if (code <= 57) return 'Çisenti';
  if (code <= 67) return 'Yağmurlu';
  if (code <= 77) return 'Karlı';
  if (code <= 82) return 'Sağanak';
  if (code <= 86) return 'Kar sağanağı';
  return 'Gök gürültülü sağanak';
}

export function DashboardWeather() {
  const [weather, setWeather] = useState<Weather | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    if (!forecastUrl) return;
    const request = new AbortController();
    const timeout = window.setTimeout(() => {
      setFailed(true);
      request.abort();
    }, 6000);
    void fetch(forecastUrl, { signal: request.signal, credentials: 'omit' })
      .then(async (response) => {
        if (!response.ok) throw new Error('weather');
        const data = await response.json();
        const values = {
          temperature: data?.current?.temperature_2m,
          feelsLike: data?.current?.apparent_temperature,
          high: data?.daily?.temperature_2m_max?.[0],
          low: data?.daily?.temperature_2m_min?.[0],
          rain: data?.daily?.precipitation_probability_max?.[0],
          code: data?.current?.weather_code,
        };
        if (!Object.values(values).every(Number.isFinite)) throw new Error('weather');
        if (!request.signal.aborted) setWeather(values);
      })
      .catch(() => { if (!request.signal.aborted) setFailed(true); })
      .finally(() => window.clearTimeout(timeout));
    return () => {
      request.abort();
      window.clearTimeout(timeout);
    };
  }, []);

  return (
    <aside className="ft-console__weather" aria-label="Hava durumu">
      <p className="ft-console__label">Hava durumu</p>
      <p className="ft-console__city">İstanbul</p>
      {weather ? (
        <>
          <div className="ft-console__degrees">{Math.round(weather.temperature)}°<small>C</small></div>
          <p>{weatherDescription(weather.code)}</p>
          <dl className="ft-console__weather-data">
            <div><dt>En yüksek</dt><dd>{Math.round(weather.high)}°</dd></div>
            <div><dt>En düşük</dt><dd>{Math.round(weather.low)}°</dd></div>
            <div><dt>Hissedilen</dt><dd>{Math.round(weather.feelsLike)}°</dd></div>
            <div><dt>Yağış olasılığı</dt><dd>%{Math.round(weather.rain)}</dd></div>
          </dl>
          <a className="ft-console__source" href="https://open-meteo.com/" target="_blank" rel="noreferrer">Open-Meteo</a>
        </>
      ) : (
        <p className="ft-console__weather-state">
          {failed || !forecastUrl ? 'Hava bilgisi şu anda alınamıyor.' : 'Hava bilgisi alınıyor…'}
        </p>
      )}
    </aside>
  );
}
