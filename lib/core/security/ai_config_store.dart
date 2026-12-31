import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../config/llm_config.dart';

enum ApiKeySource {
  settings,
  dartDefine,
  configFile,
  none,
}

class AiConfig {
  const AiConfig({
    required this.apiKey,
    required this.model,
    required this.sttModel,
    required this.useGeminiForStt,
    required this.keySource,
  });

  final String apiKey;
  final String model;
  final String sttModel;
  final bool useGeminiForStt;
  final ApiKeySource keySource;

  bool get hasKey => apiKey.trim().isNotEmpty;
  bool get usingDartDefine => keySource == ApiKeySource.dartDefine;
  bool get usingConfigFile => keySource == ApiKeySource.configFile;

  String get keySourceLabel {
    switch (keySource) {
      case ApiKeySource.settings:
        return 'Saved on device';
      case ApiKeySource.dartDefine:
        return 'Built-in config';
      case ApiKeySource.configFile:
        return 'Default config';
      case ApiKeySource.none:
        return 'Not set';
    }
  }
}

class AiConfigStore {
  AiConfigStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _apiKeyField = 'gemini_api_key';
  static const String _modelField = 'gemini_model';
  static const String _sttModelField = 'gemini_stt_model';
  static const String _useGeminiSttField = 'use_gemini_stt';

  static const String defaultModel = LlmConfig.llmModel;
  static const String defaultSttModel = LlmConfig.sttModel;
  static const String _dartDefineKey =
      String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');

  final FlutterSecureStorage _storage;

  Future<AiConfig> load() async {
    final storedKey = (await _storage.read(key: _apiKeyField))?.trim() ?? '';
    final storedModel = (await _storage.read(key: _modelField))?.trim() ?? '';
    final storedSttModel =
        (await _storage.read(key: _sttModelField))?.trim() ?? '';
    final storedUseGeminiStt = await _storage.read(key: _useGeminiSttField);

    final model = storedModel.isEmpty ? defaultModel : storedModel;
    final sttModel = storedSttModel.isEmpty ? defaultSttModel : storedSttModel;
    final useGeminiForStt = storedUseGeminiStt == null
        ? LlmConfig.useGeminiForStt
        : storedUseGeminiStt == 'true';

    if (storedKey.isNotEmpty) {
      return AiConfig(
        apiKey: storedKey,
        model: model,
        sttModel: sttModel,
        useGeminiForStt: useGeminiForStt,
        keySource: ApiKeySource.settings,
      );
    }

    final defineKey = _dartDefineKey.trim();
    if (defineKey.isNotEmpty) {
      return AiConfig(
        apiKey: defineKey,
        model: model,
        sttModel: sttModel,
        useGeminiForStt: useGeminiForStt,
        keySource: ApiKeySource.dartDefine,
      );
    }

    final fileKey = LlmConfig.apiKey.trim();
    if (fileKey.isNotEmpty) {
      return AiConfig(
        apiKey: fileKey,
        model: model,
        sttModel: sttModel,
        useGeminiForStt: useGeminiForStt,
        keySource: ApiKeySource.configFile,
      );
    }

    return AiConfig(
      apiKey: '',
      model: model,
      sttModel: sttModel,
      useGeminiForStt: useGeminiForStt,
      keySource: ApiKeySource.none,
    );
  }

  Future<void> saveApiKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      await _storage.delete(key: _apiKeyField);
    } else {
      await _storage.write(key: _apiKeyField, value: trimmed);
    }
  }

  Future<void> saveModel(String model) async {
    final trimmed = model.trim();
    if (trimmed.isEmpty) {
      await _storage.delete(key: _modelField);
    } else {
      await _storage.write(key: _modelField, value: trimmed);
    }
  }

  Future<void> saveSttModel(String model) async {
    final trimmed = model.trim();
    if (trimmed.isEmpty) {
      await _storage.delete(key: _sttModelField);
    } else {
      await _storage.write(key: _sttModelField, value: trimmed);
    }
  }

  Future<void> saveUseGeminiForStt(bool enabled) async {
    await _storage.write(
      key: _useGeminiSttField,
      value: enabled ? 'true' : 'false',
    );
  }
}
