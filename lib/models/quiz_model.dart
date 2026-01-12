class QuizQuestion {
  final String question;
  final List<String> options;
  final int correctAnswerIndex;
  final String explanation;
  final String? userAnswer;
  final bool isCorrect;

  QuizQuestion({
    required this.question,
    required this.options,
    required this.correctAnswerIndex,
    required this.explanation,
    this.userAnswer,
    this.isCorrect = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'question': question,
      'options': options,
      'correctAnswerIndex': correctAnswerIndex,
      'explanation': explanation,
      'userAnswer': userAnswer,
      'isCorrect': isCorrect,
    };
  }

  factory QuizQuestion.fromMap(Map<String, dynamic> map) {
    return QuizQuestion(
      question: map['question'] ?? '',
      options: List<String>.from(map['options'] ?? []),
      correctAnswerIndex: map['correctAnswerIndex'] ?? 0,
      explanation: map['explanation'] ?? '',
      userAnswer: map['userAnswer'],
      isCorrect: map['isCorrect'] ?? false,
    );
  }
}

class QuizSession {
  final String id;
  final String subject;
  final String topic;
  final int numberOfQuestions;
  final List<QuizQuestion> questions;
  final DateTime createdAt;
  final int score;
  final bool isCompleted;

  QuizSession({
    required this.id,
    required this.subject,
    required this.topic,
    required this.numberOfQuestions,
    required this.questions,
    required this.createdAt,
    this.score = 0,
    this.isCompleted = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'subject': subject,
      'topic': topic,
      'numberOfQuestions': numberOfQuestions,
      'questions': questions.map((q) => q.toMap()).toList(),
      'createdAt': createdAt.millisecondsSinceEpoch,
      'score': score,
      'isCompleted': isCompleted,
    };
  }

  factory QuizSession.fromMap(Map<String, dynamic> map) {
    return QuizSession(
      id: map['id'] ?? '',
      subject: map['subject'] ?? '',
      topic: map['topic'] ?? '',
      numberOfQuestions: map['numberOfQuestions'] ?? 5,
      questions: List<QuizQuestion>.from(
        (map['questions'] ?? []).map((q) => QuizQuestion.fromMap(q)),
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
      score: map['score'] ?? 0,
      isCompleted: map['isCompleted'] ?? false,
    );
  }

  QuizSession copyWith({
    String? id,
    String? subject,
    String? topic,
    int? numberOfQuestions,
    List<QuizQuestion>? questions,
    DateTime? createdAt,
    int? score,
    bool? isCompleted,
  }) {
    return QuizSession(
      id: id ?? this.id,
      subject: subject ?? this.subject,
      topic: topic ?? this.topic,
      numberOfQuestions: numberOfQuestions ?? this.numberOfQuestions,
      questions: questions ?? this.questions,
      createdAt: createdAt ?? this.createdAt,
      score: score ?? this.score,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

