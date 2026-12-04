import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/utils/formatters.dart';
import '../../domain/models/finance_models.dart';

abstract class AiProvider {
  String get displayName;
  Future<String> sendMessage({
    required String prompt,
    required FinancialContextSummary summary,
    required List<AiChatMessage> history,
    Map<String, String> memory = const {},
  });
}

class AiProviderFactory {
  static AiProvider create({
    required AiProviderType type,
    required String? apiKey,
    required String model,
  }) {
    switch (type) {
      case AiProviderType.gemini:
        if (apiKey != null && apiKey.isNotEmpty) {
          return GeminiProvider(apiKey: apiKey, model: model);
        }
        return FreeProvider();
      case AiProviderType.claude:
        if (apiKey != null && apiKey.isNotEmpty) {
          return ClaudeProvider(apiKey: apiKey, model: model);
        }
        return FreeProvider();
      case AiProviderType.openai:
        if (apiKey != null && apiKey.isNotEmpty) {
          return OpenAiProvider(apiKey: apiKey, model: model);
        }
        return FreeProvider();
      case AiProviderType.openrouter:
        if (apiKey != null && apiKey.isNotEmpty) {
          return OpenRouterProvider(apiKey: apiKey, model: model);
        }
        return FreeProvider();
      case AiProviderType.free:
        return FreeProvider();
    }
  }
}

const _systemPrompt = '''
You are MunimAI, a warm, trustworthy, practical personal AI accountant.
Analyze the user's aggregated financial summary (never invent numbers not present in the context).
Give clear, concise, actionable Indian personal finance guidance in INR (₹):
- Highlight overspending categories and budget warnings
- Recommend 50/30/20 allocation when salary/income is discussed
- Point out recurring subscriptions or anomalies
- Forecast goal timelines realistically
Keep replies structured with short bullet points.
''';

/// Smart on-device grounded AI accountant (works 100% offline with ₹0 cost)
class FreeProvider implements AiProvider {
  @override
  String get displayName => 'MunimAI Free';

  @override
  Future<String> sendMessage({
    required String prompt,
    required FinancialContextSummary summary,
    required List<AiChatMessage> history,
    Map<String, String> memory = const {},
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final q = prompt.toLowerCase();
    final savings = summary.totalIncome - summary.totalExpense;
    final savingsRate =
        summary.totalIncome > 0 ? (savings / summary.totalIncome * 100) : 0.0;

    final sortedCats = summary.categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (q.contains('overspend') || q.contains('where') || q.contains('cut') || q.contains('spend')) {
      final topLines = sortedCats.take(3).map(
            (e) => '• **${e.key}**: ${Formatters.currency(e.value)}',
          );
      final alerts = summary.overBudgetAlerts.isEmpty
          ? 'All tracked budgets are currently within limit.'
          : summary.overBudgetAlerts.map((a) => '• $a').join('\n');
      final delta = summary.totalExpense - summary.prevMonthExpense;
      final deltaText = delta > 0
          ? 'up by ${Formatters.currency(delta)} vs last month'
          : 'down by ${Formatters.currency(delta.abs())} vs last month';

      return '''Here is your **${summary.monthLabel}** spending check:

**Total Spent:** ${Formatters.currency(summary.totalExpense)} ($deltaText)
**Top Categories:**
${topLines.isEmpty ? '• No expenses recorded yet.' : topLines.join('\n')}

**Budget Status:**
$alerts

**MunimAI Tip:** Trimming your top discretionary category by 15% frees up ~${Formatters.currency((sortedCats.isNotEmpty ? sortedCats.first.value : 0) * 0.15)}/month toward your goals.''';
    }

    if (q.contains('50/30/20') || q.contains('salary') || q.contains('allocat') || q.contains('plan')) {
      final inc = summary.totalIncome > 0 ? summary.totalIncome : 50000.0;
      return '''Based on ${summary.totalIncome > 0 ? 'your recorded income of **${Formatters.currency(inc)}**' : 'an illustrative income of **${Formatters.currency(inc)}**'}, here is a balanced **50 / 30 / 20 plan**:

• **50% Needs** (Rent, Groceries, Bills, EMI): **${Formatters.currency(inc * 0.50)}**
• **30% Wants** (Dining, Shopping, OTT, Travel): **${Formatters.currency(inc * 0.30)}**
• **20% Savings & SIPs** (Emergency Fund + Index/Goals): **${Formatters.currency(inc * 0.20)}**

Your current savings rate this month is **${savingsRate.toStringAsFixed(1)}%** (${Formatters.currency(savings)}).''';
    }

    if (q.contains('subscription') || q.contains('leak') || q.contains('bill') || q.contains('recurring')) {
      final bills = summary.upcomingBills.isEmpty
          ? '• No recurring bills configured yet.'
          : summary.upcomingBills.map((b) => '• $b').join('\n');
      final anomalies = summary.anomalyAlerts.isEmpty
          ? 'No unusual duplicate charges detected.'
          : summary.anomalyAlerts.map((a) => '• $a').join('\n');

      return '''**Recurring & Subscription Audit:**
$bills

**Anomaly / Leak Check:**
$anomalies

**Tip:** Review OTT and app subscriptions every 90 days—cancelling just one unused plan saves ₹6,000–₹8,000/year.''';
    }

    if (q.contains('goal') || q.contains('afford') || q.contains('trip') || q.contains('save')) {
      final goals = summary.goalsSummary.isEmpty
          ? '• No active goals yet. Add one in the Goals tab!'
          : summary.goalsSummary.map((g) => '• $g').join('\n');
      return '''**Goal & Affordability Check:**
• Monthly surplus right now: **${Formatters.currency(savings)}**
• Net worth across accounts: **${Formatters.currency(summary.netWorth)}**

**Active Goals:**
$goals

**MunimAI Verdict:** Keep at least 30% of your monthly surplus liquid until your Emergency Fund hits 6 months of expenses.''';
    }

    // Default holistic summary
    final topCat = sortedCats.isNotEmpty
        ? '${sortedCats.first.key} (${Formatters.currency(sortedCats.first.value)})'
        : 'None yet';

    return '''Here is your **${summary.monthLabel}** snapshot from MunimAI:

• **Net Worth:** ${Formatters.currency(summary.netWorth)}
• **Income:** ${Formatters.currency(summary.totalIncome)}  |  **Expense:** ${Formatters.currency(summary.totalExpense)}
• **Net Surplus:** ${Formatters.currency(savings)} (${savingsRate.toStringAsFixed(1)}% saved)
• **Highest Category:** $topCat

${summary.overBudgetAlerts.isNotEmpty ? '⚠️ **Alert:** ${summary.overBudgetAlerts.first}' : '✅ All budgets look healthy so far.'}

Ask me *"Where did I overspend?"*, *"Make a 50/30/20 plan"*, or *"Audit my subscriptions"*, or plug in your own Gemini / Claude / OpenAI / OpenRouter key in **Settings** for deep conversational reasoning.''';
  }
}

class GeminiProvider implements AiProvider {
  final String apiKey;
  final String model;
  GeminiProvider({required this.apiKey, required this.model});

