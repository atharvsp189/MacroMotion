import 'dart:convert';

import 'package:intl/intl.dart';

final DateFormat _dateKeyFormat = DateFormat('yyyy-MM-dd');
final DateFormat _isoLocalFormat = DateFormat("yyyy-MM-dd'T'HH:mm:ss");
final DateFormat _displayDateFormat = DateFormat('EEE, MMM d');
final DateFormat _displayDateYearFormat = DateFormat('EEE, MMM d, yyyy');
final DateFormat _displayTimeFormat = DateFormat('h:mm a');

String toDateKey(DateTime dt) => _dateKeyFormat.format(dt);

DateTime dateFromKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return DateTime.now();
  return DateTime(
    int.tryParse(parts[0]) ?? 2026,
    int.tryParse(parts[1]) ?? 1,
    int.tryParse(parts[2]) ?? 1,
  );
}

String toIsoLocal(DateTime dt) => _isoLocalFormat.format(dt);

DateTime parseIsoLocal(String value) => DateTime.tryParse(value) ?? DateTime.now();

String formatDisplayDate(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(dt.year, dt.month, dt.day);
  if (target == today) return 'Today, ${DateFormat('MMM d').format(dt)}';
  if (target == today.subtract(const Duration(days: 1))) {
    return 'Yesterday, ${DateFormat('MMM d').format(dt)}';
  }
  if (target == today.add(const Duration(days: 1))) {
    return 'Tomorrow, ${DateFormat('MMM d').format(dt)}';
  }
  return dt.year == now.year
      ? _displayDateFormat.format(dt)
      : _displayDateYearFormat.format(dt);
}

String formatShortRelativeDate(DateTime dt, {DateTime? reference}) {
  final now = reference ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(dt.year, dt.month, dt.day);
  if (target == today) return 'Today';
  if (target == today.subtract(const Duration(days: 1))) return 'Yesterday';
  return dt.year == now.year
      ? DateFormat('MMM d').format(dt)
      : DateFormat('MMM d, yyyy').format(dt);
}

String formatDisplayTime(DateTime dt) => _displayTimeFormat.format(dt);

String normalizeText(String input) {
  return input
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

double calculateBmi({required double weightKg, required double heightCm}) {
  if (weightKg <= 0 || heightCm <= 0) return 0;
  final heightM = heightCm / 100.0;
  return weightKg / (heightM * heightM);
}

String bmiCategory(double bmi) {
  if (bmi <= 0) return '—';
  if (bmi < 18.5) return 'Underweight';
  if (bmi < 25.0) return 'Normal';
  if (bmi < 30.0) return 'Overweight';
  return 'Obese';
}

double estimate1Rm({
  required double weightKg,
  required int reps,
  bool isWarmup = false,
}) {
  if (isWarmup || weightKg <= 0 || reps <= 0) return 0;
  if (reps == 1) return weightKg;
  return weightKg * (1 + reps / 30.0);
}

double calculateSetVolume({
  required double weightKg,
  required int reps,
  bool isWarmup = false,
}) {
  if (isWarmup || weightKg <= 0 || reps <= 0) return 0;
  return weightKg * reps;
}

double lbsToKg(double lbs) => lbs * 0.45359237;

String formatNumber(double value, {int decimals = 1}) {
  if (value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toStringAsFixed(decimals);
}

String formatVolume(double kg) {
  if (kg >= 1000) {
    return '${(kg / 1000).toStringAsFixed(kg % 1000 == 0 ? 0 : 1)}k kg';
  }
  return '${formatNumber(kg, decimals: 0)} kg';
}

String formatDuration(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final mins = seconds ~/ 60;
  final secs = seconds % 60;
  if (mins == 0) return '${secs}s';
  if (secs == 0) return '${mins}m';
  return '$mins:${secs.toString().padLeft(2, '0')}';
}

int? parseDurationSeconds(String input) {
  final t = input.trim().toLowerCase();
  if (t.isEmpty) return null;
  if (t.contains(':')) {
    final parts = t.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0].trim()) ?? 0;
      final s = int.tryParse(parts[1].trim()) ?? 0;
      final total = m * 60 + s;
      return total > 0 ? total : null;
    }
  }
  final numOnly = double.tryParse(t.replaceAll(RegExp(r'[^0-9.]'), ''));
  if (numOnly == null || numOnly <= 0) return null;
  if (t.contains('s') && !t.contains('m')) return numOnly.round();
  // Default plain numbers or "m"/"min" to minutes.
  return (numOnly * 60).round();
}

String formatDistance(double? meters) {
  if (meters == null || meters <= 0) return '';
  if (meters >= 1000) {
    final km = meters / 1000.0;
    return '${km == km.roundToDouble() ? km.round() : km.toStringAsFixed(2)} km';
  }
  return '${formatNumber(meters, decimals: 0)} m';
}

String formatMealLabel(String mealType) {
  switch (mealType) {
    case 'breakfast':
      return 'Breakfast';
    case 'lunch':
      return 'Lunch';
    case 'dinner':
      return 'Dinner';
    case 'snack':
    default:
      return 'Snacks';
  }
}

List<String> decodeAliases(String aliasesJson) {
  try {
    final decoded = jsonDecode(aliasesJson);
    if (decoded is List) {
      return decoded.map((e) => e.toString()).toList();
    }
  } catch (_) {}
  return const [];
}

class MatchableExercise {
  const MatchableExercise({
    required this.id,
    required this.name,
    required this.normalizedName,
    required this.aliases,
  });

  final int id;
  final String name;
  final String normalizedName;
  final List<String> aliases;
}

MatchableExercise? matchExerciseByName(
  String query,
  List<MatchableExercise> catalog,
) {
  final norm = normalizeText(query);
  if (norm.isEmpty) return null;

  // 1. Exact canonical match.
  for (final ex in catalog) {
    if (ex.normalizedName == norm) return ex;
  }

  // 2. Exact alias match.
  for (final ex in catalog) {
    for (final alias in ex.aliases) {
      if (normalizeText(alias) == norm) return ex;
    }
  }

  // 3. Substring / token overlap scoring.
  final queryTokens = norm.split(' ').toSet();
  MatchableExercise? best;
  double bestScore = 0;

  for (final ex in catalog) {
    final candidates = [ex.normalizedName, ...ex.aliases.map(normalizeText)];
    for (final candidate in candidates) {
      if (candidate.isEmpty) continue;
      if (candidate.contains(norm) || norm.contains(candidate)) {
        final score = (candidate.length < norm.length
                ? candidate.length / norm.length
                : norm.length / candidate.length) *
            0.9;
        if (score > bestScore) {
          bestScore = score;
          best = ex;
        }
      }
      final candTokens = candidate.split(' ').toSet();
      final overlap = queryTokens.intersection(candTokens).length;
      if (overlap > 0) {
        final jaccard =
            overlap / queryTokens.union(candTokens).length.toDouble();
        if (jaccard > bestScore) {
          bestScore = jaccard;
          best = ex;
        }
      }
    }
  }

  return bestScore >= 0.45 ? best : null;
}

String csvEscape(Object? value) {
  final s = value?.toString() ?? '';
  if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String encodeCsv(List<List<Object?>> rows) {
  return rows.map((r) => r.map(csvEscape).join(',')).join('\n');
}
