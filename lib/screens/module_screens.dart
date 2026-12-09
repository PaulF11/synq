import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';

import '../models/demo_models.dart';
import '../models/quiz_content.dart';
import '../state/synq_state.dart';
import '../theme/synq_theme.dart';
import '../widgets/synq_shell.dart';

class _QuizQuestionDraft {
  final prompt = TextEditingController();
  final options = TextEditingController(text: 'Option A, Option B');
  final correctOption = TextEditingController(text: '1');

  void dispose() {
    prompt.dispose();
    options.dispose();
    correctOption.dispose();
  }
}

class _QuizPlayerQuestion {
  const _QuizPlayerQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    this.correctOption,
    this.explanation,
  });

  final String id;
  final String prompt;
  final List<String> options;
  final int? correctOption;
  final String? explanation;
}

Widget? _liveDataStatus(BuildContext context, SynqState state) {
  if (state.liveDataLoading) {
    return const Center(child: CircularProgressIndicator());
  }
  final error = state.liveDataError;
  if (error == null) return null;
  return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Could not load live data: $error'),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: state.refreshLiveData,
          child: const Text('Retry'),
        ),
      ],
    ),
  );
}

class QuizzesScreen extends StatefulWidget {
  const QuizzesScreen({super.key});

  @override
  State<QuizzesScreen> createState() => _QuizzesScreenState();
}

