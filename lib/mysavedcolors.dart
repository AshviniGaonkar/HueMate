import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MySavedColorsPage extends StatefulWidget {
  const MySavedColorsPage({super.key});

  @override
  State<MySavedColorsPage> createState() => _MySavedColorsPageState();
}

class _MySavedColorsPageState extends State<MySavedColorsPage> {
  Set<String> favoriteColors = {};

  final List<Map<String, dynamic>> savedColors = [
    {
      "skinTone": "Cool Winter",
      "bestColors": {
        "Cyan": Colors.cyan,
        "Blue Accent": Colors.blueAccent,
        "Purple": Colors.purple,
        "White": Colors.white,
        "Black": Colors.black,
      },
      "avoidColors": {
        "Orange": Colors.orange,
        "Yellow": Colors.yellow,
        "Brown": Colors.brown,
        "Peach": Color(0xFFFFE5B4),
        "Beige": Color(0xFFF5F5DC),
      }
    },
    {
      "skinTone": "Warm Spring",
      "bestColors": {
        "Orange Accent": Colors.orangeAccent,
        "Coral": Color(0xFFFF7F50),
        "Yellow Accent": Colors.yellowAccent,
        "Lime": Colors.lime,
        "Teal": Colors.teal,
      },
      "avoidColors": {
        "Gray": Colors.grey,
        "Cool Blue": Color(0xFF7EC8E3),
        "Purple": Colors.purple,
        "Black": Colors.black,
        "Navy": Color(0xFF000080),
      }
    },
  ];

  @override
  void initState() {
    super.initState();
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      favoriteColors = prefs.getStringList('favoriteColors')?.toSet() ?? {};
    });
  }

  Future<void> toggleFavorite(String colorName) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (favoriteColors.contains(colorName)) {
        favoriteColors.remove(colorName);
      } else {
        favoriteColors.add(colorName);
      }
      prefs.setStringList('favoriteColors', favoriteColors.toList());
    });
  }

  Widget buildColorPalette(Map<String, Color> namedColors) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: namedColors.entries.map((entry) {
        final name = entry.key;
        final color = entry.value;
        final isFavorite = favoriteColors.contains(name);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black26),
                  ),
                ),
                Positioned(
                  right: -10,
                  top: -10,
                  child: IconButton(
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.red : Colors.grey,
                      size: 18,
                    ),
                    onPressed: () => toggleFavorite(name),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: 60,
              child: Text(
                name,
                style: const TextStyle(fontSize: 12),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Saved Colors")),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: savedColors.length,
        itemBuilder: (context, index) {
          final colorSet = savedColors[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "🎨 ${colorSet["skinTone"]} Palette",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 12),
                  const Text("✅ Best Colors:", style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  buildColorPalette(colorSet["bestColors"]),
                  const SizedBox(height: 16),
                  const Text("🚫 Avoid Colors:", style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  buildColorPalette(colorSet["avoidColors"]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
