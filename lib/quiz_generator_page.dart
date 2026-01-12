import 'package:flutter/material.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';
import 'package:ai_study_assistant/models/quiz_model.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:intl/intl.dart';

class QuizGeneratorPage extends StatefulWidget {
  const QuizGeneratorPage({super.key});

  @override
  _QuizGeneratorPageState createState() => _QuizGeneratorPageState();
}

class _QuizGeneratorPageState extends State<QuizGeneratorPage> {
  final FirebaseService _firebaseService = FirebaseService();

  String? selectedSubject;
  String? selectedTopic;
  int selectedQuestionCount = 5;
  bool _isGenerating = false;
  bool _isLoadingHistory = false;

  List<QuizSession> quizSessions = [];
  QuizSession? currentQuiz;
  int currentQuestionIndex = 0;
  Map<int, String?> userAnswers = {};
  bool _quizCompleted = false;

  final TextEditingController _topicController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  static String get _geminiApiKey => Constants.geminiApiKey;
  static const String _geminiApiUrl = Constants.geminiApiUrl;

  @override
  void initState() {
    super.initState();
    _loadQuizHistory();
  }

  @override
  void dispose() {
    _topicController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadQuizHistory() async {
    if (mounted) {
      setState(() {
        _isLoadingHistory = true;
      });
    }

    try {
      final sessions = await _firebaseService.getQuizSessions();
      if (mounted) {
        setState(() {
          quizSessions = sessions;
          _isLoadingHistory = false;
        });
      }
      print('✅ Loaded ${sessions.length} quiz sessions from database');
    } catch (e) {
      print('❌ Error loading quiz history: $e');
      if (mounted) {
        setState(() {
          _isLoadingHistory = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading quiz history: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _generateQuiz() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (selectedSubject == null || _topicController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select a subject and enter a topic'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Dismiss keyboard
    FocusScope.of(context).unfocus();

    if (mounted) {
      setState(() {
        _isGenerating = true;
        _quizCompleted = false;
        userAnswers.clear();
        currentQuestionIndex = 0;
      });
    }

    try {
      print(
        '🔄 Generating quiz for ${selectedSubject!} - ${_topicController.text}',
      );
      final questions = await _callGeminiQuizApi(
        selectedSubject!,
        _topicController.text,
        selectedQuestionCount,
      );

      print('✅ Generated ${questions.length} questions, saving to database...');

      final sessionId = await _firebaseService.createQuizSession(
        subject: selectedSubject!,
        topic: _topicController.text,
        numberOfQuestions: selectedQuestionCount,
        questions: questions,
      );

      print('✅ Quiz saved to database with ID: $sessionId');

      if (mounted) {
        setState(() {
          currentQuiz = QuizSession(
            id: sessionId,
            subject: selectedSubject!,
            topic: _topicController.text,
            numberOfQuestions: selectedQuestionCount,
            questions: questions,
            createdAt: DateTime.now(),
          );
          _isGenerating = false;
        });
      }

      await _loadQuizHistory();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Quiz generated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('❌ Error generating quiz: $e');
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating quiz: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<List<QuizQuestion>> _callGeminiQuizApi(
    String subject,
    String topic,
    int questionCount,
  ) async {
    final Uri url = Uri.parse('$_geminiApiUrl?key=$_geminiApiKey');

    String prompt =
        """
Generate a multiple choice quiz with exactly $questionCount questions about $subject on the topic: $topic.

Requirements:
- Each question must have exactly 4 options (A, B, C, D)
- Provide the correct answer index (0-3)
- Include a brief explanation for the correct answer
- Format the response as a JSON array
- Make sure the questions are educational and appropriate for students

JSON Format:
[
  {
    "question": "Question text here?",
    "options": ["Option A", "Option B", "Option C", "Option D"],
    "correctAnswerIndex": 0,
    "explanation": "Explanation why this is correct"
  }
]

Return ONLY the JSON array, no other text.
""";

    final Map<String, dynamic> requestBody = {
      "contents": [
        {
          "parts": [
            {"text": prompt},
          ],
        },
      ],
      "generationConfig": {
        "temperature": 0.7,
        "topK": 40,
        "topP": 0.95,
        "maxOutputTokens": 2048,
      },
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(requestBody),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> responseData = json.decode(response.body);
      if (responseData['candidates'] != null &&
          responseData['candidates'].isNotEmpty) {
        String jsonText =
            responseData['candidates'][0]['content']['parts'][0]['text'];

        // Clean the response - remove markdown code blocks if present
        jsonText = jsonText
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .trim();

        try {
          final List<dynamic> jsonList = json.decode(jsonText);
          final questions = jsonList
              .map((item) => QuizQuestion.fromMap(item))
              .toList();

          // Validate questions
          if (questions.length != questionCount) {
            throw Exception(
              'Generated ${questions.length} questions but expected $questionCount',
            );
          }

          for (var question in questions) {
            if (question.options.length != 4) {
              throw Exception('Question should have exactly 4 options');
            }
            if (question.correctAnswerIndex < 0 ||
                question.correctAnswerIndex > 3) {
              throw Exception('Correct answer index should be between 0-3');
            }
          }

          print(
            '✅ Successfully parsed and validated ${questions.length} questions',
          );
          return questions;
        } catch (e) {
          print('❌ JSON parsing error: $e');
          print('❌ Raw response: $jsonText');
          throw Exception('Failed to parse quiz questions: $e');
        }
      } else {
        throw Exception('Invalid response format from Gemini API');
      }
    } else {
      throw Exception(
        'Failed to get response from Gemini API: ${response.statusCode} - ${response.body}',
      );
    }
  }

  void _selectAnswer(String answer) {
    if (mounted) {
      setState(() {
        userAnswers[currentQuestionIndex] = answer;
      });
    }
  }

  void _nextQuestion() {
    if (currentQuestionIndex < (currentQuiz?.questions.length ?? 0) - 1) {
      if (mounted) {
        setState(() {
          currentQuestionIndex++;
        });
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollController.animateTo(
          0,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      });
    }
  }

  void _previousQuestion() {
    if (currentQuestionIndex > 0) {
      if (mounted) {
        setState(() {
          currentQuestionIndex--;
        });
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollController.animateTo(
          0,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      });
    }
  }

  Future<void> _submitQuiz() async {
    if (currentQuiz == null) return;

    print('🔄 Submitting quiz...');

    // Check if all questions are answered
    final unansweredQuestions = <int>[];
    for (int i = 0; i < currentQuiz!.questions.length; i++) {
      if (userAnswers[i] == null) {
        unansweredQuestions.add(i + 1);
      }
    }

    if (unansweredQuestions.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please answer all questions before submitting. Unanswered: ${unansweredQuestions.join(', ')}',
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    // Calculate score
    int score = 0;
    List<QuizQuestion> updatedQuestions = [];

    for (int i = 0; i < currentQuiz!.questions.length; i++) {
      final question = currentQuiz!.questions[i];
      final userAnswer = userAnswers[i];
      final isCorrect =
          userAnswer == question.options[question.correctAnswerIndex];

      if (isCorrect) score++;

      updatedQuestions.add(
        QuizQuestion(
          question: question.question,
          options: question.options,
          correctAnswerIndex: question.correctAnswerIndex,
          explanation: question.explanation,
          userAnswer: userAnswer,
          isCorrect: isCorrect,
        ),
      );
    }

    print('✅ Calculated score: $score/${currentQuiz!.questions.length}');

    try {
      // Update in Firebase
      await _firebaseService.updateQuizSession(
        sessionId: currentQuiz!.id,
        score: score,
        isCompleted: true,
        questions: updatedQuestions,
      );

      print('✅ Quiz results saved to database');

      if (mounted) {
        setState(() {
          currentQuiz = currentQuiz!.copyWith(
            questions: updatedQuestions,
            score: score,
            isCompleted: true,
          );
          _quizCompleted = true;
        });
      }

      await _loadQuizHistory();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Quiz submitted! Score: $score/${currentQuiz!.questions.length} (${((score / currentQuiz!.questions.length) * 100).round()}%)',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('❌ Error saving quiz results: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving quiz results: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _startNewQuiz() {
    if (mounted) {
      setState(() {
        currentQuiz = null;
        _quizCompleted = false;
        userAnswers.clear();
        currentQuestionIndex = 0;
        _topicController.clear();
        selectedSubject = null;
      });
    }
  }

  void _loadQuiz(QuizSession session) {
    if (mounted) {
      setState(() {
        currentQuiz = session;
        _quizCompleted = session.isCompleted;
        currentQuestionIndex = 0;

        // Load user answers for completed quizzes
        userAnswers.clear();
        if (session.isCompleted) {
          for (int i = 0; i < session.questions.length; i++) {
            userAnswers[i] = session.questions[i].userAnswer;
          }
        }
      });
    }
    print(
      '✅ Loaded quiz: ${session.topic} with ${session.questions.length} questions',
    );
  }

  Widget _buildQuizGenerationForm() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.quiz,
                          color: Constants.primaryColor,
                          size: 24,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Generate New Quiz',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Constants.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: "Subject *",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: Colors.grey[50],
                        prefixIcon: Icon(
                          Icons.subject,
                          color: Constants.primaryColor,
                        ),
                      ),
                      value: selectedSubject,
                      items: Constants.quizSubjects
                          .map(
                            (subject) => DropdownMenuItem(
                              value: subject,
                              child: Text(subject),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (mounted) {
                          setState(() {
                            selectedSubject = value;
                          });
                        }
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select a subject';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 16),
                    TextFormField(
                      controller: _topicController,
                      decoration: InputDecoration(
                        labelText:
                            "Topic * (e.g., Algebra, World War II, Photosynthesis)",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: Colors.grey[50],
                        prefixIcon: Icon(
                          Icons.topic,
                          color: Constants.primaryColor,
                        ),
                      ),
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).unfocus();
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a topic';
                        }
                        if (value.length < 3) {
                          return 'Topic should be at least 3 characters long';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      decoration: InputDecoration(
                        labelText: "Number of Questions",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: Colors.grey[50],
                        prefixIcon: Icon(
                          Icons.format_list_numbered,
                          color: Constants.primaryColor,
                        ),
                      ),
                      value: selectedQuestionCount,
                      items: Constants.questionCounts
                          .map(
                            (count) => DropdownMenuItem(
                              value: count,
                              child: Text('$count questions'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (mounted) {
                          setState(() {
                            selectedQuestionCount = value!;
                          });
                        }
                      },
                    ),
                    SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isGenerating ? null : _generateQuiz,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Constants.primaryColor,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        child: _isGenerating
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Text('Generating Quiz...'),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.auto_awesome, size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    'Generate Quiz',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16),
            if (_isGenerating) ...[
              Card(
                elevation: 2,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Constants.primaryColor,
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Generating your quiz...',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Constants.primaryColor,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'This may take a few moments',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuizQuestion() {
    if (currentQuiz == null || currentQuiz!.questions.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.quiz_outlined, size: 80, color: Colors.grey[400]),
              SizedBox(height: 16),
              Text(
                'No Quiz Questions',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 8),
              Text(
                'The quiz questions could not be loaded',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[500]),
              ),
              SizedBox(height: 24),
              ElevatedButton(
                onPressed: _startNewQuiz,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Constants.primaryColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                ),
                child: Text('Start New Quiz'),
              ),
            ],
          ),
        ),
      );
    }

    final question = currentQuiz!.questions[currentQuestionIndex];
    final isLastQuestion =
        currentQuestionIndex == currentQuiz!.questions.length - 1;
    final isFirstQuestion = currentQuestionIndex == 0;
    final totalQuestions = currentQuiz!.questions.length;
    final progress = (currentQuestionIndex + 1) / totalQuestions;

    return Column(
      children: [
        // Progress bar
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.grey[50],
          child: Column(
            children: [
              LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey[300],
                valueColor: AlwaysStoppedAnimation<Color>(
                  Constants.primaryColor,
                ),
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
              SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question ${currentQuestionIndex + 1} of $totalQuestions',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Constants.primaryColor,
                    ),
                  ),
                  if (_quizCompleted && question.isCorrect != null)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: question.isCorrect ? Colors.green : Colors.red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        question.isCorrect ? 'Correct' : 'Incorrect',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.all(16),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Question number and navigation arrows for completed quiz
                    if (_quizCompleted)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back_ios, size: 20),
                            onPressed: isFirstQuestion
                                ? null
                                : _previousQuestion,
                            color: isFirstQuestion
                                ? Colors.grey
                                : Constants.primaryColor,
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Constants.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Review Mode',
                              style: TextStyle(
                                color: Constants.primaryColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.arrow_forward_ios, size: 20),
                            onPressed: isLastQuestion ? null : _nextQuestion,
                            color: isLastQuestion
                                ? Colors.grey
                                : Constants.primaryColor,
                          ),
                        ],
                      ),
                    if (_quizCompleted) SizedBox(height: 8),

                    Text(
                      question.question,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: 24),
                    Column(
                      children: question.options.asMap().entries.map((entry) {
                        final index = entry.key;
                        final option = entry.value;
                        final isSelected =
                            userAnswers[currentQuestionIndex] == option;
                        final isCorrectOption =
                            index == question.correctAnswerIndex;
                        final letter = String.fromCharCode(65 + index);

                        return Container(
                          margin: EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: _quizCompleted
                                ? (isCorrectOption
                                      ? Colors.green.withOpacity(0.1)
                                      : isSelected && !isCorrectOption
                                      ? Colors.red.withOpacity(0.1)
                                      : Colors.transparent)
                                : (isSelected
                                      ? Constants.primaryColor.withOpacity(0.1)
                                      : Colors.transparent),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: _quizCompleted
                                  ? null
                                  : () => _selectAnswer(option),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _quizCompleted
                                            ? (isCorrectOption
                                                  ? Colors.green
                                                  : isSelected &&
                                                        !isCorrectOption
                                                  ? Colors.red
                                                  : Constants.primaryColor
                                                        .withOpacity(0.2))
                                            : (isSelected
                                                  ? Constants.primaryColor
                                                  : Constants.primaryColor
                                                        .withOpacity(0.2)),
                                      ),
                                      child: Center(
                                        child: Text(
                                          letter,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: _quizCompleted
                                                ? (isCorrectOption ||
                                                          (isSelected &&
                                                              !isCorrectOption))
                                                      ? Colors.white
                                                      : Constants.primaryColor
                                                : (isSelected
                                                      ? Colors.white
                                                      : Constants.primaryColor),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 16),
                                    Expanded(
                                      child: Text(
                                        option,
                                        style: TextStyle(
                                          fontSize: 16,
                                          height: 1.4,
                                          color:
                                              _quizCompleted && isCorrectOption
                                              ? Colors.green
                                              : Colors.black87,
                                          fontWeight:
                                              _quizCompleted && isCorrectOption
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                    if (_quizCompleted) ...[
                                      SizedBox(width: 8),
                                      if (isCorrectOption)
                                        Icon(
                                          Icons.check_circle,
                                          color: Colors.green,
                                          size: 20,
                                        ),
                                      if (isSelected && !isCorrectOption)
                                        Icon(
                                          Icons.cancel,
                                          color: Colors.red,
                                          size: 20,
                                        ),
                                    ] else
                                      Icon(
                                        isSelected
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        color: isSelected
                                            ? Constants.primaryColor
                                            : Colors.grey[400],
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    if (_quizCompleted) ...[
                      SizedBox(height: 24),
                      Card(
                        color: Colors.blue.withOpacity(0.05),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.blue.withOpacity(0.2)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.lightbulb_outline,
                                    color: Colors.blue,
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Explanation',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 12),
                              Text(
                                question.explanation,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.5,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: 24),

                    // Navigation buttons - Updated for both active and review modes
                    Row(
                      children: [
                        // Previous button - always visible when not on first question
                        if (!isFirstQuestion || _quizCompleted)
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isFirstQuestion && !_quizCompleted
                                  ? null
                                  : _previousQuestion,
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                side: BorderSide(color: Constants.primaryColor),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.arrow_back, size: 18),
                                  SizedBox(width: 8),
                                  Text('Previous'),
                                ],
                              ),
                            ),
                          ),

                        if (!isFirstQuestion || _quizCompleted)
                          SizedBox(width: 12),

                        // Next/Submit button
                        if (!_quizCompleted)
                          Expanded(
                            child: ElevatedButton(
                              onPressed: isLastQuestion
                                  ? _submitQuiz
                                  : _nextQuestion,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Constants.primaryColor,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(isLastQuestion ? 'Submit Quiz' : 'Next'),
                                  if (!isLastQuestion) ...[
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward, size: 18),
                                  ],
                                ],
                              ),
                            ),
                          ),

                        // Next button for review mode (after quiz completion)
                        if (_quizCompleted && !isLastQuestion)
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _nextQuestion,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Constants.primaryColor,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('Next'),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward, size: 18),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Final actions after quiz completion
                    if (_quizCompleted && isLastQuestion) ...[
                      SizedBox(height: 16),
                      Row(
                        children: [
                          // Back to first question button
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                if (mounted) {
                                  setState(() {
                                    currentQuestionIndex = 0;
                                  });
                                }
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  _scrollController.animateTo(
                                    0,
                                    duration: Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                });
                              },
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                side: BorderSide(color: Constants.primaryColor),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.first_page, size: 18),
                                  SizedBox(width: 8),
                                  Text('Back to Start'),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(width: 12),
                          // Start new quiz button
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _startNewQuiz,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.refresh, size: 18),
                                  SizedBox(width: 8),
                                  Text('New Quiz'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Quiz summary
                      SizedBox(height: 16),
                      Card(
                        color: Colors.green.withOpacity(0.05),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: Colors.green.withOpacity(0.2),
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.emoji_events,
                                    color: Colors.green,
                                    size: 24,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Quiz Summary',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                              Text(
                                'You scored ${currentQuiz!.score} out of ${currentQuiz!.numberOfQuestions} (${((currentQuiz!.score / currentQuiz!.numberOfQuestions) * 100).round()}%)',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Use the navigation buttons above to review all questions',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizHistory() {
    if (_isLoadingHistory) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Constants.primaryColor),
            ),
            SizedBox(height: 16),
            Text(
              'Loading quiz history...',
              style: TextStyle(color: const Color.fromRGBO(117, 117, 117, 1)),
            ),
          ],
        ),
      );
    }

    if (quizSessions.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.history_outlined, size: 80, color: Colors.grey[400]),
              SizedBox(height: 16),
              Text(
                'No Quiz History',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Your generated quizzes will appear here',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[500]),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: ClampingScrollPhysics(),
      itemCount: quizSessions.length,
      itemBuilder: (context, index) {
        final session = quizSessions[index];
        final scorePercentage = session.isCompleted
            ? ((session.score / session.numberOfQuestions) * 100).round()
            : 0;

        return Card(
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Constants.primaryColor.withOpacity(0.8),
                    Constants.primaryColor,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.quiz, color: Colors.white, size: 24),
            ),
            title: Text(
              session.topic,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${session.subject} • ${session.numberOfQuestions} questions',
                  style: TextStyle(fontSize: 14),
                ),
                if (session.isCompleted)
                  Text(
                    'Completed ${DateFormat('MMM dd, yyyy').format(session.createdAt)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
              ],
            ),
            trailing: session.isCompleted
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getScoreColor(scorePercentage),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '$scorePercentage%',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '${session.score}/${session.numberOfQuestions}',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                    ],
                  )
                : Chip(
                    label: Text(
                      'Incomplete',
                      style: TextStyle(fontSize: 11, color: Colors.orange),
                    ),
                    backgroundColor: Colors.orange.withOpacity(0.1),
                  ),
            onTap: () => _loadQuiz(session),
          ),
        );
      },
    );
  }

  Color _getScoreColor(int percentage) {
    if (percentage >= 80) return Colors.green;
    if (percentage >= 60) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: Text(
          'AI Quiz Generator',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Constants.primaryColor,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Constants.primaryColor),
          onPressed: () {
            if (currentQuiz != null && !_quizCompleted) {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('Leave Quiz?'),
                  content: Text(
                    'Your progress will be saved, but you\'ll need to complete it later.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _startNewQuiz();
                      },
                      child: Text('Leave'),
                    ),
                  ],
                ),
              );
            } else {
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          if (currentQuiz != null && !_quizCompleted)
            IconButton(
              icon: Icon(Icons.close, color: Constants.primaryColor),
              onPressed: _startNewQuiz,
              tooltip: 'Start New Quiz',
            ),
        ],
      ),
      body: SafeArea(
        child: currentQuiz == null
            ? Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(child: _buildQuizGenerationForm()),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.history,
                                  color: Constants.primaryColor,
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Quiz History',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Constants.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverFillRemaining(child: _buildQuizHistory()),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  if (_quizCompleted) ...[
                    Container(
                      padding: EdgeInsets.all(16),
                      color: _getScoreColor(
                        ((currentQuiz!.score / currentQuiz!.numberOfQuestions) *
                                100)
                            .round(),
                      ).withOpacity(0.1),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.emoji_events,
                            color: _getScoreColor(
                              ((currentQuiz!.score /
                                          currentQuiz!.numberOfQuestions) *
                                      100)
                                  .round(),
                            ),
                            size: 24,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Quiz Completed! Score: ${currentQuiz!.score}/${currentQuiz!.numberOfQuestions}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _getScoreColor(
                                ((currentQuiz!.score /
                                            currentQuiz!.numberOfQuestions) *
                                        100)
                                    .round(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Expanded(child: _buildQuizQuestion()),
                ],
              ),
      ),
    );
  }
}
