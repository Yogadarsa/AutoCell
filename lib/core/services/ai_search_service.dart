import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'ai_config.dart';

/// Structured search criteria extracted from a natural-language query.
class AiFilters {
  final String? brand;
  final String? fuelType;
  final String? transmission;
  final String? bodyType;
  final double? minPrice;
  final double? maxPrice;
  final int? minYear;
  final int? maxYear;
  final int? maxMileage;
  final String? saleType; // 'auction' | 'fixedPrice'

  const AiFilters({
    this.brand,
    this.fuelType,
    this.transmission,
    this.bodyType,
    this.minPrice,
    this.maxPrice,
    this.minYear,
    this.maxYear,
    this.maxMileage,
    this.saleType,
  });

  factory AiFilters.fromJson(Map<String, dynamic> j) {
    double? d(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString().replaceAll(RegExp(r'[,€\s]'), ''));
    }

    int? i(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString().replaceAll(RegExp(r'[,\s]'), ''));
    }

    String? s(dynamic v) =>
        (v == null || (v is String && v.trim().isEmpty)) ? null : v.toString();
    return AiFilters(
      brand: s(j['brand']),
      fuelType: s(j['fuelType']),
      transmission: s(j['transmission']),
      bodyType: s(j['bodyType']),
      minPrice: d(j['minPrice']),
      maxPrice: d(j['maxPrice']),
      minYear: i(j['minYear']),
      maxYear: i(j['maxYear']),
      maxMileage: i(j['maxMileage']),
      saleType: s(j['saleType']),
    );
  }

  /// Human-readable chips describing the active filters.
  List<String> get labels {
    final out = <String>[];
    if (brand != null) out.add('Brand: $brand');
    if (fuelType != null) out.add('Fuel: $fuelType');
    if (transmission != null) out.add('Transmission: $transmission');
    if (bodyType != null) out.add('Body: $bodyType');
    if (saleType != null) {
      out.add('Type: ${saleType == 'auction' ? 'Auction' : 'Fixed price'}');
    }
    if (maxPrice != null) {
      out.add('Max €${maxPrice!.toStringAsFixed(0)}');
    }
    if (minPrice != null) {
      out.add('Min €${minPrice!.toStringAsFixed(0)}');
    }
    if (maxMileage != null) out.add('≤ $maxMileage km');
    if (minYear != null) out.add('From $minYear');
    if (maxYear != null) out.add('Up to $maxYear');
    return out;
  }
}

/// Outcome of an AI search: a friendly reply, the filters applied, the matching
/// vehicles, the detected user sentiment, and whether a real LLM (vs. the
/// keyword fallback) produced it.
class AiSearchResult {
  final String reply;
  final List<String> activeFilters;
  final List<Vehicle> matches;
  final bool usedLlm;

  /// Detected sentiment of the user's message: 'positive' | 'neutral' |
  /// 'negative'. Used to adapt the reply's tone and shown in the chat.
  final String sentiment;

  /// Short mood word (e.g. "excited", "frustrated", "curious").
  final String mood;

  const AiSearchResult({
    required this.reply,
    required this.activeFilters,
    required this.matches,
    required this.usedLlm,
    this.sentiment = 'neutral',
    this.mood = '',
  });
}

class _LlmOut {
  final AiFilters filters;
  final String reply;
  final String sentiment;
  final String mood;
  final String intent; // 'search' | 'chat'
  const _LlmOut(
    this.filters,
    this.reply,
    this.sentiment,
    this.mood,
    this.intent,
  );
}

/// Searches the current inventory with the server-side model or keyword filters.
class AiSearchService {
  final SupabaseClient? _supabase;
  final http.Client _client;
  AiSearchService({SupabaseClient? supabase, http.Client? client})
    : _supabase = supabase,
      _client = client ?? http.Client();

  void dispose() => _client.close();

  Future<AiSearchResult> search(String query, List<Vehicle> vehicles) async {
    if (_supabase?.auth.currentSession == null || query.length > 500) {
      return _keywordFallback(query, vehicles);
    }
    try {
      final out = await _askLlm(query, vehicles);

      // Plain conversation (greeting, thanks, small talk, a complaint): just
      // reply in a tone that matches the user's sentiment — no car list.
      if (out.intent == 'chat') {
        return AiSearchResult(
          reply: out.reply.trim().isEmpty
              ? 'How can I help you find a vehicle today?'
              : out.reply.trim(),
          activeFilters: const [],
          matches: const [],
          usedLlm: true,
          sentiment: out.sentiment,
          mood: out.mood,
        );
      }

      final matches = _apply(out.filters, vehicles);
      final labels = out.filters.labels;
      if (matches.isEmpty) {
        return AiSearchResult(
          reply: 'I found no listings that match these filters.',
          activeFilters: labels,
          matches: const [],
          usedLlm: true,
          sentiment: out.sentiment,
          mood: out.mood,
        );
      }
      return AiSearchResult(
        reply: out.reply.trim().isEmpty
            ? 'Here are ${matches.length} vehicles that fit your request:'
            : out.reply.trim(),
        activeFilters: labels.isEmpty ? const ['Smart Matches'] : labels,
        matches: matches,
        usedLlm: true,
        sentiment: out.sentiment,
        mood: out.mood,
      );
    } catch (_) {
      debugPrint('Auto Cell AI unavailable. Using keyword search.');
      return _keywordFallback(query, vehicles);
    }
  }

