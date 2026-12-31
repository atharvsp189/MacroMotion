import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../config/llm_config.dart';
import '../memory/memory_service.dart';
import '../security/ai_config_store.dart';
import '../units/metrics.dart';
import 'gemini_models.dart';

class GeminiException implements Exception {
  const GeminiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class GeminiClient {
  GeminiClient({
    required this.configStore,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final AiConfigStore configStore;
  final http.Client _http;

  Future<Map<String, dynamic>> _generate({
    required String model,
    required List<Map<String, dynamic>> parts,
    required bool expectJson,
  }) async {
    final config = await configStore.load();
    if (!config.hasKey) {
      throw const GeminiException(
        'No Gemini API key configured. Add it in Settings → Gemini & speech',
      );
    }

    final uri = Uri.parse('${LlmConfig.baseUrl}/models/$model:generateContent');
    final generationConfig = <String, dynamic>{
      'temperature': LlmConfig.temperature,
      if (expectJson) 'responseMimeType': 'application/json',
    };

    final body = jsonEncode({
      'contents': [
        {'parts': parts},
      ],
      'generationConfig': generationConfig,
    });

    http.Response response;
    try {
      response = await _http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': config.apiKey,
            },
            body: body,
          )
          .timeout(LlmConfig.requestTimeout);
    } on TimeoutException {
      throw const GeminiException(
        'Gemini timed out. Save as draft or enter manually.',
      );
    } on SocketException {
      throw const GeminiException(
        'No internet connection. Save as draft or enter manually.',
      );
    } catch (e) {
      throw GeminiException('Network error: $e');
    }

    if (response.statusCode != 200) {
      String detail = 'HTTP ${response.statusCode}';
      try {
        final err = jsonDecode(response.body);
        if (err is Map &&
            err['error'] is Map &&
            err['error']['message'] != null) {
          detail = err['error']['message'].toString();
        }
      } catch (_) {}
      throw GeminiException('Gemini API error: $detail');
    }

    return extractJsonPayload(response.body);
  }

  static String extractTextPayload(String responseBody) {
    final decoded = jsonDecode(responseBody);
    final candidates = decoded is Map ? decoded['candidates'] : null;
    if (candidates is! List || candidates.isEmpty) {
      throw const GeminiException('Gemini returned an empty response.');
    }
    final content = candidates.first['content'];
    final parts = content is Map ? content['parts'] : null;
    if (parts is! List || parts.isEmpty) {
      throw const GeminiException('Gemini response had no text content.');
    }
    return (parts.first['text'] ?? '').toString().trim();
  }

  static Map<String, dynamic> extractJsonPayload(String responseBody) {
    var text = extractTextPayload(responseBody);
    if (text.startsWith('```')) {
      text = text
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    final parsed = jsonDecode(text);
    if (parsed is Map<String, dynamic>) return parsed;
    if (parsed is Map) return Map<String, dynamic>.from(parsed);
    throw const GeminiException('Gemini did not return a JSON object.');
  }

  static String mimeTypeForAudioPath(String filePath) {
    switch (p.extension(filePath).toLowerCase()) {
      case '.wav':
        return 'audio/wav';
      case '.mp3':
        return 'audio/mp3';
      case '.ogg':
        return 'audio/ogg';
      case '.flac':
        return 'audio/flac';
      case '.aac':
        return 'audio/aac';
      case '.m4a':
      case '.mp4':
      default:
        return 'audio/mp4';
    }
  }

  Future<bool> testConnection() async {
    final config = await configStore.load();
    final json = await _generate(
      model: config.model,
      parts: const [
        {'text': 'Return strictly this JSON object: {"ok": true}'},
      ],
      expectJson: true,
    );
    return json['ok'] == true;
  }

  /// Transcribes recorded speech audio using Gemini multimodal STT.
  Future<String> transcribeAudio(
    File audioFile, {
    String contextHint = 'gym workout',
  }) async {
    if (!await audioFile.exists()) {
      throw const GeminiException('Recorded audio file was not found.');
    }
    final bytes = await audioFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const GeminiException('Recorded audio was empty. Try again.');
    }
    final config = await configStore.load();
    final domainRules = contextHint == 'food'
        ? 'Preserve food names, quantities, weights, grams, cups, bowls, cooking style, and drinks exactly as spoken.'
        : 'Preserve exercise names, sets, reps, weights, durations, distances, and units (kg, lbs, each, warmup) exactly as spoken.';
    final json = await _generate(
      model: config.sttModel,
      parts: [
        {
          'text': '''
Transcribe this $contextHint audio accurately into plain text.
$domainRules
Do not add extra commentary.
Return strictly JSON: {"transcript": "string"}
''',
        },
        {
          'inlineData': {
            'mimeType': mimeTypeForAudioPath(audioFile.path),
            'data': base64Encode(bytes),
          },
        },
      ],
      expectJson: true,
    );
    final transcript = (json['transcript'] ?? '').toString().trim();
    if (transcript.isEmpty) {
      throw const GeminiException(
        'Gemini could not detect speech in the recording. Please try again.',
      );
    }
    return transcript;
  }

  static String mimeTypeForImagePath(String filePath) {
    switch (p.extension(filePath).toLowerCase()) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.heif':
        return 'image/heif';
      case '.jpg':
      case '.jpeg':
      default:
        return 'image/jpeg';
    }
  }