class _QuizzesScreenState extends State<QuizzesScreen> {
  String searchQuery = '';
  String difficultyFilter = 'All';
  String subjectFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    final liveStatus = state.demoMode ? null : _liveDataStatus(context, state);
    if (liveStatus != null) return liveStatus;
    final quizzes = state.quizzes.where((quiz) {
      final query = searchQuery.toLowerCase();
      final matchesText =
          quiz.title.toLowerCase().contains(query) ||
          quiz.subject.toLowerCase().contains(query) ||
          quiz.description.toLowerCase().contains(query);
      final matchesDifficulty =
          difficultyFilter == 'All' || quiz.difficulty == difficultyFilter;
      final matchesSubject =
          subjectFilter == 'All' || quiz.subject == subjectFilter;
      return matchesText && matchesDifficulty && matchesSubject;
    }).toList();
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1200
        ? 3
        : width >= 700
        ? 2
        : 1;
    return SingleChildScrollView(
      padding: EdgeInsets.all(width < 600 ? 20 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'A little practice. A lot of progress.',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Explore peer-created quizzes and build your confidence.',
            style: TextStyle(fontSize: 14, color: SynqTheme.slate),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: state.demoMode ? null : () => _showCreateQuiz(context),
              icon: const Icon(Icons.add),
              label: const Text('Create quiz'),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: (value) => setState(() => searchQuery = value.trim()),
            decoration: const InputDecoration(
              hintText: 'Search quizzes or subjects',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  initialValue: difficultyFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Difficulty'),
                  items: const [
                    DropdownMenuItem(
                      value: 'All',
                      child: Text('All difficulties'),
                    ),
                    DropdownMenuItem(
                      value: 'Beginner',
                      child: Text('Beginner'),
                    ),
                    DropdownMenuItem(
                      value: 'Intermediate',
                      child: Text('Intermediate'),
                    ),
                    DropdownMenuItem(
                      value: 'Advanced',
                      child: Text('Advanced'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => difficultyFilter = value ?? 'All'),
                ),
              ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  initialValue: subjectFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem(
                      value: 'All',
                      child: Text('All categories'),
                    ),
                    for (final subject
                        in state.quizzes.map((quiz) => quiz.subject).toSet())
                      DropdownMenuItem(value: subject, child: Text(subject)),
                  ],
                  onChanged: (value) =>
                      setState(() => subjectFilter = value ?? 'All'),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() {
                  searchQuery = '';
                  difficultyFilter = 'All';
                  subjectFilter = 'All';
                }),
                icon: const Icon(Icons.clear),
                label: const Text('Clear filters'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (quizzes.isEmpty)
            Text(
              state.quizzes.isEmpty
                  ? 'No quizzes have been published yet.'
                  : 'No matching quizzes are available.',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 24,
                mainAxisSpacing: 24,
                childAspectRatio: 1.48,
              ),
              itemCount: quizzes.length,
              itemBuilder: (_, index) {
                final quiz = quizzes[index];
                final isOwner = quiz.ownerId == state.studentId;
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 5, color: SynqTheme.primary),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                children: [
                                  _Badge(quiz.subject),
                                  if (!quiz.published) const _Badge('Draft'),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                quiz.title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                quiz.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SynqTheme.slate,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${quiz.questions} questions  ·  ${quiz.minutes} min',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SynqTheme.slate,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  _Badge(quiz.difficulty),
                                  const Spacer(),
                                  if (isOwner && quiz.id != null)
                                    IconButton(
                                      tooltip: 'Edit or publish quiz',
                                      onPressed: () => _editQuiz(quiz),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                  TextButton(
                                    onPressed: quiz.id == null
                                        ? () => _startQuiz(context, quiz)
                                        : (quiz.published || isOwner
                                              ? () => _startQuiz(context, quiz)
                                              : null),
                                    child: Text(
                                      quiz.id == null || quiz.published
                                          ? 'Start quiz →'
                                          : 'Preview →',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _editQuiz(QuizSummary quiz) async {
    final title = TextEditingController(text: quiz.title);
    final subject = TextEditingController(text: quiz.subject);
    var difficulty = quiz.difficulty;
    var published = quiz.published;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Edit quiz'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: subject,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              DropdownButtonFormField<String>(
                initialValue: difficulty,
                items: const [
                  DropdownMenuItem(value: 'Beginner', child: Text('Beginner')),
                  DropdownMenuItem(
                    value: 'Intermediate',
                    child: Text('Intermediate'),
                  ),
                  DropdownMenuItem(value: 'Advanced', child: Text('Advanced')),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => difficulty = value);
                },
                decoration: const InputDecoration(labelText: 'Difficulty'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Published'),
                value: published,
                onChanged: (value) => setDialogState(() => published = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final state = context.read<SynqState>();
                try {
                  await state.api.updateQuiz(quiz.id!, {
                    'title': title.text.trim(),
                    'subject': subject.text.trim(),
                    'difficulty': difficulty,
                    'published': published,
                  });
                  await state.refreshLiveData();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (error) {
                  if (messenger.mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Could not update quiz: $error')),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    subject.dispose();
  }

  Future<void> _startQuiz(BuildContext context, QuizSummary quiz) async {
    final messenger = ScaffoldMessenger.of(context);
    if (quiz.id != null) {
      try {
        final state = context.read<SynqState>();
        final data = await state.api.getQuiz(quiz.id!);
        final questions = data['questions'] as List<dynamic>? ?? const [];
        if (questions.isEmpty) throw Exception('The quiz has no questions');
        if (!context.mounted) return;
        final playerQuestions = questions.map((item) {
          final question = item as Map<String, dynamic>;
          final rawOptions = question['options'];
          final options = rawOptions is List
              ? rawOptions.cast<Object>().map((value) => '$value').toList()
              : <String>[];
          return _QuizPlayerQuestion(
            id: question['id'] as String,
            prompt: question['prompt'] as String,
            options: options,
          );
        }).toList();
        await _showQuizPlayer(
          quiz,
          playerQuestions,
          liveSubmit: (selectedAnswers, elapsedMs) async {
            final attemptKey = _newAttemptKey();
            final challengeId = state.pendingChallengeId;
            if (challengeId != null && state.pendingChallengeQuizId == quiz.id) {
              final result = await state.api.submitChallenge(
                challengeId: challengeId,
                attemptKey: attemptKey,
                elapsedMs: elapsedMs,
                answers: [
                  for (var index = 0; index < playerQuestions.length; index++)
                    {
                      'questionId': playerQuestions[index].id,
                      'selectedOption': selectedAnswers[index],
                    },
                ],
              );
              state.pendingChallengeId = null;
              state.pendingChallengeQuizId = null;
              await state.refreshLiveData();
              return result;
            }
            final result = await state.api.submitQuizAttempt(quiz.id!, {
              'attemptKey': attemptKey,
              'answers': [
                for (var index = 0; index < playerQuestions.length; index++)
                  {
                    'questionId': playerQuestions[index].id,
                    'selectedOption': selectedAnswers[index],
                  },
              ],
            });
            await state.refreshLiveData();
            return result;
          },
        );
        return;
      } catch (error) {
        if (messenger.mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text('Could not start quiz: $error')),
          );
        }
        return;
      }
    }
    final content = demoQuizContent.firstWhere(
      (item) => item.title == quiz.title,
      orElse: () => demoQuizContent.first,
    );
    await _showQuizPlayer(
      quiz,
      content.questions
          .map(
            (question) => _QuizPlayerQuestion(
              id: 'demo-${content.title}-${content.questions.indexOf(question)}',
              prompt: question.prompt,
              options: question.options,
              correctOption: question.correctOption,
              explanation: question.explanation,
            ),
          )
          .toList(),
      liveSubmit: null,
    );
  }

  String _newAttemptKey() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> _showQuizPlayer(
    QuizSummary quiz,
    List<_QuizPlayerQuestion> questions, {
    Future<Map<String, dynamic>> Function(
      List<int?> selectedAnswers,
      int elapsedMs,
    )? liveSubmit,
  }) async {
    var stage = 0;
    var questionIndex = 0;
    final stopwatch = Stopwatch();
    final selectedAnswers = List<int?>.filled(questions.length, null);
    Map<String, dynamic>? result;
    bool submitting = false;
    String? submitError;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          Future<void> submit() async {
            if (selectedAnswers.any((answer) => answer == null)) {
              setDialogState(
                () => submitError =
                    'Please answer every question before submitting.',
              );
              return;
            }
            final confirmed = await showDialog<bool>(
              context: dialogContext,
              builder: (_) => AlertDialog(
                title: const Text('Submit quiz?'),
                content: const Text(
                  'You will receive your score and answer explanations.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Keep editing'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Submit'),
                  ),
                ],
              ),
            );
            if (confirmed != true) return;
            setDialogState(() {
              submitting = true;
              submitError = null;
            });
            try {
              if (liveSubmit != null) {
                stopwatch.stop();
                result = await liveSubmit(
                  selectedAnswers,
                  stopwatch.elapsedMilliseconds,
                );
              } else {
                var correct = 0;
                final reviews = <Map<String, dynamic>>[];
                for (var index = 0; index < questions.length; index++) {
                  final question = questions[index];
                  final isCorrect =
                      selectedAnswers[index] == question.correctOption;
                  if (isCorrect) correct++;
                  reviews.add({
                    'questionId': question.id,
                    'prompt': question.prompt,
                    'options': question.options,
                    'selectedOption': selectedAnswers[index],
                    'correctOption': question.correctOption,
                    'isCorrect': isCorrect,
                    'explanation': question.explanation,
                  });
                }
                result = {
                  'score': ((correct / questions.length) * 100).round(),
                  'correct': correct,
                  'total': questions.length,
                  'answers': reviews,
                };
              }
              setDialogState(() {
                stage = 2;
                submitting = false;
              });
            } catch (error) {
              setDialogState(() {
                submitting = false;
                submitError = 'Could not submit quiz: $error';
              });
            }
          }

          Widget playerActions() => Wrap(
            spacing: 8,
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: submitting
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('Exit'),
              ),
              if (questionIndex > 0)
                OutlinedButton(
                  onPressed: submitting
                      ? null
                      : () => setDialogState(() => questionIndex--),
                  child: const Text('Previous'),
                ),
              if (questionIndex < questions.length - 1)
                FilledButton(
                  onPressed: selectedAnswers[questionIndex] == null
                      ? null
                      : () => setDialogState(() => questionIndex++),
                  child: const Text('Next'),
                )
              else
                FilledButton(
                  onPressed: submitting ? null : submit,
                  child: Text(submitting ? 'Submitting…' : 'Submit quiz'),
                ),
            ],
          );

          return AlertDialog(
            title: Text(quiz.title),
            content: SizedBox(
              width: 620,
              child: SingleChildScrollView(
                child: stage == 0
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(quiz.description),
                          const SizedBox(height: 16),
                          Text('Category: ${quiz.subject}'),
                          Text('Difficulty: ${quiz.difficulty}'),
                          Text('Questions: ${questions.length}'),
                          Text('Time estimate: ${quiz.minutes} minutes'),
                          const SizedBox(height: 12),
                          const Text(
                            'Choose one answer for every question. You can change answers before submitting.',
                          ),
                        ],
                      )
                    : stage == 1
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: (questionIndex + 1) / questions.length,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Question ${questionIndex + 1} of ${questions.length}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            questions[questionIndex].prompt,
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 12),
                          RadioGroup<int>(
                            groupValue: selectedAnswers[questionIndex],
                            onChanged: (value) => setDialogState(
                              () => selectedAnswers[questionIndex] = value,
                            ),
                            child: Column(
                              children: [
                                for (
                                  var optionIndex = 0;
                                  optionIndex <
                                      questions[questionIndex].options.length;
                                  optionIndex++
                                )
                                  RadioListTile<int>(
                                    value: optionIndex,
                                    title: Text(
                                      questions[questionIndex]
                                          .options[optionIndex],
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                              ],
                            ),
                          ),
                          if (submitError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                submitError!,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                        ],
                      )
                    : stage == 2
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Score: ${result?['score'] ?? 0}%',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: SynqTheme.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${result?['correct'] ?? 0} of ${result?['total'] ?? questions.length} answers correct',
                          ),
                        ],
                      )
                    : stage == 3
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final answer
                              in (result?['answers'] as List<dynamic>? ??
                                  const []))
                            Builder(
                              builder: (_) {
                                final row = answer as Map<String, dynamic>;
                                final isCorrect =
                                    row['isCorrect'] == true ||
                                    row['isCorrect'] == 1;
                                final selected = row['selectedOption'];
                                final correct = row['correctOption'];
                                final options =
                                    (row['options'] as List<dynamic>? ??
                                            const [])
                                        .map((value) => '$value')
                                        .toList();
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          row['prompt'] as String? ??
                                              'Question',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Your answer: ${selected is int && selected >= 0 && selected < options.length ? options[selected] : 'Unanswered'}',
                                          style: TextStyle(
                                            color: isCorrect
                                                ? SynqTheme.positive
                                                : Colors.red,
                                          ),
                                        ),
                                        if (!isCorrect &&
                                            correct is int &&
                                            correct >= 0 &&
                                            correct < options.length)
                                          Text(
                                            'Correct answer: ${options[correct]}',
                                          ),
                                        if (row['explanation'] != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 8,
                                            ),
                                            child: Text(
                                              '${row['explanation']}',
                                              style: const TextStyle(
                                                color: SynqTheme.slate,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            actions: stage == 0
                ? [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Back'),
                    ),
                    FilledButton(
                      onPressed: () => setDialogState(() {
                        stopwatch
                          ..reset()
                          ..start();
                        stage = 1;
                        questionIndex = 0;
                      }),
                      child: const Text('Begin quiz'),
                    ),
                  ]
                : stage == 1
                ? [playerActions()]
                : stage == 2
                ? [
                    OutlinedButton(
                      onPressed: () => setDialogState(() => stage = 3),
                      child: const Text('Review answers'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await _startQuiz(context, quiz);
                      },
                      child: const Text('Retake quiz'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Back to quizzes'),
                    ),
                  ]
                : [
                    OutlinedButton(
                      onPressed: () => setDialogState(() => stage = 2),
                      child: const Text('Back to result'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await _startQuiz(context, quiz);
                      },
                      child: const Text('Retake quiz'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Back to quizzes'),
                    ),
                  ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateQuiz(BuildContext context) async {
    final title = TextEditingController();
    final subject = TextEditingController(text: 'General');
    final questions = <_QuizQuestionDraft>[_QuizQuestionDraft()];
    var published = false;
    String? formError;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Create quiz'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Quiz title'),
                ),
                TextField(
                  controller: subject,
                  decoration: const InputDecoration(labelText: 'Subject'),
                ),
                for (var index = 0; index < questions.length; index++)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Question ${index + 1}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextField(
                            controller: questions[index].prompt,
                            decoration: const InputDecoration(
                              labelText: 'Question',
                            ),
                          ),
                          TextField(
                            controller: questions[index].options,
                            decoration: const InputDecoration(
                              labelText: 'Options, separated by commas',
                            ),
                          ),
                          TextField(
                            controller: questions[index].correctOption,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Correct option number (starts at 1)',
                            ),
                          ),
                          if (questions.length > 1)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  final removed = questions.removeAt(index);
                                  removed.dispose();
                                  setDialogState(() => formError = null);
                                },
                                child: const Text('Remove question'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setDialogState(() {
                      questions.add(_QuizQuestionDraft());
                      formError = null;
                    }),
                    icon: const Icon(Icons.add),
                    label: const Text('Add question'),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publish immediately'),
                  value: published,
                  onChanged: (value) => setDialogState(() => published = value),
                ),
                if (formError != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formError!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final questionPayload = <Map<String, dynamic>>[];
                for (final draft in questions) {
                  final optionList = draft.options.text
                      .split(',')
                      .map((item) => item.trim())
                      .where((item) => item.isNotEmpty)
                      .toList();
                  final correctNumber = int.tryParse(draft.correctOption.text);
                  if (draft.prompt.text.trim().isEmpty ||
                      optionList.length < 2 ||
                      correctNumber == null ||
                      correctNumber < 1 ||
                      correctNumber > optionList.length) {
                    setDialogState(
                      () => formError =
                          'Each question needs a prompt, at least two options, and a valid correct option number.',
                    );
                    return;
                  }
                  questionPayload.add({
                    'prompt': draft.prompt.text.trim(),
                    'options': optionList,
                    'correctOption': correctNumber - 1,
                  });
                }
                if (title.text.trim().length < 2 ||
                    subject.text.trim().length < 2) {
                  setDialogState(
                    () => formError = 'Enter a quiz title and subject.',
                  );
                  return;
                }
                final messenger = ScaffoldMessenger.of(dialogContext);
                try {
                  final state = context.read<SynqState>();
                  await state.api.createQuiz({
                    'title': title.text.trim(),
                    'subject': subject.text.trim(),
                    'difficulty': 'Beginner',
                    'timeLimitMinutes': 10,
                    'published': published,
                    'questions': questionPayload,
                  });
                  if (!dialogContext.mounted) return;
                  await state.refreshLiveData();
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                } catch (error) {
                  if (messenger.mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Could not create quiz: $error')),
                    );
                  }
                }
              },
              child: Text(published ? 'Publish' : 'Save draft'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    subject.dispose();
    for (final question in questions) {
      question.dispose();
    }
  }
}

class DiscussionsScreen extends StatefulWidget {
  const DiscussionsScreen({super.key});

  @override
  State<DiscussionsScreen> createState() => _DiscussionsScreenState();
}

class _DiscussionsScreenState extends State<DiscussionsScreen> {
  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    final liveStatus = state.demoMode ? null : _liveDataStatus(context, state);
    if (liveStatus != null) return liveStatus;
    final posts = state.discussions;
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 36),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Learn together.',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton.icon(
                onPressed: _showPostDialog,
                icon: const Icon(Icons.add),
                label: const Text('New question'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (posts.isEmpty)
            const Text('No questions have been posted yet.')
          else
            for (final post in posts)
              Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(20),
                title: Text(
                  post.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${post.answers} answers · ${post.subject} · ${post.author} · ${post.age}',
                  ),
                ),
                trailing: post.authorId == state.studentId && post.id != null
                    ? PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') _editDiscussion(post);
                          if (action == 'delete') _deleteDiscussion(post);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      )
                    : const Icon(Icons.arrow_forward),
                onTap: () => _openDiscussion(post),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showPostDialog() async {
    final state = context.read<SynqState>();
    var title = '';
    var subject = 'General';
    var body = '';
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final demoMode = state.demoMode;
        return AlertDialog(
          title: const Text('Ask a question'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    onSaved: (value) => title = value?.trim() ?? '',
                    maxLength: 180,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (value) => (value?.trim().length ?? 0) < 2
                        ? 'Enter a title with at least 2 characters.'
                        : null,
                  ),
                  TextFormField(
                    initialValue: subject,
                    onSaved: (value) => subject = value?.trim() ?? '',
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    validator: (value) => (value?.trim().length ?? 0) < 2
                        ? 'Enter a subject with at least 2 characters.'
                        : null,
                  ),
                  TextFormField(
                    onSaved: (value) => body = value?.trim() ?? '',
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 5000,
                    decoration: const InputDecoration(
                      labelText: 'Question details',
                    ),
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? 'Enter question details.'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                formKey.currentState!.save();
                if (state.demoMode) {
                  state.addDiscussion(
                    DiscussionPost(
                      title: title,
                      subject: subject,
                      author: state.userName,
                      answers: 0,
                      age: 'Just now',
                      body: body,
                    ),
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Question added locally (demo only).'),
                      ),
                    );
                  }
                  return;
                }
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await state.api.createDiscussion({
                    'title': title,
                    'subject': subject,
                    'body': body,
                  });
                  await state.refreshLiveData();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (error) {
                  if (messenger.mounted) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Could not post question: $error'),
                      ),
                    );
                  }
                }
              },
              child: Text(demoMode ? 'Post locally' : 'Post'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openDiscussion(DiscussionPost post) async {
    if (post.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Demo discussions are not connected to the backend.'),
        ),
      );
      return;
    }
    final state = context.read<SynqState>();
    final reply = TextEditingController();
    var answers = state.api.getDiscussionAnswers(post.id!);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(post.title),
          content: SizedBox(
            width: 600,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.body ?? ''),
                const SizedBox(height: 12),
                Flexible(
                  child: FutureBuilder<List<dynamic>>(
                    future: answers,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Text(
                          'Could not load answers: ${snapshot.error}',
                        );
                      }
                      final items = snapshot.data ?? const [];
                      if (items.isEmpty) return const Text('No answers yet.');
                      return ListView(
                        shrinkWrap: true,
                        children: [
                          for (final item in items)
                            Builder(
                              builder: (_) {
                                final answer = item as Map<String, dynamic>;
                                final answerId = answer['id'] as String;
                                final hasVoted =
                                    answer['has_voted'] == true ||
                                    answer['has_voted'] == 1;
                                final isOwner =
                                    post.authorId == state.studentId;
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(answer['body'] as String),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                answer['author_name']
                                                        as String? ??
                                                    'SYNQ student',
                                                style: const TextStyle(
                                                  color: SynqTheme.slate,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: hasVoted
                                                  ? 'Remove vote'
                                                  : 'Upvote',
                                              onPressed: () async {
                                                try {
                                                  if (hasVoted) {
                                                    await state.api
                                                        .removeAnswerVote(
                                                          answerId,
                                                        );
                                                  } else {
                                                    await state.api.voteAnswer(
                                                      answerId,
                                                    );
                                                  }
                                                  setDialogState(() {
                                                    answers = state.api
                                                        .getDiscussionAnswers(
                                                          post.id!,
                                                        );
                                                  });
                                                } catch (error) {
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Could not update vote: $error',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                              icon: Icon(
                                                hasVoted
                                                    ? Icons.thumb_up
                                                    : Icons.thumb_up_outlined,
                                              ),
                                            ),
                                            Text(
                                              '${_intValue(answer['vote_count'])}',
                                            ),
                                            if (answer['author_id'] ==
                                                state.studentId)
                                              PopupMenuButton<String>(
                                                tooltip: 'Manage answer',
                                                onSelected: (action) =>
                                                    _manageAnswer(
                                                      answerId,
                                                      answer['body'] as String,
                                                      action,
                                                      () => setDialogState(() {
                                                        answers = state.api
                                                            .getDiscussionAnswers(
                                                              post.id!,
                                                            );
                                                      }),
                                                    ),
                                                itemBuilder: (_) => const [
                                                  PopupMenuItem(
                                                    value: 'edit',
                                                    child: Text('Edit answer'),
                                                  ),
                                                  PopupMenuItem(
                                                    value: 'delete',
                                                    child: Text(
                                                      'Delete answer',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            if (isOwner &&
                                                answer['accepted'] != true &&
                                                answer['accepted'] != 1)
                                              IconButton(
                                                tooltip: 'Accept answer',
                                                onPressed: () async {
                                                  try {
                                                    await state.api
                                                        .acceptAnswer(answerId);
                                                    setDialogState(() {
                                                      answers = state.api
                                                          .getDiscussionAnswers(
                                                            post.id!,
                                                          );
                                                    });
                                                  } catch (error) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            'Could not accept answer: $error',
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  }
                                                },
                                                icon: const Icon(
                                                  Icons.check_circle_outline,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (answer['accepted'] == true ||
                                            answer['accepted'] == 1)
                                          const Text(
                                            'Accepted answer',
                                            style: TextStyle(
                                              color: SynqTheme.positive,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reply,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Write an answer',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                if (reply.text.trim().isEmpty) return;
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await state.api.createAnswer(post.id!, reply.text.trim());
                  reply.clear();
                  setDialogState(() {
                    answers = state.api.getDiscussionAnswers(post.id!);
                  });
                  await state.refreshLiveData();
                } catch (error) {
                  if (messenger.mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Could not post answer: $error')),
                    );
                  }
                }
              },
              child: const Text('Answer'),
            ),
          ],
        ),
      ),
    );
    reply.dispose();
  }

  Future<void> _manageAnswer(
    String answerId,
    String currentBody,
    String action,
    VoidCallback refresh,
  ) async {
    final state = context.read<SynqState>();
    final messenger = ScaffoldMessenger.of(context);
    if (action == 'edit') {
      final controller = TextEditingController(text: currentBody);
      final updatedBody = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Edit answer'),
          content: TextField(
            controller: controller,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Answer'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (updatedBody == null) return;
      try {
        await state.api.updateAnswer(answerId, updatedBody);
        refresh();
      } catch (error) {
        if (messenger.mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text('Could not update answer: $error')),
          );
        }
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete answer?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await state.api.deleteAnswer(answerId);
      refresh();
      await state.refreshLiveData();
    } catch (error) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not delete answer: $error')),
        );
      }
    }
  }

  Future<void> _editDiscussion(DiscussionPost post) async {
    final title = TextEditingController(text: post.title);
    final subject = TextEditingController(text: post.subject);
    final body = TextEditingController(text: post.body);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit question'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: subject,
              decoration: const InputDecoration(labelText: 'Subject'),
            ),
            TextField(
              controller: body,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Details'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                final state = context.read<SynqState>();
                await state.api.updateDiscussion(post.id!, {
                  'title': title.text.trim(),
                  'subject': subject.text.trim(),
                  'body': body.text.trim(),
                });
                await state.refreshLiveData();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (messenger.mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Could not update question: $error'),
                    ),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    title.dispose();
    subject.dispose();
    body.dispose();
  }

  Future<void> _deleteDiscussion(DiscussionPost post) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete question?'),
        content: const Text('This also removes its answers.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      final state = context.read<SynqState>();
      await state.api.deleteDiscussion(post.id!);
      await state.refreshLiveData();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete question: $error')),
      );
    }
  }
}

