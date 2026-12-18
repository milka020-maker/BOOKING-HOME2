import 'dart:convert';
import 'dart:io';

class OpenMeteoWeatherService {
  static const cities = <String, List<double>>{
    'Бухара': [39.7747, 64.4286],
    'Самарканд': [39.6542, 66.9597],
    'Ташкент': [41.2995, 69.2401],
  };

  static Future<Map<String, dynamic>> fetch(String city) async {
    final coordinates = cities[city];
    if (coordinates == null) throw ArgumentError.value(city, 'city', 'Неизвестный город');
    final query = <String, String>{
      'latitude': coordinates[0].toString(),
      'longitude': coordinates[1].toString(),
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,pressure_msl',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum',
      'forecast_days': '7',
      'timezone': 'Asia/Tashkent',
    };
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', query);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException('Open-Meteo HTTP ${response.statusCode}: ${body.substring(0, body.length > 240 ? 240 : body.length)}');
      }
      final data = jsonDecode(body) as Map<String, dynamic>;
      final current = Map<String, dynamic>.from(data['current'] as Map);
      final daily = Map<String, dynamic>.from(data['daily'] as Map);
      final dates = (daily['time'] as List? ?? const []).cast<String>();
      final codes = (daily['weather_code'] as List? ?? const []);
      final mins = (daily['temperature_2m_min'] as List? ?? const []);
      final maxs = (daily['temperature_2m_max'] as List? ?? const []);
      final rain = (daily['precipitation_sum'] as List? ?? const []);
      final forecasts = <Map<String, dynamic>>[];
      for (var i = 0; i < dates.length && i < 7; i++) {
        final code = (i < codes.length ? codes[i] : null) as num?;
        forecasts.add({
          'date': dates[i],
          'condition': condition(code?.toInt()),
          'temp_min': (i < mins.length ? mins[i] : null),
          'temp_max': (i < maxs.length ? maxs[i] : null),
          'precipitation_mm': (i < rain.length ? rain[i] : null),
        });
      }
      if (forecasts.length != 7) throw const FormatException('Источник вернул неполный прогноз: ожидалось 7 дней');
      final temp = current['temperature_2m'] as num?;
      final feels = current['apparent_temperature'] as num?;
      final humidity = current['relative_humidity_2m'] as num?;
      final wind = current['wind_speed_10m'] as num?;
      final pressure = current['pressure_msl'] as num?;
      return {
        'city': city,
        'provider': 'Open-Meteo',
        'observed_at': DateTime.now().toIso8601String(),
        'fact': {
          'temp': temp?.round(),
          'feels_like': feels?.round(),
          'condition': condition((current['weather_code'] as num?)?.toInt()),
          'wind_speed': wind == null ? null : (wind / 3.6).toStringAsFixed(1),
          'humidity': humidity?.round(),
          'pressure_mm': pressure == null ? null : (pressure * 0.750062).round(),
        },
        'forecasts': forecasts,
      };
    } finally {
      client.close(force: true);
    }
  }

  static String condition(int? code) {
    if (code == null) return 'cloudy';
    if (code == 0) return 'clear';
    if (code == 1) return 'partly-cloudy';
    if (code == 2) return 'cloudy';
    if (code == 3) return 'overcast';
    if (code == 45 || code == 48) return 'fog';
    if (code >= 51 && code <= 57) return 'drizzle';
    if (code >= 61 && code <= 67) return code >= 65 ? 'heavy-rain' : 'light-rain';
    if (code >= 71 && code <= 77) return code >= 75 ? 'heavy-snow' : 'light-snow';
    if (code >= 80 && code <= 82) return 'showers';
    if (code == 85 || code == 86) return 'snow-showers';
    if (code >= 95) return 'thunderstorm';
    return 'cloudy';
  }
}
