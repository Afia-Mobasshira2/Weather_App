import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  final _searchCtr = TextEditingController(text: "Dhaka");

  bool _loading = false;
  String? _error;
  String? _resolvedCity;

  // Current weather
  double? _tempC;
  double? _windKph;
  int? _wCode;
  String? _wText;

  // Hourly
  List<_Hourly> _hourlies = [];

  // Daily
  List<_Daily> _dailies = [];

  // ----------------------------------------------------------
  //  GEOCODING
  // ----------------------------------------------------------
  Future<({String city, double lat, double lon})> geoLocation(String city) async {
    final url = Uri.parse(
        "https://geocoding-api.open-meteo.com/v1/search?name=$city&count=1&format=json");

    final res = await http.get(url);

    if (res.statusCode != 200) throw Exception("Geocoding failed");

    final data = jsonDecode(res.body);

    final results = (data["results"] as List?) ?? [];
    if (results.isEmpty) throw Exception("City not found");

    final first = results.first;
    final lat = (first["latitude"] as num).toDouble();
    final lon = (first["longitude"] as num).toDouble();
    final name = "${first["name"]}, ${first["country"]}";

    return (city: name, lat: lat, lon: lon);
  }

  // ----------------------------------------------------------
  //  FETCH WEATHER DATA
  // ----------------------------------------------------------
  Future<void> _fetch(String city) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final geo = await geoLocation(city);

      final url = Uri.parse(
          "https://api.open-meteo.com/v1/forecast"
          "?latitude=${geo.lat}"
          "&longitude=${geo.lon}"
          "&current=temperature_2m,weather_code,wind_speed_10m"
          "&hourly=temperature_2m,weather_code,wind_speed_10m"
          "&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset"
          "&forecast_days=10"
          "&timezone=Asia%2FDhaka");

      final res = await http.get(url);
      if (res.statusCode != 200) throw Exception("Weather fetch failed");

      final data = jsonDecode(res.body);

      // CURRENT
      final current = data["current"];
      _tempC = (current["temperature_2m"] as num).toDouble();
      _windKph = (current["wind_speed_10m"] as num).toDouble();
      _wCode = (current["weather_code"] as num).toInt();
      _wText = _codeToText(_wCode);

      // HOURLY
      final hourly = data["hourly"];
      final times = List<String>.from(hourly["time"]);
      final temps = List<num>.from(hourly["temperature_2m"]);
      final codes = List<num>.from(hourly["weather_code"]);

      _hourlies = List.generate(
        times.length,
        (i) => _Hourly(
          DateTime.parse(times[i]),
          temps[i].toDouble(),
          codes[i].toInt(),
        ),
      );

      // DAILY
      final daily = data["daily"];
      final dTimes = List<String>.from(daily["time"]);
      final tMin = List<num>.from(daily["temperature_2m_min"]);
      final tMax = List<num>.from(daily["temperature_2m_max"]);

      _dailies = List.generate(
        dTimes.length,
        (i) => _Daily(
          DateTime.parse(dTimes[i]),
          tMin[i].toDouble(),
          tMax[i].toDouble(),
        ),
      );

      setState(() {
        _resolvedCity = geo.city;
      });

    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  // ----------------------------------------------------------
  //  WEATHER CODE → TEXT
  // ----------------------------------------------------------
  String _codeToText(int? c) {
    if (c == null) return "--";

    if (c == 0) return "Clear Sky";
    if ([1, 2, 3].contains(c)) return "Mainly Clear";
    if ([45, 48].contains(c)) return "Fog";
    if ([51, 53, 55, 56, 57].contains(c)) return "Drizzle";
    if ([61, 63, 65, 66, 67].contains(c)) return "Rain";
    if ([71, 73, 75, 77].contains(c)) return "Snow";
    if ([80, 81, 82].contains(c)) return "Rain Showers";
    if ([85, 86].contains(c)) return "Snow Showers";
    if (c == 95) return "Thunderstorm";
    if ([96, 99].contains(c)) return "Thunderstorm / Hail";

    return "Cloudy";
  }

  IconData _codeToIcon(int? c) {
    if (c == 0) return Icons.sunny;
    if ([1, 2, 3].contains(c)) return Icons.cloud;
    if ([45, 48].contains(c)) return Icons.foggy;
    if ([61, 63, 65].contains(c)) return Icons.water_drop;
    if ([80, 81, 82].contains(c)) return Icons.water;
    return Icons.cloud;
  }

  @override
  void initState() {
    super.initState();
    _fetch("Dhaka");
  }

  // ----------------------------------------------------------
  //  UI
  // ----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 118, 166, 250),
      body: RefreshIndicator(
        onRefresh: () => _fetch(_searchCtr.text),
        
        child: 
        ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // SEARCH BAR
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtr,
                    onSubmitted: (v) => _fetch(v),
                    decoration: const InputDecoration(
                      labelText: "Enter city",
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: _loading ? null : () => _fetch(_searchCtr.text),
                    child: const Text("Go"))
              ],
            ),

            const SizedBox(height: 16),
            if (_loading) const LinearProgressIndicator(),

            if (_error != null)
              Text(_error!,
                  style: const TextStyle(color: Colors.red, fontSize: 16)),

            const SizedBox(height: 16),

            // CITY NAME
            if (_resolvedCity != null)
              Center(
                child: Column(
                  children: [
                    Text("Weather for",
                        style: TextStyle(color: Colors.grey[600])),
                    Text(_resolvedCity!,
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // CURRENT WEATHER
            if (_tempC != null)
              Center(
                child: Text(
                  "${_tempC!.toStringAsFixed(0)}°C",
                  style: const TextStyle(
                      fontSize: 90, fontWeight: FontWeight.bold),
                ),
              ),

            if (_wText != null)
              Center(child: Text(_wText!, style: const TextStyle(fontSize: 18))),

            if (_windKph != null)
              Center(
                  child: Text("Wind: $_windKph km/h",
                      style: const TextStyle(fontSize: 16))),

            const SizedBox(height: 24),

            // ----------------------------------------------------------
            // HOURLY
            // ----------------------------------------------------------
            if (_hourlies.isNotEmpty)
              const Text("Hourly Forecast",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),

            const SizedBox(height: 12),

            if (_hourlies.isNotEmpty)
              SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _hourlies.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) {
                    final h = _hourlies[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(i == 0 ? "Now" : "${h.t.hour}:00"),
                        Icon(_codeToIcon(h.code)),
                        Text("${h.temp.toStringAsFixed(0)}°C"),
                      ],
                    );
                  },
                ),
              ),

            const SizedBox(height: 32),

            // ----------------------------------------------------------
            // DAILY 10-DAY
            // ----------------------------------------------------------
            if (_dailies.isNotEmpty)
              const Text("10-Day Forecast",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),

            const SizedBox(height: 12),

            ..._dailies.map((d) {
              return Card(
                child: ListTile(
                  leading: Text(
                    "${d.date.day}/${d.date.month}",
                    style: const TextStyle(fontSize: 18),
                  ),
                  title: Text(
                      "High: ${d.tMax.toStringAsFixed(0)}°C   Low: ${d.tMin.toStringAsFixed(0)}°C"),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _Hourly {
  final DateTime t;
  final double temp;
  final int code;

  _Hourly(this.t, this.temp, this.code);
}

class _Daily {
  final DateTime date;
  final double tMin, tMax;

  _Daily(this.date, this.tMin, this.tMax);
}