  /// Extracts body composition metrics from an InBody or lab report photo.
  Future<ParsedInBodyResult> parseInBodyReport(File imageFile) async {
    if (!await imageFile.exists()) {
      throw const GeminiException('Report photo was not found.');
    }
    final bytes = await imageFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const GeminiException('Report photo was empty.');
    }
    final config = await configStore.load();
    const prompt = '''
You are a precise medical/fitness report reader. Extract body composition metrics from this InBody or smart-scale report photo.

Return strictly JSON matching this shape (use null for any field not clearly visible):
{
  "weight_kg": number_or_null,
  "height_cm": number_or_null,
  "body_fat_pct": number_or_null,
  "skeletal_muscle_kg": number_or_null,
  "visceral_fat_level": number_or_null,
  "bmr_kcal": number_or_null,
  "body_water_pct": number_or_null,
  "measured_date": "YYYY-MM-DD or null",
  "notes": "short note about conversions (e.g. TBW L to %) or extra values like InBody score"
}
Rules:
- Use metric units (kg, cm, kcal). Convert lbs to kg (* 0.453592) if printed in lbs.
- For body_fat_pct, look for PBF / Percent Body Fat.
- For skeletal_muscle_kg, look for SMM / Skeletal Muscle Mass.
- For visceral_fat_level, look for Visceral Fat Level.
- For bmr_kcal, look for Basal Metabolic Rate / BMR.
- If Total Body Water is printed in liters (L) rather than %, and weight_kg is visible, compute (TBW_L / weight_kg) * 100 rounded to 1 decimal and mention it in notes.
- Do not guess unreadable digits; return null instead.
''';
    final json = await _generate(
      model: config.model,
      parts: [
        {'text': prompt},
        {
          'inlineData': {
            'mimeType': mimeTypeForImagePath(imageFile.path),
            'data': base64Encode(bytes),
          },
        },
      ],
      expectJson: true,
    );
    final result = ParsedInBodyResult.fromJson(json);
    if (!result.hasAnyMetric) {
      throw const GeminiException(
        'Could not read metrics from this report. Try a clearer, well-lit photo or enter values manually.',
      );
    }
    return result;
  }

  /// Estimates calories and macros from a food/meal photo using Gemini Vision.
  Future<ParsedMealResult> calculateMealFromPhoto({
    required File imageFile,
    required String mealType,
    String note = '',
  }) async {
    if (!await imageFile.exists()) {
      throw const GeminiException('Selected photo was not found.');
    }
    final bytes = await imageFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const GeminiException('Selected photo was empty.');
    }
    final config = await configStore.load();
    final extraNote = note.trim().isEmpty
        ? 'No extra text note provided.'
        : 'User note: "${note.trim()}"';
    final prompt = '''
You are a precise nutrition calculator. Analyze this meal photo and estimate the calories and macronutrients for each visible food item using realistic metric portions.
Meal type: $mealType
$extraNote

Return strictly JSON matching this shape:
{
  "items": [
    {
      "item_name": "string",
      "portion": "string (e.g. ~150g cooked)",
      "calories_kcal": number,
      "protein_g": number,
      "carbs_g": number,
      "fat_g": number,
      "confidence": "high|medium|low",
      "notes": "brief visual assumption note"
    }
  ],
  "totals": {
    "calories_kcal": number,
    "protein_g": number,
    "carbs_g": number,
    "fat_g": number
  },
  "assumptions": "short summary of visual portion and oil/sauce assumptions"
}
Rules:
- Split distinct foods on the plate into separate items so the user can edit or delete them.
- Account for likely cooking oils, dressings, or sauces when visible, and note them in assumptions.
- All numeric fields must be non-negative numbers.
''';
    final json = await _generate(
      model: config.model,
      parts: [
        {'text': prompt},
        {
          'inlineData': {
            'mimeType': mimeTypeForImagePath(imageFile.path),
            'data': base64Encode(bytes),
          },
        },
      ],
      expectJson: true,
    );
    final result = ParsedMealResult.fromJson(json);
    if (result.items.isEmpty) {
      throw const GeminiException(
        'Could not identify food items in that photo. Try adding a short note or enter manually.',
      );
    }
    return result;
  }

  Future<ParsedMealResult> calculateMeal({
    required String description,
    required String mealType,
  }) async {
    final config = await configStore.load();
    final prompt = '''
You are a precise nutrition calculator. Parse the following meal description into separate food items using metric portions when unspecified.
Meal type: $mealType
Description: "$description"

Return strictly JSON matching this shape:
{
  "items": [
    {
      "item_name": "string",
      "portion": "string (e.g. 2 large (~100g))",
      "calories_kcal": number,
      "protein_g": number,
      "carbs_g": number,
      "fat_g": number,
      "confidence": "high|medium|low",
      "notes": "brief assumption note"
    }
  ],
  "totals": {
    "calories_kcal": number,
    "protein_g": number,
    "carbs_g": number,
    "fat_g": number
  },
  "assumptions": "short summary of defaults used"
}
Rules:
- Split distinct foods into separate items so the user can edit or delete them.
- All numeric fields must be non-negative numbers.
- If a drink is zero-calorie (e.g. black coffee, water), still include it with 0 macros.
''';
    final json = await _generate(
      model: config.model,
      parts: [
        {'text': prompt},
      ],
      expectJson: true,
    );
    final result = ParsedMealResult.fromJson(json);
    if (result.items.isEmpty) {
      throw const GeminiException(
        'Could not identify food items. Try adding more detail or enter manually.',
      );
    }
    return result;
  }

  Future<String> chatWithCoach({
    required String memoryMarkdown,
    required List<CoachChatMessage> history,
    required String userMessage,
  }) async {
    final config = await configStore.load();
    if (!config.hasKey) {
      throw const GeminiException(
        'No Gemini API key configured. Add it in Settings → Gemini & speech',
      );
    }

    final uri = Uri.parse(
      '${LlmConfig.baseUrl}/models/${config.model}:generateContent',
    );
    final systemPrompt = '''
You are the user's personal gym, cardio, and nutrition coach inside their tracking app.
You have their live `memory.md` file below containing their profile, goals, today's exact intake and remaining macros, body composition history, 7-day nutrition average, recent workouts (with exact sets/reps/weights, cardio duration/distance/kcal/ratings), and personal notes/injuries/preferences.

Rules:
- Answer the user's SPECIFIC question directly and concisely.
- Cite their REAL numbers from memory.md (weight, BMI, remaining kcal/protein/water, exact exercises, times, distances, PRs).
- NEVER give generic filler advice like "eat a balanced diet" or "stay hydrated" unless tied to a concrete gap in their actual data.
- Respect any injuries, dietary preferences, or constraints written in memory.md.
- Keep replies tight, structured, and easy to read on a phone (short paragraphs or crisp bullet points).
- If a crucial fact is missing (e.g. dietary preference or goal cut/bulk), ask ONE short follow-up question at the end.

--- USER memory.md ---
$memoryMarkdown
--- END memory.md ---
''';

    final recentHistory =
        history.length > 12 ? history.sublist(history.length - 12) : history;
    final contents = <Map<String, dynamic>>[
      for (final msg in recentHistory)
        {
          'role': msg.isUser ? 'user' : 'model',
          'parts': [
            {'text': msg.text},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': userMessage.trim()},
        ],
      },
    ];

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.35,
      },
    });

    http.Response response;
    try {
      response = await _http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': config.apiKey,
            },
            body: body,
          )
          .timeout(LlmConfig.requestTimeout);
    } on TimeoutException {
      throw const GeminiException('Gemini timed out. Please try again.');
    } on SocketException {
      throw const GeminiException(
        'No internet connection. AI Coach requires internet.',
      );
    } catch (e) {
      throw GeminiException('Network error: $e');
    }

    if (response.statusCode != 200) {
      String detail = 'HTTP ${response.statusCode}';
      try {
        final err = jsonDecode(response.body);
        if (err is Map &&
            err['error'] is Map &&
            err['error']['message'] != null) {
          detail = err['error']['message'].toString();
        }
      } catch (_) {}
      throw GeminiException('Gemini API error: $detail');
    }

    final text = extractTextPayload(response.body);
    if (text.isEmpty) {
      throw const GeminiException('Gemini returned an empty reply.');
    }
    return text;
  }

  Future<String> generateCoachSuggestions({
    required String memoryMarkdown,
  }) async {
    final config = await configStore.load();
    final prompt = '''
You are a practical, encouraging personal fitness & nutrition coach.
Read the user's memory file below (profile, goals, body composition, 7-day nutrition average, recent workouts, preferences, injuries, and notes) and provide tailored, concrete suggestions.

User memory.md:
$memoryMarkdown

Return strictly JSON:
{
  "suggestions_markdown": "concise markdown bullet points grouped under ### Nutrition, ### Training & Cardio, ### Recovery & Next Milestone"
}
Rules:
- Reference the user's actual numbers (calories, protein, water, body weight, recent workouts/PRs) where present.
- Keep it concise, actionable, and realistic (6-10 bullets total).
- Respect any injuries, dietary preferences, or constraints mentioned under Preferences, Injuries & Notes.
- If data is sparse, suggest the 2-3 highest-impact things to log next.
''';
    final json = await _generate(
      model: config.model,
      parts: [
        {'text': prompt},
      ],
      expectJson: true,
    );
    final md = (json['suggestions_markdown'] ?? '').toString().trim();
    if (md.isEmpty) {
      throw const GeminiException('Gemini returned empty suggestions.');
    }
    return md;
  }

  Future<ParsedWorkoutResult> parseWorkoutTranscript({
    required String transcript,
    required List<MatchableExercise> catalog,
    double? userWeightKg,
    String memoryContext = '',
  }) async {
    final config = await configStore.load();
    final catalogLines = catalog
        .map((e) => '- id:${e.id} | ${e.name}'
            '${e.aliases.isEmpty ? '' : ' (aliases: ${e.aliases.join(', ')})'}')
        .join('\n');
    final weightContext = (userWeightKg != null && userWeightKg > 0)
        ? '${userWeightKg.toStringAsFixed(1)} kg'
        : 'unknown (assume ~75 kg for calorie estimates and note it)';
    final trimmedMemory = memoryContext.trim();
    final memoryBlock = trimmedMemory.isEmpty
        ? ''
        : '\nUser context (from memory.md — use for personalized rating/feedback):\n${trimmedMemory.length > 6000 ? trimmedMemory.substring(0, 6000) : trimmedMemory}\n';

    final prompt = '''
You are an expert gym & cardio workout log parser and coach. Convert a workout transcript (strength, cardio, distance/time, core, warm-up, stretching, or mixed) into structured JSON, estimate total calories burned, and rate the workout.

User body weight: $weightContext
$memoryBlock
Known exercise catalog:
$catalogLines

Transcript:
"$transcript"

Return strictly JSON matching this shape:
{
  "session_title": "short descriptive title (e.g. Cardio Workout, Push Day)",
  "exercises": [
    {
      "raw_name": "name as spoken",
      "matched_exercise_id": integer_id_or_null,
      "canonical_name": "matched catalog name or clean new exercise name",
      "exercise_type": "strength|cardio|bodyweight|mobility",
      "notes": "",
      "sets": [
        {
          "reps": integer_or_0,
          "weight_kg": number_or_0,
          "is_warmup": boolean,
          "duration_seconds": integer_or_null,
          "distance_meters": number_or_null,
          "calories_kcal": number_or_null,
          "intensity_note": "short note e.g. Moderate intensity, Very hard, Completed"
        }
      ]
    }
  ],
  "estimated_calories_kcal": number,
  "calories_range": "e.g. 220-290 kcal",
  "workout_rating": number_from_1_to_10,
  "workout_feedback": "2 concise sentences evaluating effort, pacing, balance, and recovery.",
  "session_notes": "",
  "ambiguities": ["any short clarification notes"]
}
Rules:
- NEVER drop any activity: always include warm-up, stretching/cool-down, treadmill, cycling, rowing, ski erg, crunches, etc.
- For strength sets: expand phrases like "4 sets of 8 at 60" into 4 explicit set objects. Convert lbs to kg (* 0.453592).
- For cardio/timed/distance activities: set exercise_type: "cardio", put duration in duration_seconds (e.g. 15 min = 900, 4:18 = 258), distance in distance_meters (e.g. 1 km = 1000), machine-reported or estimated calories in calories_kcal, and effort in intensity_note.
- For bodyweight exercises (e.g. forward crunches 15 and 12): set exercise_type: "bodyweight", weight_kg: 0, and create explicit sets for each rep count.
- For warm-up and stretching: set exercise_type: "mobility", is_warmup: true for warm-up, and intensity_note: "Completed".
- Match matched_exercise_id to the catalog whenever confident; otherwise set matched_exercise_id to null with a clean canonical_name.
- Estimate calories per missing cardio activity using user body weight and realistic METs, and return total estimated_calories_kcal (midpoint) plus calories_range (including any machine-reported values verbatim).
- Provide an honest workout_rating (1-10) and concise workout_feedback.
- Put uncertain interpretations in ambiguities[].
''';
    final json = await _generate(
      model: config.model,
      parts: [
        {'text': prompt},
      ],
      expectJson: true,
    );
    final result = ParsedWorkoutResult.fromJson(json);
    if (result.exercises.isEmpty) {
      throw const GeminiException(
        'Could not extract any exercises from that transcript. Try editing the text or add manually.',
      );
    }
    return result;
  }
}
