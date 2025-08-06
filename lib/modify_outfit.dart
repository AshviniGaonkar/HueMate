import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

class ModifyOutfitPage extends StatefulWidget {
  const ModifyOutfitPage({super.key, required Uint8List originalImageBytes});

  @override
  State<ModifyOutfitPage> createState() => _ModifyOutfitPageState();
}

class _ModifyOutfitPageState extends State<ModifyOutfitPage> {
  File? _avatarImage;
  File? _clothingImage;
  File? _backgroundImage;

  Uint8List? _modifiedImageBytes;
  bool _isLoading = false;

  double? _originalRating;
  double? _modifiedRating;

  final picker = ImagePicker();

  String? _selectedSex;
  String? _avatarPrompt;
  String? _backgroundPrompt;
  int? _seed;

  Future<void> pickImage(Function(File) onSelected) async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      onSelected(File(picked.path));
    }
  }

  Future<void> uploadAndModifyOutfit() async {
    if (_avatarImage == null || _clothingImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select both avatar and clothing images.")),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _modifiedImageBytes = null;
    });

    try {
      final uri = Uri.parse("https://try-on-diffusion.p.rapidapi.com/try-on-file");

      String getMimeType(String path) {
        final ext = path.split('.').last.toLowerCase();
        switch (ext) {
          case 'png':
            return 'image/png';
          case 'webp':
            return 'image/webp';
          case 'jpeg':
          case 'jpg':
          default:
            return 'image/jpeg';
        }
      }

      http.MultipartRequest request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          "X-RapidAPI-Key": "c995e5b797mshc033332c3e25b4bp1497a1jsnb09f3804803f",
          "X-RapidAPI-Host": "try-on-diffusion.p.rapidapi.com",
        })
        ..files.add(await http.MultipartFile.fromPath(
          "avatar_image",
          _avatarImage!.path,
          contentType: MediaType.parse(getMimeType(_avatarImage!.path)),
        ))
        ..files.add(await http.MultipartFile.fromPath(
          "clothing_image",
          _clothingImage!.path,
          contentType: MediaType.parse(getMimeType(_clothingImage!.path)),
        ));

      if (_backgroundImage != null) {
        request.files.add(await http.MultipartFile.fromPath(
          "background_image",
          _backgroundImage!.path,
          contentType: MediaType.parse(getMimeType(_backgroundImage!.path)),
        ));
      }

      if (_selectedSex != null) {
        request.fields["sex"] = _selectedSex!;
      }

      if (_avatarPrompt != null && _avatarPrompt!.trim().isNotEmpty) {
        request.fields["avatar_prompt"] = _avatarPrompt!;
      }

      if (_backgroundPrompt != null && _backgroundPrompt!.trim().isNotEmpty) {
        request.fields["background_prompt"] = _backgroundPrompt!;
      }

      if (_seed != null && _seed! >= 0) {
        request.fields["seed"] = _seed.toString();
      }

      final streamedResponse = await request.send().timeout(const Duration(seconds: 90));

      final contentType = streamedResponse.headers['content-type'] ?? '';

      if (streamedResponse.statusCode == 200) {
        if (contentType.contains("image")) {
          final bytes = await streamedResponse.stream.toBytes();
          setState(() {
            _modifiedImageBytes = bytes;
          });
        } else if (contentType.contains("application/json")) {
          final response = await http.Response.fromStream(streamedResponse);
          final data = jsonDecode(response.body);

          if (data.containsKey("output") && data["output"] is String) {
            final imageUrl = data["output"];
            final imageResp = await http.get(Uri.parse(imageUrl));
            if (imageResp.statusCode == 200) {
              setState(() {
                _modifiedImageBytes = imageResp.bodyBytes;
              });
            } else {
              throw Exception("Failed to download generated image.");
            }
          } else {
            throw Exception("Output image URL not found.");
          }
        } else {
          throw Exception("Unexpected response type: $contentType");
        }
      } else {
        final errorResp = await http.Response.fromStream(streamedResponse);
        throw Exception("Error ${streamedResponse.statusCode}: ${errorResp.body}");
      }
    } on TimeoutException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Request timed out. Try again.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Upload failed: $e")),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget ratingSlider({required double? value, required void Function(double) onChanged}) {
    return Slider(
      min: 1,
      max: 5,
      divisions: 4,
      value: value ?? 3,
      onChanged: onChanged,
      label: "${value?.toStringAsFixed(1) ?? '3.0'} ★",
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Virtual Try-On')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => pickImage((file) => setState(() => _avatarImage = file)),
                      child: const Text('Pick Avatar Image'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => pickImage((file) => setState(() => _clothingImage = file)),
                      child: const Text('Pick Clothing Image'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => pickImage((file) => setState(() => _backgroundImage = file)),
                child: const Text('Optional: Pick Background Image'),
              ),
              const SizedBox(height: 10),
              DropdownButton<String>(
                hint: const Text("Optional: Select Gender"),
                value: _selectedSex,
                onChanged: (value) => setState(() => _selectedSex = value),
                items: const [
                  DropdownMenuItem(value: "male", child: Text("Male")),
                  DropdownMenuItem(value: "female", child: Text("Female")),
                ],
              ),
              TextField(
                decoration: const InputDecoration(labelText: "Optional: Avatar Prompt"),
                onChanged: (val) => _avatarPrompt = val,
              ),
              TextField(
                decoration: const InputDecoration(labelText: "Optional: Background Prompt"),
                onChanged: (val) => _backgroundPrompt = val,
              ),
              TextField(
                decoration: const InputDecoration(labelText: "Optional: Seed (number)"),
                keyboardType: TextInputType.number,
                onChanged: (val) {
                  final parsed = int.tryParse(val);
                  _seed = parsed != null && parsed >= 0 ? parsed : null;
                },
              ),
              const SizedBox(height: 20),
              if (_avatarImage != null) ...[
                const Text("🧍 Avatar Image:"),
                Image.file(_avatarImage!, height: 150),
              ],
              if (_clothingImage != null) ...[
                const SizedBox(height: 10),
                const Text("👕 Clothing Image:"),
                Image.file(_clothingImage!, height: 150),
              ],
              const SizedBox(height: 10),
              if (_avatarImage != null && _clothingImage != null) ...[
                const Text("Rate the original outfit:"),
                ratingSlider(
                  value: _originalRating,
                  onChanged: (val) => setState(() => _originalRating = val),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : uploadAndModifyOutfit,
                        child: _isLoading
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                            : const Text('Generate Outfit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isLoading
                          ? null
                          : () {
                        setState(() {
                          _avatarImage = null;
                          _clothingImage = null;
                          _backgroundImage = null;
                          _modifiedImageBytes = null;
                          _originalRating = null;
                          _modifiedRating = null;
                          _selectedSex = null;
                          _avatarPrompt = null;
                          _backgroundPrompt = null;
                          _seed = null;
                        });
                      },
                      child: const Text("Reset"),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              if (_modifiedImageBytes != null) ...[
                const Text("🎉 Try-On Result:"),
                const SizedBox(height: 10),
                Image.memory(
                  _modifiedImageBytes!,
                  height: 300,
                  errorBuilder: (_, __, ___) => const Text("❌ Failed to load modified image."),
                ),
                const SizedBox(height: 10),
                const Text("Rate the modified outfit:"),
                ratingSlider(
                  value: _modifiedRating,
                  onChanged: (val) => setState(() => _modifiedRating = val),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