class StudyMaterialsScreen extends StatefulWidget {
  const StudyMaterialsScreen({super.key});

  @override
  State<StudyMaterialsScreen> createState() => _StudyMaterialsScreenState();
}

class _StudyMaterialsScreenState extends State<StudyMaterialsScreen> {
  String _query = '';

  Future<void> _download(BuildContext context, StudyMaterial material) async {
    if (material.id == null) return;
    try {
      final bytes = await context.read<SynqState>().api.downloadMaterial(
        material.id!,
      );
      final extension = material.fileExtension;
      final title = material.title.trim();
      final fileName = extension == null || extension.isEmpty ||
              title.toLowerCase().endsWith('.$extension')
          ? title
          : '$title.$extension';
      final savedFile = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        dialogTitle: 'Save study material',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedFile == null ? 'Download canceled.' : 'Study material saved.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Download failed: $error')));
    }
  }

  Future<void> _share(BuildContext context, StudyMaterial material) async {
    if (material.id == null) return;
    try {
      final api = context.read<SynqState>().api;
      final values = await Future.wait([api.getConnections(), api.getStudyGroups()]);
      if (!context.mounted) return;
      final connections = values[0];
      final groups = values[1];
      final selectedStudents = <String>{};
      final selectedGroups = <String>{};
      var visibility = 'groups';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Share study material'),
            content: SizedBox(
              width: 520,
              height: 420,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: visibility,
                      decoration: const InputDecoration(labelText: 'Visibility'),
                      items: const [
                        DropdownMenuItem(value: 'groups', child: Text('Shared groups and selected connections')),
                        DropdownMenuItem(value: 'public', child: Text('Public to registered students')),
                      ],
                      onChanged: (value) => setDialogState(() => visibility = value ?? 'groups'),
                    ),
                    const SizedBox(height: 16),
                    const Text('Connected students', style: TextStyle(fontWeight: FontWeight.w700)),
                    if (connections.isEmpty)
                      const Text('No connections available.'),
                    for (final row in connections)
                      CheckboxListTile(
                        value: selectedStudents.contains(row['id'] as String? ?? ''),
                        title: Text(row['full_name'] as String? ?? 'Student'),
                        onChanged: (checked) => setDialogState(() {
                          final id = row['id'] as String? ?? '';
                          if (checked == true) {
                            selectedStudents.add(id);
                          } else {
                            selectedStudents.remove(id);
                          }
                        }),
                      ),
                    const SizedBox(height: 12),
                    const Text('Study groups', style: TextStyle(fontWeight: FontWeight.w700)),
                    if (groups.isEmpty)
                      const Text('No groups available.'),
                    for (final row in groups)
                      CheckboxListTile(
                        value: selectedGroups.contains(row['id'] as String? ?? ''),
                        title: Text(row['name'] as String? ?? 'Study group'),
                        onChanged: (checked) => setDialogState(() {
                          final id = row['id'] as String? ?? '';
                          if (checked == true) {
                            selectedGroups.add(id);
                          } else {
                            selectedGroups.remove(id);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save sharing')),
          ],
          ),
        ),
      );
      if (confirmed != true || !context.mounted) return;
      await api.shareMaterial(
        materialId: material.id!,
        visibility: visibility,
        studentIds: selectedStudents.toList(),
        groupIds: selectedGroups.toList(),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Material sharing updated.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update sharing: $error')),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context, StudyMaterial material) async {
    if (material.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete study material?'),
        content: const Text('The file and its metadata will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final state = context.read<SynqState>();
      await state.api.deleteMaterial(material.id!);
      await state.refreshLiveData();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete material: $error')),
      );
    }
  }

  Future<void> _pickAndUpload(BuildContext context) async {
    final state = context.read<SynqState>();
    final messenger = ScaffoldMessenger.of(context);
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'pptx', 'png', 'jpg', 'jpeg'],
    );
    if (!context.mounted) return;
    if (files.isEmpty) return;
    final file = files.first;
    final mimeType = _mimeTypeFor(file.name);
    if (mimeType == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Choose a supported file type.')),
      );
      return;
    }

    final title = TextEditingController(text: file.name);
    final description = TextEditingController();
    final subject = TextEditingController(text: 'General');
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Material details'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: title,
                  maxLength: 180,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Enter a title with at least 2 characters.'
                      : null,
                ),
                TextFormField(
                  controller: description,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                ),
                TextFormField(
                  controller: subject,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Enter a subject with at least 2 characters.'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Upload'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      title.dispose();
      description.dispose();
      subject.dispose();
      return;
    }
    try {
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      await state.api.uploadMaterial(
        title: title.text.trim(),
        description: description.text.trim(),
        subject: subject.text.trim(),
        fileName: file.name,
        mimeType: mimeType,
        bytes: bytes,
      );
      await state.refreshLiveData();
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Study material uploaded.')),
        );
      }
    } catch (error) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Upload failed: $error')),
        );
      }
    } finally {
      title.dispose();
      description.dispose();
      subject.dispose();
    }
  }

  String? _mimeTypeFor(String fileName) {
    final extension = fileName.toLowerCase().split('.').last;
    return switch (extension) {
      'pdf' => 'application/pdf',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'pptx' =>
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    final liveStatus = state.demoMode ? null : _liveDataStatus(context, state);
    if (liveStatus != null) return liveStatus;
    final query = _query.toLowerCase().trim();
    final materials = state.materials.where((material) {
      return material.title.toLowerCase().contains(query) ||
          material.subject.toLowerCase().contains(query) ||
          (material.description?.toLowerCase().contains(query) ?? false);
    }).toList();
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Study materials',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              labelText: 'Search materials',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: state.demoMode ? null : () => _pickAndUpload(context),
              icon: const Icon(Icons.upload_file),
              label: const Text('Upload material'),
            ),
          ),
          const SizedBox(height: 16),
          if (materials.isEmpty)
            Text(
              query.isEmpty
                  ? 'No study materials have been uploaded yet.'
                  : 'No materials match your search.',
              style: const TextStyle(color: SynqTheme.slate),
            ),
          for (final material in materials)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: SynqTheme.lightIndigo,
                  child: Icon(
                    Icons.picture_as_pdf_outlined,
                    color: SynqTheme.primary,
                  ),
                ),
                title: Text(
                  material.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    if (material.description?.isNotEmpty == true)
                      material.description!,
                    material.subject,
                    material.uploader,
                    material.size,
                  ].join(' · '),
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Download',
                      onPressed: material.id == null
                          ? null
                          : () => _download(context, material),
                      icon: const Icon(Icons.download_outlined),
                    ),
                    if (material.id != null &&
                        material.uploaderId == state.studentId)
                      IconButton(
                        tooltip: 'Share',
                        onPressed: () => _share(context, material),
                        icon: const Icon(Icons.share_outlined),
                      ),
                    if (material.id != null &&
                        material.uploaderId == state.studentId)
                      IconButton(
                        tooltip: 'Delete',
                        onPressed: () => _delete(context, material),
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late Future<Map<String, dynamic>> friendData;

  @override
  void initState() {
    super.initState();
    final state = context.read<SynqState>();
    friendData = state.demoMode
        ? Future.value(const <String, dynamic>{})
        : state.api.getFriends();
  }

  void _reload() {
    setState(() => friendData = context.read<SynqState>().api.getFriends());
  }

  Future<void> _respond(String requestId, String status) async {
    try {
      await context.read<SynqState>().api.respondFriendRequest(
        requestId,
        status,
      );
      if (mounted) _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update friend request: $error')),
      );
    }
  }

  Future<void> _removeFriend(String studentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove friend?'),
        content: const Text(
          'This student will no longer appear in your friends.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<SynqState>().api.removeFriend(studentId);
      if (mounted) _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove friend: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Friends',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Discover students in Collaboration and connect through shared academic interests.',
            style: TextStyle(color: SynqTheme.slate),
          ),
          const SizedBox(height: 24),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Use Collaboration to discover students and send connection requests.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (state.demoMode)
            const Center(
              child: Text(
                'Friends and requests require a live student account.',
              ),
            )
          else
            FutureBuilder<Map<String, dynamic>>(
              future: friendData,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Text('Could not load friends: ${snapshot.error}');
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final friends = data['friends'] as List<dynamic>? ?? const [];
                final requests =
                    data['requests'] as Map<String, dynamic>? ?? const {};
                final incoming =
                    requests['incoming'] as List<dynamic>? ?? const [];
                final outgoing =
                    requests['outgoing'] as List<dynamic>? ?? const [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FriendSection(
                      title: 'Your friends',
                      emptyMessage:
                          'No connections yet. Discover students to connect.',
                      items: friends,
                      onRemove: (student) {
                        final id = student['id'] as String?;
                        if (id != null) _removeFriend(id);
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Incoming requests',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (incoming.isEmpty)
                      const ListTile(title: Text('No incoming requests.'))
                    else
                      for (final item in incoming)
                        Builder(
                          builder: (_) {
                            final request = item as Map<String, dynamic>;
                            return Card(
                              child: ListTile(
                                title: Text(
                                  request['full_name'] as String? ??
                                      'SYNQ student',
                                ),
                                trailing: Wrap(
                                  children: [
                                    IconButton(
                                      tooltip: 'Accept request',
                                      onPressed: () => _respond(
                                        request['id'] as String,
                                        'accepted',
                                      ),
                                      icon: const Icon(Icons.check),
                                    ),
                                    IconButton(
                                      tooltip: 'Decline request',
                                      onPressed: () => _respond(
                                        request['id'] as String,
                                        'declined',
                                      ),
                                      icon: const Icon(Icons.close),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    const SizedBox(height: 16),
                    _FriendSection(
                      title: 'Outgoing requests',
                      emptyMessage: 'No outgoing requests.',
                      items: outgoing,
                      nameKey: 'full_name',
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh friends'),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FriendSection extends StatelessWidget {
  const _FriendSection({
    required this.title,
    required this.emptyMessage,
    required this.items,
    this.nameKey = 'full_name',
    this.onRemove,
  });

  final String title;
  final String emptyMessage;
  final List<dynamic> items;
  final String nameKey;
  final ValueChanged<Map<String, dynamic>>? onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        if (items.isEmpty)
          ListTile(title: Text(emptyMessage))
        else
          for (final item in items)
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(
                (item as Map<String, dynamic>)[nameKey] as String? ??
                    'SYNQ student',
              ),
              trailing: onRemove == null
                  ? null
                  : IconButton(
                      tooltip: 'Remove friend',
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () => onRemove!(item),
                    ),
            ),
      ],
    );
  }
}

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late Future<Map<String, dynamic>> progress;

  @override
  void initState() {
    super.initState();
    final state = context.read<SynqState>();
    progress = state.demoMode
        ? Future.value(const <String, dynamic>{})
        : state.api.getProgress();
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<SynqState>().demoMode) {
      return const Center(
        child: Text(
          'Progress appears here after completing quizzes with a live account.',
        ),
      );
    }
    return SingleScrollable(
      child: Padding(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 20 : 36,
        ),
        child: FutureBuilder<Map<String, dynamic>>(
          future: progress,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Text('Could not load progress: ${snapshot.error}');
            }
            final data = snapshot.data ?? const <String, dynamic>{};
            final summary =
                data['summary'] as Map<String, dynamic>? ?? const {};
            final attempts = _intValue(summary['attempt_count']);
            final average = _doubleValue(summary['average_score']);
            final best = _intValue(summary['best_score']);
            final history = data['history'] as List<dynamic>? ?? const [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Learning progress',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    _ProgressCard(
                      title: 'Quizzes completed',
                      value: '$attempts',
                      trend: 'Recorded quiz attempts',
                    ),
                    _ProgressCard(
                      title: 'Average quiz score',
                      value: '${average.toStringAsFixed(1)}%',
                      trend: 'Across completed quizzes',
                    ),
                    _ProgressCard(
                      title: 'Best quiz score',
                      value: '$best%',
                      trend: 'Highest recorded result',
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                const Text(
                  'Recent quiz activity',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (history.isEmpty)
                  const Text('No quiz attempts recorded yet.')
                else
                  for (final item in history)
                    Builder(
                      builder: (_) {
                        final row = item as Map<String, dynamic>;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(row['title'] as String? ?? 'Quiz'),
                          subtitle: Text(row['subject'] as String? ?? ''),
                          trailing: Text('${_intValue(row['score'])}%'),
                        );
                      },
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

int _intValue(dynamic value) =>
    value is int ? value : int.tryParse('$value') ?? 0;

double _doubleValue(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.title,
    required this.value,
    required this.trend,
  });

  final String title;
  final String value;
  final String trend;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 262,
      height: 120,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 12, color: SynqTheme.slate),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                trend,
                style: const TextStyle(fontSize: 10, color: SynqTheme.positive),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late Future<List<dynamic>> entries;

  @override
  void initState() {
    super.initState();
    final state = context.read<SynqState>();
    entries = state.demoMode
        ? Future.value(const <dynamic>[])
        : state.api.getLeaderboard();
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<SynqState>().demoMode) {
      return const Center(
        child: Text(
          'The leaderboard uses points earned by students with live accounts.',
        ),
      );
    }
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 36),
      child: FutureBuilder<List<dynamic>>(
        future: entries,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Text('Could not load the leaderboard: ${snapshot.error}');
          }
          final ranking = snapshot.data ?? const [];
          if (ranking.isEmpty) {
            return const Text('No student points have been recorded yet.');
          }
          return Card(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Global rankings · All SYNQ students',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                for (final item in ranking)
                  Builder(
                    builder: (_) {
                      final entry = item as Map<String, dynamic>;
                      final isCurrentStudent =
                          entry['id'] == context.read<SynqState>().studentId;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 18,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: SynqTheme.border),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 50,
                              child: Text(
                                '${_intValue(entry['position'])}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '${entry['full_name'] ?? 'SYNQ student'}${isCurrentStudent ? ' (you)' : ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${_intValue(entry['points'])} pts',
                              style: const TextStyle(
                                color: SynqTheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

List<String> _parseProfileTags(String value) {
  final unique = <String, String>{};
  for (final item in value.split(',')) {
    final trimmed = item.trim();
    if (trimmed.isNotEmpty) unique.putIfAbsent(trimmed.toLowerCase(), () => trimmed);
  }
  return unique.values.toList();
}

typedef ProfileAvatarPicker = Future<List<PlatformFile>> Function();

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.avatarPicker});

  final ProfileAvatarPicker? avatarPicker;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final formKey = GlobalKey<FormState>();
  final fullName = TextEditingController();
  final username = TextEditingController();
  final program = TextEditingController();
  final university = TextEditingController();
  final yearLevel = TextEditingController();
  final subjects = TextEditingController();
  final skills = TextEditingController();
  final interests = TextEditingController();
  String email = '';
  String? draftAvatarData;
  String? error;
  bool loading = true;
  bool saving = false;
  bool editing = false;
  bool clearAvatar = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    fullName.dispose();
    username.dispose();
    program.dispose();
    university.dispose();
    yearLevel.dispose();
    subjects.dispose();
    skills.dispose();
    interests.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final state = context.read<SynqState>();
    try {
      if (state.demoMode) {
        await state.loadDemoProfile();
      } else {
        await state.loadProfile();
      }
    } catch (loadError) {
      error = 'Could not load your profile: $loadError';
    } finally {
      if (mounted) {
        fullName.text = state.userName;
        username.text = state.userUsername;
        program.text = state.userProgram;
        university.text = state.userUniversity;
        yearLevel.text = state.userYearLevel;
        subjects.text = state.userSubjects.join(', ');
        skills.text = state.userSkills.join(', ');
        interests.text = state.userInterests.join(', ');
        email = state.userEmail;
        setState(() => loading = false);
      }
    }
  }

  void _startEditing(SynqState state) {
    fullName.text = state.userName;
    username.text = state.userUsername;
    program.text = state.userProgram;
    university.text = state.userUniversity;
    yearLevel.text = state.userYearLevel;
    subjects.text = state.userSubjects.join(', ');
    skills.text = state.userSkills.join(', ');
    interests.text = state.userInterests.join(', ');
    setState(() {
      editing = true;
      error = null;
      draftAvatarData = state.avatarImageData;
      clearAvatar = false;
    });
  }

  void _cancelEditing(SynqState state) {
    setState(() {
      editing = false;
      error = null;
      draftAvatarData = state.avatarImageData;
      clearAvatar = false;
    });
  }

  Future<void> _selectAvatar() async {
    try {
      final files =
          await (widget.avatarPicker?.call() ??
              FilePicker.pickFiles(type: FileType.image));
      if (!mounted || files.isEmpty) return;
      final file = files.first;
      final size = await file.length();
      if (!mounted) return;
      if (size == null || size == 0) {
        setState(() => error = 'The selected image could not be read.');
        return;
      }
      if (size > 2 * 1024 * 1024) {
        setState(() => error = 'Choose an image smaller than 2 MB.');
        return;
      }
      final extension = file.extension?.toLowerCase();
      if (!const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(extension)) {
        setState(() => error = 'Choose a PNG, JPG, WEBP, or GIF image.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => error = 'The selected image could not be read.');
        return;
      }
      setState(() {
        draftAvatarData = base64Encode(bytes);
        clearAvatar = false;
        error = null;
      });
    } catch (pickerError) {
      if (mounted) {
        setState(() => error = 'Could not select an image: $pickerError');
      }
    }
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read<SynqState>().saveProfile(
        fullName: fullName.text.trim(),
        username: username.text.trim(),
        program: program.text.trim(),
        university: university.text.trim(),
        yearLevel: yearLevel.text.trim(),
        subjects: _parseProfileTags(subjects.text),
        skills: _parseProfileTags(skills.text),
        interests: _parseProfileTags(interests.text),
        avatarImageData: draftAvatarData,
        clearAvatar: clearAvatar,
      );
      if (mounted) {
        final demoMode = context.read<SynqState>().demoMode;
        setState(() => editing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              demoMode
                  ? 'Profile saved on this device (demo only).'
                  : 'Profile details and photo saved to the server.',
            ),
          ),
        );
      }
    } catch (saveError) {
      if (mounted) {
        setState(() => error = 'Could not save your profile: $saveError');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    if (loading) return const Center(child: CircularProgressIndicator());
    final width = MediaQuery.sizeOf(context).width;
    return SingleScrollable(
      child: Padding(
        padding: EdgeInsets.all(width < 600 ? 20 : 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.demoMode) ...[
                  _demoNotice(),
                  const SizedBox(height: 20),
                ],
                _profileHeader(state),
                const SizedBox(height: 20),
                if (error != null && !editing) _errorMessage(),
                if (editing) _editCard(state) else _detailsCard(state),
                const SizedBox(height: 20),
                _accountSettings(state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _demoNotice() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SynqTheme.lightIndigo,
      borderRadius: BorderRadius.circular(10),
    ),
    child: const Row(
      children: [
        Icon(Icons.info_outline, color: SynqTheme.primary, size: 20),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Demo profile changes are saved on this device only and are not sent to the SYNQ server.',
            style: TextStyle(color: SynqTheme.ink, fontSize: 13),
          ),
        ),
      ],
    ),
  );

  Widget _profileHeader(SynqState state) => Card(
    child: Padding(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 18 : 24),
      child: Wrap(
        spacing: 20,
        runSpacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _avatar(state, radius: 42, data: state.avatarImageData),
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 600 ? 190 : 350,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.userName,
                  style: const TextStyle(
                    color: SynqTheme.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(email, style: const TextStyle(color: SynqTheme.slate)),
                if (state.userProgram.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    state.userProgram,
                    style: const TextStyle(
                      color: SynqTheme.slate,
                      fontSize: 13,
                    ),
                  ),
                ],
                if (state.userUniversity.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    state.userUniversity,
                    style: const TextStyle(
                      color: SynqTheme.slate,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!editing)
            FilledButton.tonalIcon(
              onPressed: () => _startEditing(state),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit profile'),
            ),
        ],
      ),
    ),
  );

  Widget _detailsCard(SynqState state) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Student information',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 24,
            runSpacing: 20,
            children: [
              _detail('Full name', state.userName),
              _detail('Email', email),
              _detail('Username', state.userUsername),
              _detail('Course', state.userProgram),
              _detail('University', state.userUniversity),
              _detail('Year level', state.userYearLevel),
              _detail('Subjects', state.userSubjects.join(', ')),
              _detail('Skills', state.userSkills.join(', ')),
              _detail('Interests', state.userInterests.join(', ')),
              if (state.studentId != null)
                _detail('Student ID', state.studentId!),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _detail(String label, String value) => SizedBox(
    width: MediaQuery.sizeOf(context).width < 600 ? double.infinity : 360,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: SynqTheme.slate, fontSize: 12),
        ),
        const SizedBox(height: 5),
        Text(value.isEmpty ? 'Not provided' : value),
      ],
    ),
  );

  Widget _editCard(SynqState state) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Edit profile',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  _avatar(
                    state,
                    radius: 36,
                    data: draftAvatarData,
                    useServerUrl: !clearAvatar && draftAvatarData == null,
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed: saving ? null : _selectAvatar,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Change photo'),
                      ),
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                draftAvatarData = null;
                                clearAvatar = true;
                              }),
                        child: const Text('Remove photo'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!state.demoMode)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Photos are uploaded securely to the SYNQ backend.',
                  style: TextStyle(color: SynqTheme.slate, fontSize: 12),
                ),
              ),
            const SizedBox(height: 20),
            TextFormField(
              controller: fullName,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.length < 2) return 'Enter your full name.';
                if (name.length > 120) {
                  return 'Name must be 120 characters or fewer.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: email,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Email',
                helperText: 'Email address cannot be changed here.',
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: username,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Username',
                helperText: 'Optional; use 3–60 letters, numbers, ., _ or -.',
              ),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.isNotEmpty &&
                    !RegExp(r'^[a-zA-Z0-9_.-]{3,60}$').hasMatch(name)) {
                  return 'Use 3–60 letters, numbers, ., _ or -.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: program,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Course or program',
              ),
              validator: (value) => (value?.trim().length ?? 0) > 120
                  ? 'Program must be 120 characters or fewer.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: university,
              maxLength: 180,
              decoration: const InputDecoration(labelText: 'University or college'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: yearLevel,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Year level'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: subjects,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Subjects',
                helperText: 'Separate entries with commas.',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: skills,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Technical skills',
                helperText: 'Separate entries with commas.',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: interests,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Academic interests',
                helperText: 'Separate entries with commas.',
              ),
            ),
            if (error != null) ...[const SizedBox(height: 8), _errorMessage()],
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: saving ? null : () => _cancelEditing(state),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving ? null : _save,
                  child: Text(saving ? 'Saving…' : 'Save changes'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _changePassword(SynqState state) async {
    final formKey = GlobalKey<FormState>();
    final currentPassword = TextEditingController();
    final newPassword = TextEditingController();
    final confirmPassword = TextEditingController();
    var savingPassword = false;
    String? passwordError;
    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Change password'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Current password',
                    ),
                    validator: (value) => (value?.isEmpty ?? true)
                        ? 'Enter your current password.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New password',
                      helperText: 'Use 8–72 characters.',
                    ),
                    validator: (value) {
                      final password = value ?? '';
                      if (password.length < 8 || password.length > 72) {
                        return 'Use 8–72 characters.';
                      }
                      if (password == currentPassword.text) {
                        return 'Choose a different password.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm new password',
                    ),
                    validator: (value) => value != newPassword.text
                        ? 'Passwords do not match.'
                        : null,
                  ),
                  if (passwordError != null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        passwordError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: savingPassword
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: savingPassword
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        savingPassword = true;
                        passwordError = null;
                      });
                      try {
                        await state.api.changePassword(
                          currentPassword: currentPassword.text,
                          newPassword: newPassword.text,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(
                            () => passwordError =
                                'Could not change your password: $error',
                          );
                        }
                      } finally {
                        if (dialogContext.mounted) {
                          setDialogState(() => savingPassword = false);
                        }
                      }
                    },
              child: Text(savingPassword ? 'Saving…' : 'Save password'),
            ),
          ],
        ),
      ),
    );
    currentPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed successfully.')),
      );
    }
  }

  Widget _accountSettings(SynqState state) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Account settings',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            state.demoMode
                ? 'Password changes require an online student account.'
                : 'Changing your password signs out other active sessions.',
            style: const TextStyle(color: SynqTheme.slate, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: state.demoMode ? null : () => _changePassword(state),
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Change password'),
              ),
              OutlinedButton.icon(
                onPressed: () => confirmSignOut(context),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Log out'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _errorMessage() =>
      Text(error!, style: const TextStyle(color: Colors.red));

  Widget _avatar(
    SynqState state, {
    required double radius,
    required String? data,
    bool useServerUrl = true,
  }) {
    ImageProvider<Object>? image;
    if (data != null) {
      image = MemoryImage(base64Decode(data));
    } else if (useServerUrl && state.avatarUrl != null) {
      image = NetworkImage(state.avatarUrl!);
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: SynqTheme.lightIndigo,
      backgroundImage: image,
      child: image == null
          ? Icon(Icons.person_outline, color: SynqTheme.primary, size: radius)
          : null,
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<dynamic>> notifications;

  @override
  void initState() {
    super.initState();
    final state = context.read<SynqState>();
    notifications = state.demoMode
        ? Future.value(const <dynamic>[])
        : state.api.getNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    return FutureBuilder<List<dynamic>>(
      future: notifications,
      builder: (context, snapshot) {
        if (state.demoMode) {
          return const Center(
            child: Text(
              'Notifications from real student activity appear here after backend setup.',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not load notifications: ${snapshot.error}'),
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const Center(child: Text('You have no notifications yet.'));
        }
        final unreadCount = items.where((item) {
          final notification = item as Map<String, dynamic>;
          return notification['is_read'] != true &&
              notification['is_read'] != 1;
        }).length;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '$unreadCount unread',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            for (final item in items)
              Builder(
                builder: (context) {
                  final notification = item as Map<String, dynamic>;
                  final id = notification['id'] as String;
                  final isRead =
                      notification['is_read'] == true ||
                      notification['is_read'] == 1;
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        isRead
                            ? Icons.notifications_none
                            : Icons.notifications_active,
                      ),
                      title: Text(notification['title'] as String),
                      subtitle: Text(notification['body'] as String? ?? ''),
                      trailing: isRead
                          ? null
                          : IconButton(
                              tooltip: 'Mark as read',
                              icon: const Icon(Icons.done),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await state.api.markNotificationRead(id);
                                  if (mounted) {
                                    setState(() {
                                      notifications = state.api
                                          .getNotifications();
                                    });
                                  }
                                } catch (error) {
                                  if (messenger.mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not update notification: $error',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: SynqTheme.lightIndigo,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          color: SynqTheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class SingleScrollable extends StatelessWidget {
  const SingleScrollable({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(child: child);
  }
}
