/// Centralized LLM & Speech-to-Text configuration for Gemini.
///
/// Edit the values below to configure the app without hunting through code.
///
/// API key lookup order (highest priority first):
/// 1. Key saved inside the app under **Settings -> AI Setup** (encrypted via
///    Android Keystore / flutter_secure_storage).
/// 2. Build-time `--dart-define=GEMINI_API_KEY=your_key`.
/// 3. [apiKey] in this file.
///
/// Security note: Do not commit a real API key to a public git repository.
class LlmConfig {
  const LlmConfig._();

  /// Optional Gemini API key fallback for local personal builds.
  static const String apiKey = '';

  /// Gemini REST API base URL (no trailing slash).
  static const String baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// Default model used for meal nutrient calculation and workout JSON parsing.
  static const String llmModel = 'gemini-2.5-flash';

  /// Default model used for multimodal audio speech-to-text transcription.
  static const String sttModel = 'gemini-2.5-flash';

  /// When true, voice logging records audio and transcribes via Gemini API.
  /// When false, voice logging uses the on-device Android speech recognizer.
  static const bool useGeminiForStt = true;

  /// Low temperature keeps nutrient estimates and workout JSON deterministic.
  static const double temperature = 0.1;

  /// HTTP request timeout for Gemini API calls.
  static const Duration requestTimeout = Duration(seconds: 30);

  /// Audio recording settings for Gemini Speech-to-Text (compact AAC/m4a).
  static const int sttSampleRateHz = 16000;
  static const int sttBitRate = 64000;
}
