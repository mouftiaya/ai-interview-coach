import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ai_service.dart';

const kPurple = Color(0xFF7657E8);
const kBubble = Color(0xFFF5F2FF);
const kFieldDark = Color(0xFF1E1E1E);
const kFieldLight = Color(0xFFF5F2FF);
const kBgLight = Color(0xFFFAF9FE);
const kCardDark = Color(0xFF141414);

class ChallengePage extends StatefulWidget {
  const ChallengePage({super.key});

  @override
  State<ChallengePage> createState() => _ChallengePageState();
}

class _ChallengePageState extends State<ChallengePage> {
  final _posteController = TextEditingController(text: 'Java Developer');
  final _answerController = TextEditingController();

  String _type = 'Technical';
  String _difficulty = 'Medium';
  bool _isDark = true;

  String? _question;
  Map<String, dynamic>? _feedback;
  bool _loadingQuestion = false;
  bool _loadingFeedback = false;
  String? _error;
  VoidCallback? _retry;
  final List<Map<String, dynamic>> _history = [];

  @override
  void dispose() {
    _posteController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  List<String> _items(String key) {
    final v = _feedback?[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    return [];
  }

  int get _score {
    final v = _feedback?['score'];
    final n = v is num ? v.toInt() : (int.tryParse('$v') ?? 0);
    return n.clamp(0, 100).toInt();
  }

  Color get _scoreColor => _score >= 70
      ? Colors.green
      : _score >= 40
          ? Colors.orange
          : Colors.redAccent;

  String get _scoreLabel => _score >= 70
      ? 'Great answer'
      : _score >= 40
          ? 'Good start'
          : 'Needs work';

  int get _wordCount {
    final t = _answerController.text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

  int get _average => _history.isEmpty
      ? 0
      : (_history.map((h) => h['score'] as int).reduce((a, b) => a + b) /
              _history.length)
          .round();

  Color _colorFor(int s) => s >= 70
      ? Colors.green
      : s >= 40
          ? Colors.orange
          : Colors.redAccent;

  String _errorMessage(Object e) {
    if (e is TimeoutException) return 'Le serveur met trop de temps à répondre.';
    if (e is FormatException) {
      return "La réponse de l'IA n'est pas lisible. Réessayez.";
    }
    final t = e.toString();
    if (t.contains('ClientException') || t.contains('Failed to fetch')) {
      return 'Serveur injoignable. Vérifiez que le backend tourne sur le port 8001.';
    }
    return t.replaceFirst('Exception: ', '');
  }

  Map<String, dynamic> _parseJson(String raw) {
    var text = raw.replaceAll('```json', '').replaceAll('```', '');
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start == -1 || end <= start) throw const FormatException('no json');
    text = text.substring(start, end + 1);
    text = text.replaceAllMapped(RegExp(r',\s*([}\]])'), (m) => m[1]!);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('not an object');
    }
    return decoded;
  }

  Future<void> generateQuestion() async {
    if (_posteController.text.trim().isEmpty) {
      setState(() {
        _error = 'Veuillez saisir le poste visé';
        _retry = null;
      });
      return;
    }

    final prompt = '''
      You are InterviewAI, a professional interview coach.
      Generate exactly ONE realistic interview question.
      Job position: ${_posteController.text.trim()}
      Interview type: $_type
      Difficulty: $_difficulty
      Reply with the question only, in English, with no introduction and no answer.
    ''';

    setState(() {
      _loadingQuestion = true;
      _error = null;
      _retry = null;
      _feedback = null;
      _question = null;
      _answerController.clear();
    });
    try {
      final answer = await AIService.generate(prompt);
      if (!mounted) return;
      setState(() => _question = answer.trim());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _errorMessage(e);
        _retry = generateQuestion;
      });
    } finally {
      if (mounted) setState(() => _loadingQuestion = false);
    }
  }

  Future<void> submitAnswer() async {
    if (_question == null) {
      setState(() {
        _error = "Générez d'abord une question";
        _retry = null;
      });
      return;
    }
    if (_answerController.text.trim().isEmpty) {
      setState(() {
        _error = 'Écrivez votre réponse avant de la soumettre';
        _retry = null;
      });
      return;
    }

    final prompt = '''
      You are InterviewAI, a strict but constructive interview coach.
      Job position: ${_posteController.text.trim()}
      Interview type: $_type
      Question: $_question
      Candidate answer: ${_answerController.text.trim()}

      Evaluate the answer objectively.
      Reply with ONE valid JSON object and nothing else. Use double quotes only,
      no trailing commas, no markdown, no text before or after.
      The score must be an integer between 0 and 100.
      Example of the exact format:
      {"score": 70, "strengths": ["Clear explanation"], "weaknesses": ["No example"], "improved_answer": "A better answer...", "recommendations": ["Add a real example"]}
    ''';

    setState(() {
      _loadingFeedback = true;
      _error = null;
      _retry = null;
      _feedback = null;
    });
    try {
      Map<String, dynamic>? data;
      for (var i = 0; i < 2 && data == null; i++) {
        final raw = await AIService.generate(prompt);
        debugPrint('RAW: $raw');
        try {
          data = _parseJson(raw);
        } on FormatException {
          if (i == 1) rethrow;
        }
      }
      if (!mounted) return;
      setState(() {
        _feedback = data;
        _history.insert(0, {
          'question': _question ?? '',
          'score': _score,
        });
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _errorMessage(e);
        _retry = submitAnswer;
      });
    } finally {
      if (mounted) setState(() => _loadingFeedback = false);
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  // ---------- UI helpers ----------

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: _isDark ? kFieldDark : kFieldLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  Widget _title(String text, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: kPurple, size: 22),
              const SizedBox(width: 8),
            ],
            Text(text,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      );

  Widget _card({required Widget child, Color? accent}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _isDark ? kCardDark : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (accent ?? kPurple).withOpacity(_isDark ? 0.35 : 0.25),
          ),
        ),
        child: child,
      );

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: kPurple.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: const TextStyle(
                color: kPurple, fontSize: 12, fontWeight: FontWeight.w600)),
      );

  Widget _button(
    String text,
    VoidCallback? onPressed,
    bool loading, {
    String loadingText = 'Please wait...',
  }) =>
      SizedBox(
        height: 54,
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: kPurple,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: loading
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Text(loadingText,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                )
              : Text(text,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _bulletList(List<String> items, IconData icon, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: color, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s, style: const TextStyle(height: 1.3))),
                ],
              ),
            ),
        ],
      );

  Widget _section(
      String title, IconData icon, Color color, List<String> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _card(
        accent: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Text(title,
                    style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 10),
            _bulletList(items, icon, color),
          ],
        ),
      ),
    );
  }

  Widget _scoreCard() => _card(
        accent: _scoreColor,
        child: Row(
          children: [
            SizedBox(
              height: 90,
              width: 90,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    height: 90,
                    width: 90,
                    child: CircularProgressIndicator(
                      value: _score / 100,
                      strokeWidth: 9,
                      backgroundColor: _scoreColor.withOpacity(0.2),
                      valueColor: AlwaysStoppedAnimation(_scoreColor),
                    ),
                  ),
                  Text('$_score',
                      style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: _scoreColor)),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_scoreLabel,
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _scoreColor)),
                  const SizedBox(height: 4),
                  Text('Score: $_score / 100',
                      style: const TextStyle(fontSize: 15)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _header() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kPurple,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.work_outline, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Text('InterviewAI',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                icon: Icon(_isDark ? Icons.light_mode : Icons.dark_mode),
                onPressed: () => setState(() => _isDark = !_isDark),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Your AI Interview Coach',
              style: TextStyle(
                  fontSize: 30, fontWeight: FontWeight.bold, color: kPurple)),
          const SizedBox(height: 8),
          const Text('Practice smarter. Prepare for your next interview.',
              style: TextStyle(fontSize: 16)),
        ],
      );

  Widget _configCard() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title('Interview configuration', icon: Icons.tune),
            TextField(
              controller: _posteController,
              decoration: _dec('Job position'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _type,
                    decoration: _dec('Interview type'),
                    items: ['Technical', 'HR', 'Behavioral']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setState(() => _type = v!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _difficulty,
                    decoration: _dec('Difficulty'),
                    items: ['Easy', 'Medium', 'Hard']
                        .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                        .toList(),
                    onChanged: (v) => setState(() => _difficulty = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _button(
              'Generate Interview Question',
              _loadingQuestion ? null : generateQuestion,
              _loadingQuestion,
              loadingText: 'Generating question...',
            ),
          ],
        ),
      );

  Widget _errorBox() => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline,
                      color: Colors.redAccent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                ],
              ),
              if (_retry != null && !_loadingQuestion && !_loadingFeedback)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry'),
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _questionAnswer() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          _title('AI Interviewer', icon: Icons.smart_toy_outlined),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kBubble,
              borderRadius: BorderRadius.circular(16),
              border: _isDark
                  ? null
                  : Border.all(color: kPurple.withOpacity(0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [_chip(_type), _chip(_difficulty)],
                ),
                const SizedBox(height: 12),
                SelectableText(
                  _question!,
                  style: const TextStyle(
                      color: Color(0xFF202033), fontSize: 17, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _title('Your answer', icon: Icons.edit_outlined),
          TextField(
            controller: _answerController,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            decoration: _dec('Type your answer here...'),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('$_wordCount words',
                  style: TextStyle(
                      fontSize: 12,
                      color: _isDark ? Colors.white54 : Colors.black45)),
            ),
          ),
          const SizedBox(height: 8),
          _button(
            'Submit Answer & Get AI Feedback',
            _loadingFeedback ? null : submitAnswer,
            _loadingFeedback,
            loadingText: 'Evaluating your answer...',
          ),
        ],
      );

  Widget _evaluation() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('AI Evaluation', icon: Icons.insights),
          _scoreCard(),
          _section('Strengths', Icons.check_circle_outline, Colors.green,
              _items('strengths')),
          _section('To improve', Icons.warning_amber_rounded, Colors.orange,
              _items('weaknesses')),
          if (_feedback!['improved_answer'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome,
                            color: kPurple, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('Suggested answer',
                              style: TextStyle(
                                  color: kPurple,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                        ),
                        IconButton(
                          tooltip: 'Copy',
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () =>
                              _copy('${_feedback!['improved_answer']}'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SelectableText('${_feedback!['improved_answer']}',
                        style: const TextStyle(height: 1.4)),
                  ],
                ),
              ),
            ),
          _section('Recommendations', Icons.lightbulb_outline, kPurple,
              _items('recommendations')),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _loadingQuestion ? null : generateQuestion,
              icon: const Icon(Icons.refresh),
              label: const Text('New question'),
              style: OutlinedButton.styleFrom(
                foregroundColor: kPurple,
                side: const BorderSide(color: kPurple),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      );

  Widget _evaluationPlaceholder() => _card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(Icons.insights,
                  size: 48, color: kPurple.withOpacity(0.5)),
              const SizedBox(height: 12),
              const Text('Your evaluation will appear here',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('Generate a question, answer it, and get your score.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: _isDark ? Colors.white54 : Colors.black45)),
            ],
          ),
        ),
      );

  Widget _historyCard() {
    if (_history.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.history, color: kPurple, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Session history',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _colorFor(_average).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('Average: $_average / 100',
                      style: TextStyle(
                          color: _colorFor(_average),
                          fontWeight: FontWeight.w600)),
                ),
                IconButton(
                  tooltip: 'Clear history',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => setState(_history.clear),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _history.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Text('#${_history.length - i}',
                        style: const TextStyle(
                            color: kPurple, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${_history[i]['question']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${_history[i]['score']}',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _colorFor(_history[i]['score'] as int))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _leftColumn() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _configCard(),
          if (_error != null) _errorBox(),
          if (_question != null) _questionAnswer(),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _isDark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      child: Scaffold(
        backgroundColor: _isDark ? Colors.black : kBgLight,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1200 : 560),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(wide ? 32 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(),
                        const SizedBox(height: 24),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _leftColumn()),
                              const SizedBox(width: 32),
                              Expanded(
                                child: _feedback != null
                                    ? _evaluation()
                                    : _evaluationPlaceholder(),
                              ),
                            ],
                          )
                        else ...[
                          _leftColumn(),
                          if (_feedback != null) ...[
                            const SizedBox(height: 24),
                            _evaluation(),
                          ],
                        ],
                        _historyCard(),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}