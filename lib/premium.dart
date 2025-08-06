import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
import 'gemini_service.dart';
import 'modify_outfit.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  Uint8List? _selectedImageBytes;
  String? _responseText;
  bool _isLoading = false;
  String? _error;
  bool _isModified = false;

  late GeminiService _geminiService;

  @override
  void initState() {
    super.initState();
    dotenv.load(fileName: ".env").then((_) {
      _geminiService = GeminiService();
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source);
      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _responseText = null;
          _error = null;
          _isModified = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = "Failed to pick image: $e";
      });
    }
  }

  Future<void> _getRating() async {
    if (_selectedImageBytes == null) {
      setState(() {
        _error = "Please pick or capture an outfit image first.";
        _responseText = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _responseText = null;
    });

    try {
      final feedback = await _geminiService.generateFeedback(
        imageBytes: _selectedImageBytes,
      );
      setState(() {
        _responseText = feedback;
        _isModified = false;
      });
    } catch (e) {
      setState(() {
        _error = "Failed to get feedback: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _modifyOutfit() async {
    if (_selectedImageBytes == null) return;

    final modifiedFeedback = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ModifyOutfitPage(
          originalImageBytes: _selectedImageBytes!,
        ),
      ),
    );

    if (modifiedFeedback is Map<String, dynamic>) {
      setState(() {
        _selectedImageBytes = modifiedFeedback['image'];
        _responseText = modifiedFeedback['feedback'];
        _isModified = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rate My Outfit'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        "Select or capture your outfit photo to get an AI rating and styling advice.",
                        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.photo),
                              label: const Text("Pick Image"),
                              onPressed: _isLoading
                                  ? null
                                  : () => _pickImage(ImageSource.gallery),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple.shade700,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.camera_alt),
                              label: const Text("Capture Photo"),
                              onPressed: _isLoading
                                  ? null
                                  : () => _pickImage(ImageSource.camera),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple.shade700,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (_selectedImageBytes != null)
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.deepPurple.withOpacity(0.3),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              )
                            ],
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: Image.memory(
                            _selectedImageBytes!,
                            height: 220,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: _isLoading ? null : _getRating,
                        icon: const Icon(Icons.rate_review),
                        label: _isLoading
                            ? const Text("Analyzing...")
                            : const Text("Get Rating"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 40, vertical: 14),
                          textStyle: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_responseText != null && !_isModified)
                        ElevatedButton.icon(
                          icon: const Icon(Icons.edit),
                          label: const Text("Modify Outfit & Re-rate"),
                          onPressed: _isLoading ? null : _modifyOutfit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple.shade400,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                          ),
                        ),
                      const SizedBox(height: 20),
                      if (_isLoading)
                        const CircularProgressIndicator(color: Colors.deepPurple),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                                color: Colors.red, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      if (_responseText != null)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.deepPurple.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border:
                            Border.all(color: Colors.deepPurple.shade200),
                          ),
                          child: Text(
                            _responseText!,
                            style:
                            theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
