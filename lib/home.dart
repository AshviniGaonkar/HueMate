// ignore_for_file: use_build_context_synchronously

import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'login_register_page.dart';
import 'settings_page.dart';
import 'home_page.dart';
import 'my_results.dart';
import 'premium.dart';

class ImageAnalyzer extends StatefulWidget {
  const ImageAnalyzer({super.key});

  @override
  State<ImageAnalyzer> createState() => _ImageAnalyzerState();
}

class _ImageAnalyzerState extends State<ImageAnalyzer> {
  int _currentIndex = 1;
  String _selectedFileName = '';
  Uint8List? _imageBytes;
  String generatedText = '';
  GenerativeModel? _model;
  String appVersion = '';
  String buildNumber = '';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _loadGeminiModel();
  }

  Future<void> _loadAppVersion() async {
    final info = await PackageInfo.fromPlatform();
    setState(() {
      appVersion = info.version;
      buildNumber = info.buildNumber;
    });
  }

  Future<void> _loadGeminiModel() async {
    await dotenv.load(fileName: ".env");
    final apiKey = dotenv.env['API_KEY'] ?? '';
    setState(() {
      _model = GenerativeModel(
        model: 'gemini-1.5-flash-latest',
        apiKey: apiKey,
        safetySettings: [
          SafetySetting(HarmCategory.harassment, HarmBlockThreshold.high),
          SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.high),
        ],
      );
    });
  }

  Future<void> _pickImageFromFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );
    if (result != null && result.files.isNotEmpty) {
      final file = result.files.first;
      final bytes = file.bytes ?? await File(file.path!).readAsBytes();
      setState(() {
        _selectedFileName = file.name;
        _imageBytes = bytes;
      });
    }
  }

  Future<void> _captureImageFromCamera() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      final picker = ImagePicker();
      final photo = await picker.pickImage(source: ImageSource.camera);
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        setState(() {
          _selectedFileName = photo.name;
          _imageBytes = bytes;
        });
      }
    } else {
      if (status.isPermanentlyDenied) await openAppSettings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Camera permission denied.")),
        );
      }
    }
  }

  Future<void> _analyzeImage() async {
    if (_imageBytes == null || _model == null) return;

    final prompt = TextPart("""
You're a professional color analysis expert. Please analyze the image and return the following:

Skin Tone: (e.g. Warm Fair, Neutral Olive, Cool Deep)
Season: (Spring, Summer, Autumn, Winter)
Palette: [6 exact color names like Coral Pink, Deep Teal, etc.]
Reasoning: (Briefly explain why these colors match the user's features)

Return in *this exact format*:
Skin Tone: ...
Season: ...
Palette: [Color1, Color2, ..., Color6]
Reasoning: ...
""");

    try {
      final response = await _model!.generateContent([
        Content.multi([
          DataPart('image/png', _imageBytes!),
          prompt,
        ]),
      ]);

      final resultText = response.text ?? "No response from Gemini model.";
      setState(() {
        generatedText = resultText;
      });

      final skinTone = _extractSkinTone(resultText);
      await _uploadToServer(resultText, skinTone);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to analyze image: $e")),
        );
      }
    }
  }

  String _extractSkinTone(String text) =>
      RegExp(r'Skin Tone(?: is|:)?\s*([\w ]+)', caseSensitive: false)
          .firstMatch(text)
          ?.group(1)
          ?.trim() ?? 'Unknown';

  String _extractSeason(String text) =>
      RegExp(r'Season(?: is|:)?\s*(\w+)', caseSensitive: false)
          .firstMatch(text)
          ?.group(1)
          ?.trim() ?? 'Unknown';

  List<String> _extractPaletteColors(String text) =>
      RegExp(r'Palette\s*:\s*\[([^\]]+)]', caseSensitive: false)
          .firstMatch(text)
          ?.group(1)
          ?.split(',')
          .map((e) => e.trim())
          .toList() ?? [];

  String _extractReasoning(String text) =>
      RegExp(r'Reasoning\s*:\s*(.+)', dotAll: true)
          .firstMatch(text)
          ?.group(1)
          ?.trim() ?? '';

  Future<void> _uploadToServer(String result, String skinTone) async {
    final url = Uri.parse('http://192.168.1.8/upload.php');
    final timestamp = DateTime.now().toIso8601String();
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid;

    if (uid == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("User not logged in.")),
        );
      }
      return;
    }

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
    }

    try {
      final payload = {
        "imageUrl": _selectedFileName.isNotEmpty ? _selectedFileName : "unknown_image.png",
        "result": result,
        "timestamp": timestamp,
        "skinTone": skinTone,
        "firebase_uid": uid,
      };

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));

      if (mounted) Navigator.pop(context);

      final contentType = response.headers['content-type'] ?? "";
      if (response.statusCode == 200 && contentType.contains("application/json")) {
        final res = jsonDecode(response.body);
        if (res["status"] == "success") {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("✅ Data uploaded successfully!")),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("❌ Server error: ${res["message"]}")),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("⚠️ Unexpected server response:\n${response.body}")),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("⚠️ Error uploading data: $e")),
      );
    }
  }

  Color _getColorFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains("red")) return Colors.red;
    if (lower.contains("blue")) return Colors.blue;
    if (lower.contains("green")) return Colors.green;
    if (lower.contains("yellow")) return Colors.yellow;
    if (lower.contains("orange")) return Colors.orange;
    if (lower.contains("pink")) return Colors.pink;
    if (lower.contains("purple")) return Colors.purple;
    if (lower.contains("brown")) return Colors.brown;
    if (lower.contains("black")) return Colors.black;
    if (lower.contains("white")) return Colors.white;
    if (lower.contains("gray") || lower.contains("grey")) return Colors.grey;
    return Colors.grey.shade300;
  }

  Widget _buildResultUI() {
    final season = _extractSeason(generatedText);
    final palette = _extractPaletteColors(generatedText);
    final reasoning = _extractReasoning(generatedText);
    final skinTone = _extractSkinTone(generatedText);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("🎨 Skin Tone: $skinTone", style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        Text("🧣 Season: $season",
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: Colors.deepPurple)),
        const SizedBox(height: 20),
        const Text("🌟 Gemini Reasoning:",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(reasoning, style: const TextStyle(fontSize: 14)),
        const SizedBox(height: 30),
        const Text("✔️ Best Colors:",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: palette
              .map((color) => Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getColorFromName(color),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.black12),
                ),
              ),
              const SizedBox(height: 4),
              Text(color, style: const TextStyle(fontSize: 10)),
            ],
          ))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildCurrentPage() {
    switch (_currentIndex) {
      case 0:
        return HomePage();
      case 1:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(onPressed: _pickImageFromFile, child: const Text("Pick Image")),
                  ElevatedButton(onPressed: _captureImageFromCamera, child: const Text("Capture Image")),
                ],
              ),
              const SizedBox(height: 10),
              if (_selectedFileName.isNotEmpty) Text("Selected: $_selectedFileName"),
              const SizedBox(height: 10),
              if (_imageBytes != null) Image.memory(_imageBytes!, height: 200),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _analyzeImage, child: const Text("Analyze Image")),
              const SizedBox(height: 20),
              if (generatedText.isNotEmpty)
                Expanded(child: SingleChildScrollView(child: _buildResultUI())),
            ],
          ),
        );
      case 2:
        return MyResultsPage();
      case 3:
        return PremiumPage();
      default:
        return const Center(child: Text("Page not found"));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text("Color Analysis App"),
        backgroundColor: Colors.deepPurple,
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(user?.displayName ?? "No name"),
              accountEmail: Text(user?.email ?? "No email"),
              currentAccountPicture: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/user1.jpg',
                  fit: BoxFit.cover,
                  width: 72,
                  height: 72,
                ),
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Colors.deepPurple, Colors.purpleAccent]),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text("Home"),
              onTap: () => setState(() => _currentIndex = 0),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text("Analyze New Image"),
              onTap: () => setState(() => _currentIndex = 1),
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text("My Results"),
              onTap: () => setState(() => _currentIndex = 2),
            ),
            ListTile(
              leading: const Icon(Icons.star),
              title: const Text("Premium"),
              onTap: () => setState(() => _currentIndex = 3),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text("Settings"),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text("Logout"),
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (mounted) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginRegisterPage()));
                }
              },
            ),
            const Divider(),
            ListTile(
              title: Center(
                child: Text("v$appVersion ($buildNumber)", style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ),
              onTap: () {},
            ),
          ],
        ),
      ),
      body: _buildCurrentPage(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.camera_alt), label: "Analyze"),
          BottomNavigationBarItem(icon: Icon(Icons.image), label: "Results"),
          BottomNavigationBarItem(icon: Icon(Icons.star), label: "Premium"),
        ],
      ),
    );
  }
}
