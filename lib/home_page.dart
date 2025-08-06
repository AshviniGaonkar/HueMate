import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _weatherDescription;
  double? _temperature;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchWeather();
  }

  Future<void> _fetchWeather() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _error = "❗ Location services are disabled.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        permission = await Geolocator.requestPermission();
        if (permission != LocationPermission.always &&
            permission != LocationPermission.whileInUse) {
          setState(() => _error = "❗ Location permission denied.");
          return;
        }
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      const apiKey = '536781762c30ef039f4c9bd7f873b7b3'; // 🔑 Your OpenWeather API Key
      final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather?lat=${position.latitude}&lon=${position.longitude}&appid=$apiKey&units=metric',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final temp = data['main']['temp'];
        final description = data['weather'][0]['description']?.toLowerCase();

        setState(() {
          _temperature = temp.toDouble();
          _weatherDescription = description ?? '';
          _error = null;
        });
      } else {
        setState(() => _error = "❗ Failed to load weather data.");
      }
    } catch (e) {
      debugPrint("Weather fetch error: $e");
      setState(() => _error = "❗ Error fetching weather.");
    }
  }

  String getOutfitSuggestion() {
    if (_weatherDescription == null || _temperature == null) {
      return "⏳ Fetching suggestion...";
    }

    if (_weatherDescription!.contains("rain")) {
      return "🌧 Try a waterproof jacket, boots, and dark tones.";
    } else if (_weatherDescription!.contains("cloud")) {
      return "☁️ Go for a light jacket with soft neutral colors.";
    } else if (_temperature! >= 30) {
      return "☀️ Breathable cotton clothes in light pastel shades.";
    } else if (_temperature! <= 15) {
      return "❄️ Warm layers, wool sweaters, and earthy tones.";
    } else if (_weatherDescription!.contains("haze")) {
      return "🌫 Light scarf, full sleeves, and subtle colors.";
    } else {
      return "🌤 Casual outfit with light jacket and neutral tones.";
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Welcome to vastraAI'),
        backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pop(context);
            },
          )
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.deepPurple,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Hello, ${user?.displayName ?? 'User'} 👋",
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Welcome back to your color journey 🎨",
                  style: TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 16),
                if (_error != null)
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 14),
                  )
                else if (_temperature != null && _weatherDescription != null) ...[
                  Text(
                    "🌡 ${_temperature!.toStringAsFixed(1)}°C | ${_weatherDescription!.toUpperCase()}",
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "👕 Outfit Suggestion: ${getOutfitSuggestion()}",
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ]
              ],
            ),
          ),
          const SizedBox(height: 30),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              crossAxisSpacing: 20,
              mainAxisSpacing: 20,
              children: [

                _buildCard(
                  context,
                  title: "Weather Forecast",
                  icon: Icons.cloud_circle_outlined,
                  color: Colors.orange,
                  route: '/outfit-generator',
                ),
                _buildCard(
                  context,
                  title: "Results",
                  icon: Icons.analytics_outlined,
                  color: Colors.blueAccent,
                  route: '/results',
                ),
                _buildCard(
                  context,
                  title: "Analyze",
                  icon: Icons.camera_alt,
                  color: Colors.teal,
                  route: '/saved',
                ),
                _buildCard(
                  context,
                  title: "Settings",
                  icon: Icons.settings,
                  color: Colors.purple,
                  route: '/settings',
                ),
                _buildCard(
                  context,
                  title: "Outfit Generator",
                  icon: Icons.checkroom,
                  color: Colors.orange,
                  route: '/outfit-generator',
                ),
                _buildCard(
                  context,
                  title: "Premium",
                  icon: Icons.star,
                  color: Colors.green,
                  route: '/wardrobe',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Made with ❤️ by vastraAI',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildCard(
      BuildContext context, {
        required String title,
        required IconData icon,
        required Color color,
        required String route,
      }) {
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, route);
      },
      child: Container(
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.4), width: 1.5),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.2),
              child: Icon(icon, color: color, size: 30),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            )
          ],
        ),
      ),
    );
  }
}