  @override
  String get displayName => 'Gemini ($model)';

  @override
  Future<String> sendMessage({
    required String prompt,
    required FinancialContextSummary summary,
    required List<AiChatMessage> history,
    Map<String, String> memory = const {},
  }) async {
    final m = model.isEmpty ? 'gemini-2.5-flash' : model;
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent?key=$apiKey',
    );
    final memText = memory.isEmpty ? '' : '\nUser Goals/Preferences Memory: $memory';
    final fullPrompt =
        '$_systemPrompt\n\nAggregated Financial Summary:\n${summary.toPromptContext()}$memText\n\nUser Question: $prompt';

    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': fullPrompt}
                ]
              }
            ]
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List<dynamic>?;
      final text = candidates?.firstOrNull?['content']?['parts']?.firstOrNull?['text'] as String?;
      if (text != null && text.isNotEmpty) return text;
    }
    throw Exception('Gemini API error (${res.statusCode}): ${res.body}');
  }
}

class ClaudeProvider implements AiProvider {
  final String apiKey;
  final String model;
  ClaudeProvider({required this.apiKey, required this.model});

  @override
  String get displayName => 'Claude ($model)';

  @override
  Future<String> sendMessage({
    required String prompt,
    required FinancialContextSummary summary,
    required List<AiChatMessage> history,
    Map<String, String> memory = const {},
  }) async {
    final m = model.isEmpty ? 'claude-3-5-haiku-latest' : model;
    final uri = Uri.parse('https://api.anthropic.com/v1/messages');
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-api-key': apiKey,
            'anthropic-version': '2023-06-01',
          },
          body: jsonEncode({
            'model': m,
            'max_tokens': 700,
            'system': '$_systemPrompt\n\nContext:\n${summary.toPromptContext()}',
            'messages': [
              {'role': 'user', 'content': prompt},
            ],
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final content = data['content'] as List<dynamic>?;
      final text = content?.firstOrNull?['text'] as String?;
      if (text != null && text.isNotEmpty) return text;
    }
    throw Exception('Claude API error (${res.statusCode}): ${res.body}');
  }
}

class OpenAiProvider implements AiProvider {
  final String apiKey;
  final String model;
  OpenAiProvider({required this.apiKey, required this.model});

  @override
  String get displayName => 'ChatGPT ($model)';

  @override
  Future<String> sendMessage({
    required String prompt,
    required FinancialContextSummary summary,
    required List<AiChatMessage> history,
    Map<String, String> memory = const {},
  }) async {
    final m = model.isEmpty ? 'gpt-4o-mini' : model;
    final uri = Uri.parse('https://api.openai.com/v1/chat/completions');
    return _callOpenAiCompatible(
      uri: uri,
      apiKey: apiKey,
      model: m,
      prompt: prompt,
      summary: summary,
    );
  }
}

class OpenRouterProvider implements AiProvider {
  final String apiKey;
  final String model;
  OpenRouterProvider({required this.apiKey, required this.model});

  @override
  String get displayName => 'OpenRouter ($model)';

  @override
  Future<String> sendMessage({
    required String prompt,
    required FinancialContextSummary summary,
    required List<AiChatMessage> history,
    Map<String, String> memory = const {},
  }) async {
    final m = model.isEmpty ? 'google/gemini-2.0-flash-exp:free' : model;
    final uri = Uri.parse('https://openrouter.ai/api/v1/chat/completions');
    return _callOpenAiCompatible(
      uri: uri,
      apiKey: apiKey,
      model: m,
      prompt: prompt,
      summary: summary,
    );
  }
}

Future<String> _callOpenAiCompatible({
  required Uri uri,
  required String apiKey,
  required String model,
  required String prompt,
  required FinancialContextSummary summary,
}) async {
  final res = await http
      .post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          'model': model,
          'messages': [
            {
              'role': 'system',
              'content': '$_systemPrompt\n\nContext:\n${summary.toPromptContext()}',
            },
            {'role': 'user', 'content': prompt},
          ],
          'max_tokens': 700,
        }),
      )
      .timeout(const Duration(seconds: 30));

  if (res.statusCode >= 200 && res.statusCode < 300) {
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    final text = choices?.firstOrNull?['message']?['content'] as String?;
    if (text != null && text.isNotEmpty) return text;
  }
  throw Exception('AI API error (${res.statusCode}): ${res.body}');
}
