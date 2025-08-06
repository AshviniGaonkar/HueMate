import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:typed_data';

class GeminiService {
  late final GenerativeModel _model;

  GeminiService() {
    final apiKey = dotenv.env['API_KEY'] ?? '';
    _model = GenerativeModel(
      model: 'gemini-1.5-flash-latest',
      apiKey: apiKey,
      safetySettings: [
        SafetySetting(HarmCategory.harassment, HarmBlockThreshold.high),
        SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.high),
      ],
    );
  }

  /// Generates feedback based on an outfit image and optional prompt.
  Future<String> generateFeedback({
    Uint8List? imageBytes,
    String? prompt,
  }) async {
    final String textPrompt = """
You are a friendly, professional fashion expert.

Please rate the outfit shown in the image${(prompt != null && prompt.isNotEmpty) ? ' and described as: "$prompt"' : ''} on a scale of 1 to 10.

Respond in the following format:

Rating: X/10  
Explanation: (1-2 sentences)  
Styling Advice: (3-4 sentences, encouraging and helpful)

Be concise and kind.
""";

    try {
      final List<Content> contents = [];

      if (imageBytes != null) {
        contents.add(Content.data('image/png', imageBytes));
      }

      contents.add(Content.text(textPrompt));

      final response = await _model.generateContent(contents);
      return response.text ?? "No feedback generated.";
    } catch (e) {
      throw Exception('Gemini API error (generateFeedback): $e');
    }
  }

  /// Generates feedback for a modified outfit.
  Future<String> modifyAndRateOutfit({
    required Uint8List modifiedImageBytes,
    String? modifiedPrompt,
  }) async {
    final String updatedPrompt = """
A user has modified their outfit and wants updated styling feedback.

Please evaluate the new outfit${(modifiedPrompt != null && modifiedPrompt.isNotEmpty) ? ' described as "$modifiedPrompt"' : ''} using the same format:

Rating: X/10  
Explanation: (1-2 sentences)  
Styling Advice: (3-4 sentences, encouraging and helpful)
""";

    try {
      final List<Content> contents = [
        Content.data('image/png', modifiedImageBytes),
        Content.text(updatedPrompt),
      ];

      final response = await _model.generateContent(contents);
      return response.text ?? "No feedback generated for the modified outfit.";
    } catch (e) {
      throw Exception('Gemini API error (modifyAndRateOutfit): $e');
    }
  }
}