  Future<_LlmOut> _askLlm(String query, List<Vehicle> vehicles) async {
    final supabase = _supabase!;
    final session = supabase.auth.currentSession!;
    final body = {
      'query': query,
      'catalog': {
        'brand': _distinct(vehicles.map((v) => v.brand)),
        'fuelType': _distinct(vehicles.map((v) => v.fuelType)),
        'transmission': _distinct(vehicles.map((v) => v.transmission)),
        'bodyType': _distinct(vehicles.map((v) => v.bodyType)),
      },
    };
    final local = AiConfig.localProxy;
    Map<String, dynamic>? parsed;
    if (local != null) {
      http.Response? response;
      try {
        response = await _client
            .post(
              local,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${session.accessToken}',
              },
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 25));
      } on http.ClientException {
        // The loopback server is optional. Try the hosted function.
      } on TimeoutException {
        throw const FormatException('AI search timed out');
      }
      if (response != null) {
        if (response.statusCode != 200) {
          throw const FormatException(
            'The local AI server could not complete the search',
          );
        }
        parsed =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      }
    }
    if (parsed == null) {
      final result = await supabase.functions
          .invoke('ai-search', body: body)
          .timeout(const Duration(seconds: 25));
      parsed = Map<String, dynamic>.from(result.data as Map);
    }
    final filters = Map<String, dynamic>.from(parsed['filters'] as Map);
    return _LlmOut(
      AiFilters.fromJson(filters),
      parsed['reply'] as String,
      parsed['sentiment'] as String,
      parsed['mood'] as String,
      parsed['intent'] as String,
    );
  }

  // -------------------------------------------------------------- Filtering ---
  List<Vehicle> _apply(AiFilters f, List<Vehicle> vehicles) {
    bool eq(String? a, String? b) =>
        a != null && b != null && a.toLowerCase() == b.toLowerCase();

    return vehicles.where((v) {
      if (f.brand != null && !eq(f.brand, v.brand)) return false;
      if (f.fuelType != null && !eq(f.fuelType, v.fuelType)) return false;
      if (f.transmission != null && !eq(f.transmission, v.transmission)) {
        return false;
      }
      if (f.bodyType != null && !eq(f.bodyType, v.bodyType)) return false;
      if (f.saleType == 'auction' && !v.isAuction) return false;
      if (f.saleType == 'fixedPrice' && v.isAuction) return false;
      final price = v.isAuction ? (v.currentBid ?? v.price) : v.price;
      if (f.minPrice != null && price < f.minPrice!) return false;
      if (f.maxPrice != null && price > f.maxPrice!) return false;
      if (f.minYear != null && v.year < f.minYear!) return false;
      if (f.maxYear != null && v.year > f.maxYear!) return false;
      if (f.maxMileage != null && v.mileage > f.maxMileage!) return false;
      return true;
    }).toList();
  }

  // ---------------------------------------------------------- Keyword mode ---
  AiSearchResult _keywordFallback(String query, List<Vehicle> vehicles) {
    final q = query.toLowerCase().trim();

    final sentiment = _fallbackSentiment(q);
    final mood = sentiment == 'negative'
        ? 'frustrated'
        : (sentiment == 'positive' ? 'happy' : 'neutral');

    // Plain conversation — reply in a matching tone, no car list.
    if (_looksLikeChat(q)) {
      return AiSearchResult(
        reply: _chatReply(sentiment),
        activeFilters: const [],
        matches: const [],
        usedLlm: false,
        sentiment: sentiment,
        mood: mood,
      );
    }

    String? fuel;
    if (q.contains('diesel')) {
      fuel = 'Diesel';
    } else if (q.contains('electric') || q.contains(' ev')) {
      fuel = 'Electric';
    } else if (q.contains('hybrid')) {
      fuel = 'Hybrid';
    } else if (q.contains('petrol')) {
      fuel = 'Petrol';
    } else if (q.contains('economical') ||
        q.contains('efficient') ||
        q.contains('green')) {
      fuel = 'Hybrid';
    }

    String? transmission;
    if (q.contains('automatic') || q.contains('auto ')) {
      transmission = 'Automatic';
    } else if (q.contains('manual')) {
      transmission = 'Manual';
    }

    String? body;
    if (q.contains('suv') || q.contains('family') || q.contains('spacious')) {
      body = 'SUV';
    } else if (q.contains('estate') || q.contains('wagon')) {
      body = 'Estate';
    } else if (q.contains('sedan') || q.contains('saloon')) {
      body = 'Sedan';
    } else if (q.contains('coupe') || q.contains('sport')) {
      body = 'Coupe';
    } else if (q.contains('hatch')) {
      body = 'Hatchback';
    }

    // Brand detection against real inventory.
    String? brand;
    for (final b in _distinct(vehicles.map((v) => v.brand))) {
      if (q.contains(b.toLowerCase())) {
        brand = b;
        break;
      }
    }

    double? maxPrice;
    final kMatch = RegExp(r'(\d{1,3})\s*k\b').firstMatch(q);
    final numMatch = RegExp(r'(\d{1,3}(?:[.,]\d{3})+|\d{4,6})').firstMatch(q);
    if (kMatch != null) {
      maxPrice = double.parse(kMatch.group(1)!) * 1000;
    } else if (numMatch != null) {
      maxPrice = double.parse(
        numMatch.group(1)!.replaceAll(RegExp(r'[.,]'), ''),
      );
    }

    int? maxMileage;
    if (q.contains('low mileage') || q.contains('low kms')) {
      maxMileage = 60000;
    }

    final saleType = (q.contains('auction') || q.contains('bid'))
        ? 'auction'
        : null;

    final filters = AiFilters(
      brand: brand,
      fuelType: fuel,
      transmission: transmission,
      bodyType: body,
      maxPrice: maxPrice,
      maxMileage: maxMileage,
      saleType: saleType,
    );

    var matches = _apply(filters, vehicles);
    final labels = filters.labels;
    if (matches.isEmpty) {
      matches = vehicles.take(3).toList();
      return AiSearchResult(
        reply:
            "I couldn't find an exact match for those parameters, but here are the closest recommended alternatives in our inventory:",
        activeFilters: labels.isEmpty ? const ['Smart Matches'] : labels,
        matches: matches,
        usedLlm: false,
        sentiment: sentiment,
        mood: mood,
      );
    }
    return AiSearchResult(
      reply:
          'I found ${matches.length} matching vehicles tailored to your criteria. Here are the top picks:',
      activeFilters: labels.isEmpty ? const ['Smart Matches'] : labels,
      matches: matches,
      usedLlm: false,
      sentiment: sentiment,
      mood: mood,
    );
  }

  static const _negWords = [
    'hate',
    'terrible',
    'awful',
    'frustrat',
    'annoy',
    'worst',
    'angry',
    'useless',
    'disappoint',
    'not working',
    'broken',
    'rubbish',
    'stupid',
  ];
  static const _posWords = [
    'love',
    'great',
    'awesome',
    'excited',
    'happy',
    'perfect',
    'amazing',
    'thank',
    'cool',
    'nice',
    'wonderful',
    'brilliant',
  ];

  String _fallbackSentiment(String q) {
    if (_negWords.any(q.contains)) return 'negative';
    if (_posWords.any(q.contains)) return 'positive';
    return 'neutral';
  }

  bool _looksLikeChat(String q) {
    const greetings = [
      'hi',
      'hello',
      'hey',
      'yo',
      'thanks',
      'thank you',
      'bye',
      'goodbye',
      'how are you',
      'good morning',
      'good evening',
      'good afternoon',
      'who are you',
      'what can you do',
      'help',
      'ok',
      'okay',
      'cool',
    ];
    if (greetings.any(
      (g) => q == g || q.startsWith('$g ') || q.startsWith('$g,'),
    )) {
      return true;
    }
    // Very short, non-search utterances with no digits.
    return q.length <= 12 &&
        !RegExp(r'\d').hasMatch(q) &&
        _posWords.any(q.contains);
  }

  String _chatReply(String sentiment) {
    switch (sentiment) {
      case 'negative':
        return "I'm sorry if this has been frustrating — I'm here to help. "
            "Tell me the kind of car you want (e.g. 'automatic diesel SUV under €25,000') and I'll find it.";
      case 'positive':
        return "Glad to help! Describe your ideal car and I'll pull up the best matches.";
      default:
        return "Hi! I'm your Auto Cell assistant. Describe the car you're after — "
            "like 'family SUV with low mileage' — and I'll find matches.";
    }
  }

  List<String> _distinct(Iterable<String> xs) {
    final seen = <String>{};
    final out = <String>[];
    for (final x in xs) {
      if (x.isNotEmpty && x.length <= 60 && seen.add(x)) out.add(x);
      if (out.length == 60) break;
    }
    return out;
  }
}
